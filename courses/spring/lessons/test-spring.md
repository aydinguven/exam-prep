---
id: test-spring
title: "Testing Spring applications: JUnit 5, integration tests, profiles and databases"
domain: test
competency: test-spring
order: 1
minutes: 17
---

## The idea

A unit test checks one class on its own. You create the object with `new`, hand it stubs or mocks, and no Spring container is involved. It is fast, but it cannot tell you whether the beans are wired correctly, whether a query works or whether a transaction is applied. An integration test answers those questions by loading a real `ApplicationContext`.

Spring's support for this is the **TestContext framework** in the `spring-test` module. It does three things for a test class. It loads the `ApplicationContext` and caches it, so the next test class with the same configuration reuses it. It injects beans from that context into the test instance. And it can run each test in a transaction that is rolled back at the end. The framework does not depend on one test library. For JUnit 5 (JUnit Jupiter), the `SpringExtension` connects the two.

## JUnit 5 basics

| Annotation | What it does | JUnit 4 name |
|---|---|---|
| `@Test` | Marks a test method. It has no attributes | `@Test` |
| `@BeforeEach`, `@AfterEach` | Runs before or after every test method of the class | `@Before`, `@After` |
| `@BeforeAll`, `@AfterAll` | Runs once, before or after all test methods of the class. Must be `static` | `@BeforeClass`, `@AfterClass` |
| `@DisplayName` | Gives a test class or method a readable name in the report | none |
| `@Disabled` | Skips a test class or a test method | `@Ignore` |
| `@ExtendWith` | Registers an extension, such as `SpringExtension` | `@RunWith` |

JUnit creates a new instance of the test class for every test method, so instance fields do not carry state from one test to the next. That is also why `@BeforeAll` and `@AfterAll` methods must be `static`, unless the class is annotated with `@TestInstance(Lifecycle.PER_CLASS)`. Test classes and methods do not have to be `public`, but they must not be `private`.

Assertions are static methods of `org.junit.jupiter.api.Assertions`. The expected value comes first, the actual value second.

```java
@Test
@DisplayName("a withdrawal lowers the balance")
void withdraw() {
    Account account = new Account(100);
    account.withdraw(30);
    assertEquals(70, account.getBalance());
    assertThrows(IllegalArgumentException.class, () -> account.withdraw(-1));
}
```

This is a unit test: nothing in it starts Spring.

## Loading a context and injecting beans

```java
@SpringJUnitConfig(AppConfig.class)
@ActiveProfiles("test")
@TestPropertySource(properties = "transfer.limit=500")
class TransferServiceTests {

    @Autowired
    TransferService transferService;

    @Test
    void transfersMoney() { /* works with the real bean */ }
}
```

| Annotation | What it does |
|---|---|
| `@ExtendWith(SpringExtension.class)` | Plugs the TestContext framework into JUnit 5 |
| `@ContextConfiguration` | Names what to load: `classes` (configuration classes) or `locations` (XML files) |
| `@SpringJUnitConfig` | `@ExtendWith(SpringExtension.class)` and `@ContextConfiguration` in one annotation |
| `@ActiveProfiles` | Class level. Activates bean definition profiles for the context of this test |
| `@TestPropertySource` | Class level. Adds properties files (`locations`) or inlined `properties` to the `Environment` |
| `@DirtiesContext` | Says the test spoiled the context, so it is closed and removed from the cache |

The `value` attribute differs: in `@ContextConfiguration` it is an alias for `locations`, in `@SpringJUnitConfig` it is an alias for `classes`. When neither classes nor locations are given, the framework looks for defaults: an XML file named after the test class (`TransferServiceTests-context.xml` in its package) or the `static` nested `@Configuration` classes of the test class.

The test instance gets its dependencies like any bean: `@Autowired` (with `@Qualifier` when several beans have the type), `@Value` or `@Inject` on fields and setters. With the `SpringExtension`, a constructor annotated with `@Autowired` and `@Autowired` parameters of test methods and lifecycle methods are injected as well. Field injection is normal in tests, because nobody else creates the test class.

## Context caching, profiles and properties

A context is loaded once and kept in a static cache. Every later test class in the same Java virtual machine (JVM) that asks for the same configuration gets the same context. "The same" is decided by a key that includes the `classes` and `locations`, the active profiles and the test property sources. Two test classes with the same `@SpringJUnitConfig` but different `@ActiveProfiles` therefore get two contexts.

Because the context is shared, a test that changes it (for example the state of a singleton bean) can break later tests. `@DirtiesContext` makes the framework close that context and remove it from the cache, so the next test that needs it loads a fresh one. On a method the default is after that method (`AFTER_METHOD`). On a class the default is after the last test of the class (`AFTER_CLASS`). Every reload costs time, so this is the exception.

`@ActiveProfiles("test")` is the way to choose profiles in a test: a bean marked `@Profile("test")` is registered, a bean marked `@Profile("prod")` is not. Test property sources win over most other sources:

| Source | Precedence |
|---|---|
| `@TestPropertySource(properties = ...)`, inlined | Highest of the three |
| `@TestPropertySource(locations = ...)`, files | Below the inlined properties |
| Operating system environment, Java system properties, `@PropertySource` of the application | Below both |

A path such as `"test.properties"` is relative to the package of the test class. A path that starts with a slash is relative to the root of the classpath.

## Tests that use a database

**Transactions.** Put `@Transactional` on a test method or a test class, and the framework starts a transaction before the test and **rolls it back** afterwards, so the database is left unchanged. This needs a `PlatformTransactionManager` bean in the test's context. `@BeforeEach` and `@AfterEach` methods run inside that transaction, `@BeforeAll` and `@AfterAll` methods do not. `@Commit`, which is the same as `@Rollback(false)`, commits instead. Methods marked `@BeforeTransaction` or `@AfterTransaction` run outside the transaction. A test without `@Transactional` has no test-managed transaction: what the tested code commits stays in the database.

**SQL scripts.** `@Sql` runs scripts against the `DataSource` of the context.

```java
@Test
@Sql("/test-data.sql")
@Sql(scripts = "/cleanup.sql", executionPhase = Sql.ExecutionPhase.AFTER_TEST_METHOD)
void findsAccounts() { /* ... */ }
```

| About `@Sql` | Behaviour |
|---|---|
| Default execution phase | `BEFORE_TEST_METHOD` |
| The other phase | `AFTER_TEST_METHOD` |
| Declared on the class | Applies to every test method of the class |
| Declared on class and method | The method-level declaration overrides the class-level one, unless `@SqlMergeMode(MERGE)` is set |
| In a `@Transactional` test | By default the script runs in the test's transaction and is rolled back with it |

**Newer versions:** Spring Framework 6.1 adds the execution phases `BEFORE_TEST_CLASS` and `AFTER_TEST_CLASS`.

**Embedded databases.** An in-memory database starts with the context and needs no installation, which makes it a good fit for tests. `EmbeddedDatabaseBuilder` creates one. The result is an `EmbeddedDatabase`, which is a `DataSource`. The default type is HSQL; H2 and Derby are the other two.

```java
@Bean
DataSource dataSource() {
    return new EmbeddedDatabaseBuilder()
        .setType(EmbeddedDatabaseType.H2)
        .addScript("classpath:schema.sql")
        .build();
}
```

## Exam traps

- **`@BeforeAll` on an instance method.** It must be `static`, because by default there is a new test instance for every test method.
- **"Every test class gets its own context."** The context is cached and shared by all test classes with the same configuration, for the whole run in one JVM.
- **`@DirtiesContext` to undo database changes.** It rebuilds the whole context, which is slow. Undoing changes is the job of `@Transactional` on the test.
- **"A `@Transactional` test commits when it passes."** It rolls back by default, whether the test passes or fails. Only `@Commit` or `@Rollback(false)` commits.
- **`@Profile("test")` on the test class to switch a profile on.** `@Profile` decides whether a bean is registered. `@ActiveProfiles` activates profiles for a test.
- **"A class-level `@Sql` runs once for the class."** In these versions it runs for every test method. A method-level `@Sql` replaces it by default and is not added to it.
- **`@TestPropertySource` on a single test method.** It is a class-level annotation, like `@ActiveProfiles` and `@ContextConfiguration`, because the context is configured per class.
- **"The test's `@BeforeEach` data stays in the database."** In a transactional test, `@BeforeEach` runs in the same transaction and is rolled back too.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "created with `new`", "mock collaborators", "no container" | Unit test |
| "verify the wiring", "load the application context" | Integration test with the TestContext framework |
| "runs once before all tests", "must be static" | `@BeforeAll` |
| "skip this test for now" | `@Disabled` |
| "shortcut for `@ExtendWith` and `@ContextConfiguration`" | `@SpringJUnitConfig` |
| "how many times is the context loaded" | Context caching: once per distinct configuration |
| "test changed a singleton bean", "needs a fresh context" | `@DirtiesContext` |
| "use the embedded database beans in the test" | `@ActiveProfiles` |
| "override a property for this test class" | `@TestPropertySource` |
| "database unchanged after the test" | `@Transactional` on the test, rollback by default |
| "keep the data after the test" | `@Commit` or `@Rollback(false)` |
| "insert rows before the test method", "clean up after it" | `@Sql`, `executionPhase` |

## Read more

- [Integration testing: goals and overview](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/testing.html#integration-testing)
- [SpringExtension for JUnit Jupiter](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/testing.html#testcontext-junit-jupiter-extension)
- [Context caching](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/testing.html#testcontext-ctx-management-caching)
- [Context configuration with environment profiles](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/testing.html#testcontext-ctx-management-env-profiles)
- [Transaction management in tests](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/testing.html#testcontext-tx)
- [Executing SQL scripts declaratively with @Sql](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/testing.html#testcontext-executing-sql-declaratively)
