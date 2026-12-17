---
id: core-lifecycle
title: "The bean lifecycle: post-processors, proxies, creation order and injection by type"
domain: core
competency: core-lifecycle
order: 4
minutes: 18
---

## The idea

An application context does not simply call `new` on your classes. It first reads the configuration into **bean definitions** (recipes), lets post-processors change those recipes, and only then builds the objects, one bean at a time, in a fixed sequence of steps. Near the end of that sequence the object you wrote may be replaced by a **proxy**, which is how transactions, security and your own aspects get in. Exam questions ask where in the sequence something happens, and what follows from that.

A context lives through three phases:

| Phase | What happens |
|---|---|
| Initialization | Bean definitions are loaded and post-processed, then every singleton that is not lazy is created, injected and initialized |
| Use | The application calls the beans, often through proxies |
| Destruction | The context is closed: destruction callbacks run on singletons, and the context cannot be used again |

## The initialization phase, step by step

1. **Load bean definitions** from `@Configuration` classes and component scanning. No bean exists yet.
2. **Run every `BeanFactoryPostProcessor`**. It may read and change the definitions.
3. For each bean, **instantiate** it (constructor or `@Bean` method, with constructor injection).
4. **Inject** the remaining dependencies (fields and setters).
5. Call `postProcessBeforeInitialization` of every `BeanPostProcessor`. `@PostConstruct` methods are invoked in this step, by the `CommonAnnotationBeanPostProcessor`.
6. Call the other **initializers**: `InitializingBean.afterPropertiesSet()`, then a custom init method (`@Bean(initMethod = "...")`).
7. Call `postProcessAfterInitialization` of every `BeanPostProcessor`. **This is where a bean is usually wrapped in a proxy.**

Because the proxy is added in step 7, initialization callbacks run on the raw object: advice such as `@Transactional` does not apply when the container calls a `@PostConstruct` method.

The destruction phase starts when the context is closed with `close()`, or by the Java virtual machine (JVM) shutdown hook that `registerShutdownHook()` installs (Spring Boot registers it for you). The callbacks run in the order `@PreDestroy`, `DisposableBean.destroy()`, custom destroy method, and for singletons only: the container keeps no record of a prototype bean, so its destruction callbacks are never called.

## The two kinds of post-processor

| | `BeanFactoryPostProcessor` | `BeanPostProcessor` |
|---|---|---|
| Works on | Bean **definitions** (the configuration metadata) | Bean **instances** |
| Runs | Once, before any other bean is instantiated | For every bean that is created, before and after its initializers |
| Method | `postProcessBeanFactory(ConfigurableListableBeanFactory)` | `postProcessBeforeInitialization(bean, name)` and `postProcessAfterInitialization(bean, name)` |
| May | Change property values or other metadata of a definition | Return the bean, a changed bean or a wrapper (proxy) around it |
| Examples in Spring | `PropertySourcesPlaceholderConfigurer` (resolves `${...}` placeholders) | `AutowiredAnnotationBeanPostProcessor`, `CommonAnnotationBeanPostProcessor`, the AOP auto-proxy creator |

Both are ordinary beans that an `ApplicationContext` detects by type and applies automatically, in the context they are defined in. Order several of them with the `Ordered` interface; the `@Order` annotation is not taken into account for post-processors. A `BeanFactoryPostProcessor` must not call `getBean()`: that creates beans too early, before the bean post-processors are in place.

Declare the `@Bean` method of a post-processor `static`:

```java
@Configuration
public class AppConfig {

    @Value("${app.region}")
    private String region;

    @Bean
    public static PropertySourcesPlaceholderConfigurer placeholderConfigurer() {
        return new PropertySourcesPlaceholderConfigurer();
    }
}
```

A non-static `@Bean` method needs an instance of its configuration class. For a `BeanFactoryPostProcessor` that forces Spring to create `AppConfig` at the very start, before the bean post-processors that handle `@Autowired`, `@Value` and `@PostConstruct` exist, so those annotations on `AppConfig` may be ignored. A static method is called without creating `AppConfig`.

## How proxies add behaviour

A proxy stands in for the bean. It has the same methods, runs extra code (start a transaction, check a role, log) and then delegates to the real object, the **target**. The bean post-processor returns the proxy, so the proxy is what the container injects everywhere.

| | JDK dynamic proxy | CGLIB proxy |
|---|---|---|
| How it is made | A class generated at runtime that implements the target's **interfaces** | A **subclass** of the target class generated at runtime |
| Spring Framework default | Used when the target implements at least one interface | Used when it implements none, or when `proxyTargetClass = true` |
| Spring Boot 2.5 default | Only after you set `spring.aop.proxy-target-class=false`, and then by the rule above | Used for every proxied bean (`spring.aop.proxy-target-class` is `true`) |
| Type of the proxy | The interfaces, **not** the target class | The target class |
| Methods it can intercept | Public methods of the interfaces | Public and protected methods (package-visible ones too) |
| Limits | Cannot be injected where the concrete class is asked for | `final` methods cannot be advised, and a `final` class cannot be subclassed |

Two limits hold for both kinds. Private methods are never intercepted. And only calls that come in through the proxy are intercepted: when the target calls another of its methods on `this`, the proxy is bypassed.

## Creation order

An `ApplicationContext` creates all singletons eagerly at startup, in an order that Spring derives:

| Rule | Effect |
|---|---|
| Dependencies | A bean that is injected into another bean is created and fully configured first |
| `@DependsOn("a")` on a component class or `@Bean` method | Bean `a` is created before the annotated bean, although it is not injected. Between singletons the annotated bean is also destroyed first |
| `@Lazy` on a bean | Created when first requested, not at startup. If an eager singleton depends on it, it is created at startup after all |
| `@Lazy` on an injection point | A lazy-resolution proxy is injected; the real bean is resolved on first use |
| `@Order` | Does **not** change startup order. It sorts beans that are injected as a list or array |

```java
@Component
@DependsOn("schemaMigrator")
public class ReportCache { ... }
```

Use `@DependsOn` when a bean relies on a side effect of another bean's initialization, not on the bean itself.

## Injection by type without surprises

`@Autowired` looks for beans by type. For a single-valued injection point Spring decides like this:

1. Collect all beans that match the type. None: `NoSuchBeanDefinitionException` (unless the dependency is optional). Exactly one: inject it.
2. Several: a `@Qualifier` on the injection point narrows the candidates. Its value matches a `@Qualifier` on the bean or, as a fallback, the bean name.
3. Still several: the bean marked `@Primary` is taken.
4. Still several: the candidate whose bean name equals the field or parameter name is taken.
5. Otherwise the context fails to start with `NoUniqueBeanDefinitionException`.

A bean name is the uncapitalized class name for a scanned component (`SmsSender` becomes `smsSender`) and the method name for a `@Bean` method, so `@Qualifier("smsSender")` selects that component.

Ask for a collection when you want all of them. `List<Sender>`, `Set<Sender>` and `Sender[]` receive every bean of the type (a list or array sorted by `@Order` or `Ordered`), and `Map<String, Sender>` receives them keyed by bean name. `@Primary` plays no part there; a `@Qualifier` filters the collection.

**Newer versions:** Spring Framework 6.2 adds `@Fallback`, the opposite of `@Primary`: a bean marked with it is only injected when no regular candidate is left.

## Exam traps

- **"A `BeanPostProcessor` changes bean definitions."** No. Definitions are the business of a `BeanFactoryPostProcessor`; a `BeanPostProcessor` gets finished instances.
- **"Advice applies to `@PostConstruct` methods."** The proxy is created after initialization, so the callback runs on the raw bean.
- **"Spring always uses CGLIB" or "always uses JDK proxies."** Plain Spring Framework chooses by interface, Spring Boot defaults to CGLIB, and CGLIB cannot advise `final` methods.
- **"`@Order` controls which singleton is created first."** Only dependencies and `@DependsOn` do.
- **"A `@Lazy` bean is never created at startup."** It is, when an eager singleton depends on it.
- **"`@Primary` beats `@Qualifier`."** The qualifier narrows the candidates first, so it wins.
- **"`@Autowired(required = false)` fixes two candidates."** It only allows zero candidates. Two candidates stay ambiguous.
- **"`@PreDestroy` runs for every bean."** Not for prototype beans.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "modify bean definitions", "before any bean is instantiated" | `BeanFactoryPostProcessor` |
| "for each bean instance", "wrap the bean", "before and after initialization" | `BeanPostProcessor` |
| "why is this `@Bean` method static" | A post-processor, needed before its configuration class is created |
| "implements an interface" (Spring Framework default) | JDK dynamic proxy |
| "no interface", "`proxyTargetClass = true`", Spring Boot | CGLIB proxy, a subclass |
| "calls another method of the same class" | Self-invocation: the proxy is bypassed |
| "must be created before, but is not injected" | `@DependsOn` |
| "expected single matching bean but found 2" | `@Qualifier`, `@Primary` or a matching field name |
| "all implementations of an interface" | Inject a `List` or `Map<String, T>` |

## Read more

- [Container extension points](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-factory-extension)
- [Lifecycle callbacks](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-factory-lifecycle)
- [Proxying mechanisms](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#aop-proxying)
- [Using depends-on](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-factory-dependson) and [lazy-initialized beans](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-factory-lazy-init)
- [Fine-tuning autowiring with `@Primary`](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-autowired-annotation-primary) and [with qualifiers](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-autowired-annotation-qualifiers)
- [`BeanFactory` Javadoc: the order of the lifecycle methods](https://docs.spring.io/spring-framework/docs/5.3.x/javadoc-api/org/springframework/beans/factory/BeanFactory.html)
