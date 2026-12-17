---
id: data-tx
title: "Transactions: @Transactional, propagation, rollback rules and transactions in tests"
domain: data
competency: data-tx
order: 2
minutes: 16
---

## The idea

A transaction makes several database operations succeed or fail as one. Written by hand, that means: begin, do the work, commit, and roll back on every path that fails. The code differs for JDBC, the Java Persistence API (JPA) and the Java Transaction API (JTA), and it is easy to miss a path.

Spring separates the two concerns. *How* a transaction is begun and ended is the job of one bean, a `PlatformTransactionManager`. *Where* transactions start and end is declared with `@Transactional`. At startup Spring wraps each bean that carries the annotation in an aspect-oriented programming (AOP) proxy. A call that comes in through the proxy asks the transaction manager for a transaction, runs your method, and then commits or rolls back depending on how the method ended.

Almost every exam question on this topic is answered by that picture: the proxy only sees calls from outside the bean, and it only sees exceptions that leave the method.

## Switching it on

Two things are needed, and `@Transactional` alone is neither of them. The annotation is only metadata.

```java
@Configuration
@EnableTransactionManagement
public class AppConfig {
    @Bean
    public PlatformTransactionManager txManager(DataSource dataSource) {
        return new DataSourceTransactionManager(dataSource);
    }
}
```

| Transaction manager | For |
|---|---|
| `DataSourceTransactionManager`, `JdbcTransactionManager` | Plain JDBC on one `DataSource`, so also `JdbcTemplate` |
| `JpaTransactionManager` | JPA, one `EntityManagerFactory` |
| `JtaTransactionManager` | Global transactions over several resources |

`@EnableTransactionManagement` finds the manager **by type**, so the bean name does not matter. Only the XML element `<tx:annotation-driven/>` looks for the name `transactionManager`. With several managers, name one per method: `@Transactional("orderTxManager")`.

Spring Boot does both steps for you: it auto-configures a transaction manager that fits the classpath and enables annotation-driven transactions. You only write `@Transactional`.

## Reading @Transactional

The annotation goes on a class (a default for all its methods) or on a method. The most specific declaration wins, and it replaces the class-level one as a whole:

```java
@Transactional(readOnly = true)
public class RewardService {
    public Reward find(long id) { ... }      // read-only

    @Transactional
    public void update(Reward r) { ... }     // read-write: readOnly is false again
}
```

| Attribute | Default | Note |
|---|---|---|
| `propagation` | `REQUIRED` | See the next section |
| `isolation` | `DEFAULT` | The default of the database. Others: `READ_UNCOMMITTED`, `READ_COMMITTED`, `REPEATABLE_READ`, `SERIALIZABLE` |
| `timeout` | `-1` | The default of the transaction system. In seconds |
| `readOnly` | `false` | A hint for optimizations. It does not necessarily make a write fail |
| `rollbackFor`, `noRollbackFor` | empty | Roll back on `RuntimeException` and `Error` only |

Three limits come from the proxy:

- **Self-invocation.** A method that calls `this.other()` bypasses the proxy, so the `@Transactional` on `other()` has no effect.
- **Visibility.** With the standard proxy setup of Spring Framework 5.3, only `public` methods are transactional. On a `protected`, package-visible or `private` method the annotation is ignored without an error.
- **Threads.** The transaction is bound to the current thread. It does not reach threads that the method starts.

**Newer versions:** from Spring Framework 6.0, `protected` and package-visible methods are also transactional by default with class-based proxies.

## Propagation

Propagation answers one question: a transactional method is called, and a transaction may or may not be running already. What now?

| Propagation | A transaction exists | None exists |
|---|---|---|
| `REQUIRED` (default) | Joins it | Starts a new one |
| `REQUIRES_NEW` | Suspends it, starts a new one | Starts a new one |
| `SUPPORTS` | Joins it | Runs without a transaction |
| `MANDATORY` | Joins it | Throws an exception |
| `NOT_SUPPORTED` | Suspends it, runs without | Runs without a transaction |
| `NEVER` | Throws an exception | Runs without a transaction |
| `NESTED` | Sets a savepoint in it | Behaves like `REQUIRED` |

**`REQUIRED` inside `REQUIRED`** is one physical transaction with two logical scopes. If the inner method ends with a `RuntimeException`, its scope marks the shared transaction rollback-only. If the outer method catches that exception and returns normally, the proxy tries to commit, finds the mark, rolls back, and throws `UnexpectedRollbackException`. Nothing is committed. The inner scope also takes over the outer transaction's characteristics: its own `isolation`, `timeout` and `readOnly` are silently ignored.

**`REQUIRES_NEW`** is an independent physical transaction with its own connection. It commits or rolls back on its own, and what it committed stays committed when the outer transaction later rolls back. The reverse also holds: an inner rollback does not mark the outer transaction. The exception still travels up to the caller, which can catch it and commit its own work.

**`NESTED`** stays in one physical transaction and uses a JDBC savepoint. The inner scope can roll back to the savepoint while the outer transaction continues. If the outer transaction rolls back, the nested work is gone too.

Propagation is applied by the proxy of the method that is called, so in practice the inner method sits on another bean.

## Rollback rules

By default, a transaction rolls back when a `RuntimeException` or an `Error` leaves the method. A **checked exception commits**. The rule follows the Enterprise JavaBeans (EJB) convention that a checked exception is a business result, not a failure.

```java
@Transactional(rollbackFor = InsufficientFundsException.class,     // checked: roll back anyway
               noRollbackFor = MailNotSentException.class)        // unchecked: commit anyway
public void transfer(...) throws InsufficientFundsException { ... }
```

A rule matches the named type and its subclasses. `rollbackForClassName` and `noRollbackForClassName` take name patterns instead of classes.

An exception that you catch inside the method never reaches the proxy, so it rolls nothing back. To roll back without throwing, call `TransactionAspectSupport.currentTransactionStatus().setRollbackOnly()`. The documentation discourages it, because it ties the code to Spring.

## Transactions in tests

The Spring TestContext Framework turns the rule around: a test method that is `@Transactional` (itself or through its class) runs in a **test-managed transaction that is rolled back after the test**, whether the test passes or fails. The database is clean for the next test without cleanup code.

| Annotation | Effect |
|---|---|
| `@Transactional` on the test class or method | Run the test in a transaction, roll back at the end |
| `@Commit` | Commit instead. Same as `@Rollback(false)` |
| `@Rollback` | Roll back, the default. `@Rollback(false)` commits |
| `@BeforeTransaction`, `@AfterTransaction` | Run a method outside the transaction, before it starts or after it ended |

- `@Commit` and `@Rollback` work on the class (a default for all test methods) and on a method (wins over the class).
- `@BeforeEach` and `@AfterEach` methods run **inside** the test's transaction.
- Application code with `REQUIRED` joins the test-managed transaction, so its changes are rolled back too. Code with `REQUIRES_NEW` commits on its own, and the test does not undo that.
- A test without `@Transactional` runs without a test-managed transaction: whatever the application code commits stays in the database.
- The test's application context must contain a `PlatformTransactionManager` bean.
- With JPA or Hibernate, flush before you check the database in the test. Otherwise the SQL may never be sent, and the test passes for code that would fail in production (a false positive).

## Exam traps

- **"`@Transactional` rolls back on any exception."** Only on `RuntimeException` and `Error`. A checked exception commits unless `rollbackFor` names it.
- **"A `@Transactional` method called through `this` starts a transaction."** The call does not pass the proxy. No transaction advice runs.
- **"`REQUIRES_NEW` on a method of the same class, called internally, opens a new transaction."** Same reason: self-invocation.
- **"The outer method caught the exception, so the transaction commits."** With `REQUIRED` the inner scope has already marked it rollback-only. The result is `UnexpectedRollbackException`.
- **"`readOnly = true` makes every write throw an exception."** It is a hint. A transaction manager that cannot use it ignores it.
- **"The inner `REQUIRED` method runs with its own `timeout` and `isolation`."** A participating scope takes over the outer settings.
- **"`@EnableTransactionManagement` needs a bean named `transactionManager`."** It looks up the manager by type.
- **"`NESTED` and `REQUIRES_NEW` are the same."** `NESTED` is a savepoint in the same physical transaction. `REQUIRES_NEW` is a second, independent transaction.
- **"`NOT_SUPPORTED` throws when a transaction exists."** It suspends it. `NEVER` throws.
- **"Transactional tests commit when the test passes."** They roll back by default, pass or fail.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "calls another method of the same class" | Self-invocation: the proxy is bypassed |
| "throws a checked exception" | Commit, unless `rollbackFor` |
| "must be saved even if the caller's transaction rolls back" | `REQUIRES_NEW` |
| "must only run inside an existing transaction" | `MANDATORY` |
| "savepoint", "partial rollback" | `NESTED` |
| "catches the exception and continues", inner `REQUIRED` | Rollback-only, `UnexpectedRollbackException` |
| "should not roll back for this runtime exception" | `noRollbackFor` |
| "what is needed for `@Transactional` to work" | `@EnableTransactionManagement` and a `PlatformTransactionManager` bean (Spring Boot: both automatic) |
| "class-level and method-level annotation" | The method-level one wins |
| "database state after the test method" | Rolled back, unless `@Commit` or `@Rollback(false)` |

## Read more

- [Understanding the declarative transaction implementation](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/data-access.html#tx-decl-explained)
- [Using @Transactional](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/data-access.html#transaction-declarative-annotations)
- [@Transactional settings](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/data-access.html#transaction-declarative-attransactional-settings)
- [Transaction propagation](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/data-access.html#tx-propagation)
- [Rolling back a declarative transaction](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/data-access.html#transaction-declarative-rolling-back)
- [Transaction management in tests](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/testing.html#testcontext-tx)
