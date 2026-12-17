---
id: core-annotations
title: "Annotation-based configuration: component scanning, @Autowired, stereotypes, @PostConstruct and @PreDestroy"
domain: core
competency: core-annotations
order: 3
minutes: 17
---

## The idea

With Java configuration you write one `@Bean` method for every bean. For fifty services of your own that is fifty methods that only call a constructor. Annotation-based configuration moves that information onto the class itself. A stereotype annotation such as `@Component` says "make a bean of this class". `@Autowired` says "give me this collaborator". Component scanning searches packages for the annotated classes.

It happens in two steps. First the scan registers a bean definition for every candidate class it finds. Later, when a bean is created, post-processors of the container read the annotations inside the class, inject the dependencies and call the lifecycle methods. Nothing is generated at compile time. An object that you create yourself with `new` is not a bean and gets nothing injected.

Annotations and `@Bean` methods work together in one context. The question is which one fits which class.

## Component scanning and stereotypes

```java
@Configuration
@ComponentScan("com.bank.transfer")
public class AppConfig { }
```

| Fact | Detail |
|---|---|
| No package given | The scan starts at the package of the class that carries `@ComponentScan` and includes its sub-packages |
| Spring Boot | `@SpringBootApplication` includes `@ComponentScan`, so the scan starts at the package of the application class |
| What is found | Classes with `@Component` or with an annotation that is itself annotated with `@Component` |
| Bean name | The simple class name with a lower-case first letter: `TransferServiceImpl` becomes `transferServiceImpl`. `@Service("transfers")` sets another name |
| Scope | Singleton. Put `@Scope` on the class to change it |
| Narrowing or widening | `includeFilters` and `excludeFilters` of `@ComponentScan` |

| Stereotype | For | Extra behaviour |
|---|---|---|
| `@Component` | Any Spring-managed class | None |
| `@Service` | Service layer | None today; it documents the role and is a target for pointcuts |
| `@Repository` | Data access layer | Marks the class for automatic translation of persistence exceptions |
| `@Controller` | Web layer | Spring MVC treats the class as a request handler. `@RestController` is `@Controller` plus `@ResponseBody` |
| `@Configuration` | Source of `@Bean` methods | Also annotated with `@Component`, so a scan finds it |

You can build your own stereotype by annotating an annotation with `@Component`.

## @Autowired

| Injection point | Facts |
|---|---|
| Constructor | With exactly one constructor, `@Autowired` is not needed. With several, mark the one to use. Fields can be `final`, and the object is never half-built |
| Field | Set right after construction, before any method is called. Does not have to be public |
| Setter or other method | Called after the fields are set. Any name, any number of parameters |

The order is always: constructor, fields, methods, then `@PostConstruct`.

`@Autowired` selects **by type**. One matching bean is injected. No matching bean makes startup fail, because a dependency is required by default (the cause is a `NoSuchBeanDefinitionException`). With several matching beans, a `@Qualifier` at the injection point narrows the candidates. Without one, a bean marked `@Primary` wins, and after that a bean whose name equals the field or parameter name. If nothing decides, startup fails with a `NoUniqueBeanDefinitionException`.

```java
@Service
public class TransferService {

    private final AccountRepository accounts;
    private FeePolicy feePolicy = new NoFeePolicy();

    public TransferService(@Qualifier("jdbcAccounts") AccountRepository accounts) {
        this.accounts = accounts;
    }

    @Autowired(required = false)
    public void setFeePolicy(FeePolicy feePolicy) {
        this.feePolicy = feePolicy;
    }
}
```

`@Qualifier("jdbcAccounts")` on a field or parameter narrows the beans of the matching type to the one with that qualifier value. A bean gets a qualifier value from `@Qualifier` on its class or `@Bean` method; without one, its bean name counts as the value.

| Optional dependency | When no bean matches |
|---|---|
| `@Autowired(required = false)` on a field | The field keeps its value |
| `@Autowired(required = false)` on a method | The method is not called at all, even if only one of its parameters is missing |
| `Optional<FeePolicy>` as the type | An empty `Optional` is injected |
| `@Nullable` on a parameter | `null` is injected |

A `List<FeePolicy>`, an array or a `Map<String, FeePolicy>` receives all beans of the type; the map keys are the bean names.

Two annotations from Java standards (Java Specification Requests, JSR) do similar work. `@Inject` (JSR-330) is used like `@Autowired` but has no `required` attribute. `@Resource` (JSR-250) selects by bean name first and works only on fields and single-argument setters.

## @PostConstruct and @PreDestroy

```java
@Component
public class RateCache {

    @Autowired
    private RateClient client;

    @PostConstruct
    void load() { /* client is available here */ }

    @PreDestroy
    void flush() { /* runs when the context is closed */ }
}
```

- Both come from `javax.annotation` (JSR-250), not from Spring. The `CommonAnnotationBeanPostProcessor` handles them, and annotation-based contexts register it for you. From JDK 11 on, the package is no longer part of the JDK: add the `javax.annotation-api` library.
- `@PostConstruct` runs after all dependencies are injected. In a constructor, field-injected and setter-injected dependencies are still `null`, so initialization code that needs them belongs here.
- `@PreDestroy` runs when the context is closed: by `close()` on a `ConfigurableApplicationContext`, or at JVM shutdown when a shutdown hook is registered (`registerShutdownHook()`). A Spring Boot application registers that hook itself. It is not called for prototype beans.
- For a class you cannot annotate, name the methods in the bean definition: `@Bean(initMethod = "start", destroyMethod = "stop")`.

When one bean uses several mechanisms, the order is fixed:

| Step | Initialization | Destruction |
|---|---|---|
| 1 | `@PostConstruct` method | `@PreDestroy` method |
| 2 | `afterPropertiesSet()` of `InitializingBean` | `destroy()` of `DisposableBean` |
| 3 | Custom init method (`initMethod`) | Custom destroy method (`destroyMethod`) |

**Newer versions:** Spring Framework 6 and Spring Boot 3 use `jakarta.annotation.PostConstruct` and `jakarta.annotation.PreDestroy`.

## Which style when

| Situation | Choose | Why |
|---|---|---|
| Your own services, repositories and controllers | Stereotype, component scan, constructor injection | Little code; the wiring sits next to the class |
| A class from a library | `@Bean` method | You cannot annotate its source |
| Building the object needs logic, or the implementation is chosen in code | `@Bean` method | A factory method is plain Java |
| Classes must stay free of Spring annotations, or all wiring must be in one place | `@Bean` methods | Annotations spread the configuration over many classes |
| A mandatory dependency | Constructor injection | The bean cannot exist without it, and it can be `final` |
| An optional dependency with a sensible default | Setter injection | The default stays when no bean is there |

The Spring team recommends constructor injection for required dependencies and setters for optional ones. A typical application mixes both styles: it scans its own components and declares infrastructure, such as a `DataSource`, in `@Bean` methods.

## Exam traps

- **"A constructor needs `@Autowired`."** Not when the class has a single constructor.
- **"`@Autowired` injects by name."** By type. A name only helps to choose between several beans of the type.
- **"If no bean matches, the field stays `null`."** Startup fails, unless the dependency is marked optional.
- **"`@Service` makes a class transactional."** It adds no behaviour. Of the stereotypes only `@Repository` (exception translation) and `@Controller` (web handler) do more than `@Component`.
- **"`@ComponentScan` without attributes scans the whole classpath."** It scans the package of the annotated class and below.
- **"Injected fields can be used in the constructor."** Fields are set after the constructor returns. Use `@PostConstruct`.
- **"`@PostConstruct` is a Spring annotation."** It is `javax.annotation.PostConstruct`.
- **"`@Qualifier` fetches a bean by name, whatever its type."** It only narrows the beans that already match the type.
- **"`@Inject(required = false)`."** `@Inject` has no such attribute. Use `Optional`.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "detected automatically", "without declaring it in a configuration class" | Stereotype annotation plus `@ComponentScan` |
| "translate persistence exceptions" | `@Repository` |
| "two beans implement the interface" | `@Qualifier` at the injection point, or `@Primary` on one bean |
| "the dependency may be absent" | `@Autowired(required = false)`, `Optional<T>` or `@Nullable` |
| "immutable", "`final` field", "mandatory dependency" | Constructor injection |
| "after all dependencies have been injected" | `@PostConstruct` |
| "release resources when the context closes" | `@PreDestroy`, or `destroyMethod` of `@Bean` |
| "class from a library needs an init method" | `@Bean(initMethod = "...")` |
| "order of initialization callbacks" | `@PostConstruct`, `afterPropertiesSet()`, custom init method |

## Read more

- [Annotation-based container configuration](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-annotation-config)
- [Using @Autowired](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-autowired-annotation)
- [Fine-tuning annotation-based autowiring with qualifiers](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-autowired-annotation-qualifiers)
- [Using @PostConstruct and @PreDestroy](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-postconstruct-and-predestroy-annotations)
- [Classpath scanning and managed components](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-classpath-scanning)
- [Constructor-based or setter-based dependency injection](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-setter-injection)
