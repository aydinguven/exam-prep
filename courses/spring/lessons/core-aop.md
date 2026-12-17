---
id: core-aop
title: "Aspect-oriented programming: aspects, pointcut expressions and the types of advice"
domain: core
competency: core-aop
order: 5
minutes: 18
---

## The idea

Some requirements do not belong to one class: logging, security checks, transactions, caching, timing. They are **cross-cutting concerns**. Written by hand they cause two problems. **Tangling**: one method mixes its business logic with several of these concerns. **Scattering**: the same few lines are repeated in many classes, and a change means touching all of them.

Aspect-oriented programming (AOP) puts such a concern in one class, the **aspect**, and states separately where it applies. Spring AOP does this with the proxies from the previous lesson: when a bean has methods that an aspect selects, Spring wraps the bean in a proxy, and the proxy runs the aspect's code around the call. The business class contains no trace of it.

## The vocabulary

| Term | Meaning | In Spring AOP |
|---|---|---|
| Join point | A point in the execution of the program | Always the execution of a method on a Spring bean |
| Pointcut | An expression that selects join points | Written in the AspectJ pointcut language |
| Advice | The code that runs at the selected join points | A method annotated with `@Before`, `@Around` and so on |
| Aspect | The module that holds pointcuts and advice | A bean whose class has `@Aspect` |
| Target object | The object that is advised | The bean behind the proxy |
| AOP proxy | The object that applies the advice | A JDK dynamic proxy or a CGLIB proxy |
| Weaving | Linking aspects to the objects they advise | At runtime, by creating proxies. No special compiler |

## Writing and enabling an aspect

```java
@Aspect
@Component
public class CallLogger {

    @Before("execution(* com.acme.service.*.*(..))")
    public void logCall(JoinPoint jp) {
        log.info("Calling {}", jp.getSignature());
    }
}
```

Three things must be true before this advice runs:

| Requirement | Detail |
|---|---|
| Aspect support is enabled | `@EnableAspectJAutoProxy` on a `@Configuration` class. Spring Boot does this itself when `spring-boot-starter-aop` is on the classpath (`spring.aop.auto` is `true`) |
| The class has `@Aspect` | The annotation comes from AspectJ (`aspectjweaver` must be on the classpath). Spring only uses the annotations; the runtime is still proxy-based Spring AOP |
| The aspect is a bean | `@Aspect` does **not** make the class a component. Add `@Component` or declare a `@Bean` method |

## Pointcut expressions

The designator used most is `execution`. Its form is `execution([modifiers] return-type [declaring-type.]method-name(parameters) [throws])`: only the return type, the method name and the parameters are required.

| Wildcard | Meaning |
|---|---|
| `*` | Any return type, or any one name (type, method, package level), or part of a name: `find*` |
| `..` in a package | This package and all its sub-packages |
| `(..)` | Any number of parameters, also none |
| `(*)` | Exactly one parameter of any type. `(*, String)`: two, the second a `String` |
| `()` | No parameters |

| Expression | Matches the execution of |
|---|---|
| `execution(public * *(..))` | Any public method |
| `execution(* set*(..))` | Any method whose name starts with `set` |
| `execution(* com.acme.service.*.*(..))` | Any method of a type in the package `service` |
| `execution(* com.acme.service..*.*(..))` | The same, plus all sub-packages |
| `execution(* com.acme.service.OrderService.*(..))` | Any method defined by `OrderService` |
| `execution(void com.acme..*Repository.save(*))` | `void save` with one parameter, in types under `com.acme` whose name ends in `Repository` |

Other designators that Spring AOP supports:

| Designator | Selects methods |
|---|---|
| `within(com.acme.service..*)` | Declared in the matching types |
| `@annotation(com.acme.Audited)` | That carry the annotation themselves |
| `@within(com.acme.Audited)` | Declared in a type that carries the annotation |
| `bean(*Service)` | Of beans with a matching name. Exists only in Spring AOP |
| `args(java.lang.String)` | With one argument, which is a `String` at runtime |

Combine expressions with `&&`, `||` and `!`. A **named pointcut** is a `@Pointcut` on an empty `void` method; advice refers to it by the method name, so an expression is written once.

```java
@Pointcut("within(com.acme.service..*)")
public void inServiceLayer() {}

@Pointcut("execution(public * *(..))")
public void publicMethod() {}

@Before("inServiceLayer() && publicMethod()")
public void check() { ... }
```

## The types of advice

| Annotation | Runs | What it can do | Typical use |
|---|---|---|---|
| `@Before` | Before the method | Stop the call only by throwing an exception | Checks, logging |
| `@AfterReturning` | After the method returns normally | Read the result (`returning = "name"`) | Auditing results |
| `@AfterThrowing` | After the method throws | Read the exception (`throwing = "name"`). The exception still reaches the caller, unless the advice throws another one | Logging or translating errors |
| `@After` | After the method, however it ends (like `finally`) | No access to the result or the exception | Releasing resources |
| `@Around` | Around the method | Everything: decide if and when the method runs, change the result, catch the exception | Timing, caching, retry |

Use the least powerful advice that does the job. Any advice method may take a `JoinPoint` as its **first** parameter: `getSignature()`, `getArgs()`, `getTarget()` (the target) and `getThis()` (the proxy). The type of the parameter named in `returning` or `throwing` also restricts when the advice runs: `DataAccessException ex` means only for that exception type.

Around advice is the only one that calls the target itself:

```java
@Around("@annotation(com.acme.Timed)")
public Object time(ProceedingJoinPoint pjp) throws Throwable {
    long start = System.nanoTime();
    try {
        return pjp.proceed();
    } finally {
        log.info("{} took {} ns", pjp.getSignature(), System.nanoTime() - start);
    }
}
```

Its first parameter must be a `ProceedingJoinPoint`. Without the call to `proceed()` the target method does not run. What the advice returns is what the caller receives, so return the result of `proceed()`; with a `void` advice method the caller always gets `null`.

Order: several aspects on one join point run in an undefined order unless they have `@Order` or implement `Ordered`. The lower value has the higher precedence: it runs first on the way in and last on the way out.

## Limits of proxy-based AOP

- Only **method executions on Spring beans** can be advised. Not field access, not constructors, not objects created with `new`.
- **Self-invocation is not advised.** A call from one method to another on `this` never passes the proxy.
- A JDK dynamic proxy intercepts only public methods of the interfaces. A CGLIB proxy intercepts public and protected methods, but no `final` ones. Private methods are never advised.
- An aspect cannot be advised by another aspect.
- Designators of full AspectJ for other kinds of join point, such as `call`, `get` and `set`, are not supported.

When these limits hurt, the alternative is weaving with full AspectJ, which changes the bytecode and needs no proxy.

## Exam traps

- **"`@Aspect` registers the class as a bean."** It does not. Without `@Component` or a `@Bean` method the aspect is never found.
- **"`@After` runs only after success."** It runs after success and after an exception. Success only is `@AfterReturning`.
- **"`@AfterThrowing` handles the exception."** It cannot swallow it. Only `@Around` can catch an exception and return normally.
- **"`@Before` can skip the method."** Only by throwing. Deciding not to call the method is `@Around`.
- **"`ProceedingJoinPoint` works in any advice."** Only in `@Around`. The others take `JoinPoint`.
- **"`com.acme.service.*` includes sub-packages."** One `*` is one level. Sub-packages need `..`.
- **"`(*)` means any parameters."** It means exactly one. Any number is `(..)`.
- **"`@annotation` matches annotated classes."** It looks at the method. For the type use `@within`.
- **"Spring AOP modifies the bytecode of the class."** It creates a proxy at runtime; the class is unchanged.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "the same code repeated in many classes" | Scattering, a cross-cutting concern |
| "an expression that selects methods" | Pointcut |
| "the advice is never executed", aspect has only `@Aspect` | The aspect is not a bean, or `@EnableAspectJAutoProxy` is missing |
| "regardless of the outcome" | `@After` |
| "needs the returned value" | `@AfterReturning` with `returning` |
| "only when an exception is thrown" | `@AfterThrowing` with `throwing` |
| "prevent the call", "replace the result", "measure the time" | `@Around` with `proceed()` |
| "calls another method of the same class" | Self-invocation, not advised |
| "and all sub-packages" | `..` in the type pattern |

## Read more

- [AOP concepts](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#aop-introduction-defn)
- [Enabling @AspectJ support](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#aop-aspectj-support) and [declaring an aspect](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#aop-at-aspectj)
- [Declaring a pointcut](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#aop-pointcuts), with [examples of expressions](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#aop-pointcuts-examples)
- [Declaring advice](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#aop-advice)
- [Understanding AOP proxies](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#aop-understanding-aop-proxies)
- [`AopAutoConfiguration` in Spring Boot](https://docs.spring.io/spring-boot/docs/2.5.x/api/org/springframework/boot/autoconfigure/aop/AopAutoConfiguration.html)
