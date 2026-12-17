---
id: core-config
title: "Java configuration: the application context, @Configuration, @Bean and scopes"
domain: core
competency: core-config
order: 1
minutes: 17
---

## The idea

An application is a set of objects that need each other. When every object creates its own collaborators with `new`, the wiring is spread over the whole code base, and you cannot swap the real database for a test one without editing classes. Spring turns this around. You describe the objects and what each one needs, and a container creates them, hands every object its dependencies and manages it until shutdown. This is inversion of control (IoC), also called dependency injection (DI). An object that the container manages is a bean.

The container is the `ApplicationContext`. It reads configuration metadata, which you can write as XML, as annotations on your own classes, or as Java code. This lesson is about the Java code: a class marked `@Configuration` with `@Bean` methods. Read a `@Bean` method as a recipe. Spring calls it, takes the object it returns and registers that object as a bean. You write how the object is built; the container decides when the recipe runs and how often. "How often" is the scope of the bean.

## The container and getting beans out of it

`BeanFactory` is the basic container interface. `ApplicationContext` is a sub-interface of it and adds easier integration with aspect-oriented programming (AOP), message resources for internationalization, event publication and web-specific contexts. Applications use an `ApplicationContext`.

```java
ApplicationContext ctx = new AnnotationConfigApplicationContext(AppConfig.class);

TransferService a = ctx.getBean(TransferService.class);
TransferService b = ctx.getBean("transferService", TransferService.class);
Object c = ctx.getBean("transferService");   // needs a cast
```

| Call | Looks up by | Fails with |
|---|---|---|
| `getBean(Class)` | Type | `NoSuchBeanDefinitionException` when no bean matches, `NoUniqueBeanDefinitionException` when more than one matches |
| `getBean(String, Class)` | Name, then checks the type | `NoSuchBeanDefinitionException`, or `BeanNotOfRequiredTypeException` when the bean has another type |
| `getBean(String)` | Name, returns `Object` | `NoSuchBeanDefinitionException` |

`AnnotationConfigApplicationContext` takes `@Configuration` classes and also plain `@Component` classes. With its no-argument constructor you call `register(...)` and then `refresh()` yourself. In a Spring Boot application `SpringApplication.run(...)` creates the context and returns it as a `ConfigurableApplicationContext`.

By default the context creates every singleton bean while it starts, so a configuration mistake shows up at startup and not hours later. `@Lazy` on a bean postpones creation until the bean is first needed.

## Defining beans with @Configuration and @Bean

```java
@Configuration
public class AppConfig {

    @Bean
    public TransferService transferService(AccountRepository repository) {
        return new TransferServiceImpl(repository);
    }

    @Bean
    public AccountRepository accountRepository() {
        return new JdbcAccountRepository(dataSource());
    }

    @Bean
    public DataSource dataSource() { /* build and return it */ }
}
```

| What | Rule |
|---|---|
| Bean name | The method name. `@Bean("mainRepo")` replaces it; several names give one name plus aliases |
| Bean type | The declared return type is what Spring knows before the bean exists. Declare a type at least as specific as the injection points need |
| Scope | Singleton, unless `@Scope` says otherwise |
| Laziness, order, profile | Separate annotations next to `@Bean`: `@Lazy`, `@DependsOn`, `@Primary`, `@Profile`, `@Scope`. They are not attributes of `@Bean` |
| Init and destroy | `@Bean(initMethod = "...", destroyMethod = "...")`. A public `close()` or `shutdown()` method is found without naming it; `destroyMethod = ""` switches that off |

`@Bean` is the way to turn a class into a bean when you cannot put an annotation on it, such as a `DataSource` from a library.

## Dependencies between beans

There are two ways to give one bean another, and the exam shows both.

| Way | Example | Works where |
|---|---|---|
| Method parameter | `transferService(AccountRepository repository)` | Everywhere. Spring resolves each parameter by type, like constructor injection. The bean may come from another configuration class |
| Call another `@Bean` method | `new JdbcAccountRepository(dataSource())` | Only between `@Bean` methods of a `@Configuration` class |

The second way looks as if every call builds a new `DataSource`. It does not. Spring creates a subclass of each `@Configuration` class at startup with CGLIB (a library for generating classes at run time). In that subclass a `@Bean` method first asks the container for the bean and only calls your code when the bean does not exist yet. Three `@Bean` methods that call `dataSource()` all receive the same singleton.

Two things follow from the subclass:

- A `@Configuration` class must not be `final`, and its `@Bean` methods must not be `final` or `private`.
- A `@Bean` method in a class that is not a `@Configuration` class, for example in a `@Component`, runs in "lite" mode. There is no subclass, so a call to another `@Bean` method is a normal Java call that returns a new object, not the bean from the container. `@Configuration(proxyBeanMethods = false)` behaves the same. Use method parameters there.

A configuration class is a bean itself, so it can also receive dependencies through a constructor or an `@Autowired` field. A `@Bean` method that returns a `BeanFactoryPostProcessor`, such as `PropertySourcesPlaceholderConfigurer`, should be `static`, so that Spring can call it without creating the configuration class first.

## Several configuration classes

Splitting configuration by layer (web, services, infrastructure) lets a test replace one part, typically the infrastructure.

```java
@Configuration
@Import({ServiceConfig.class, RepositoryConfig.class})
public class AppConfig { }
```

| Need | Use |
|---|---|
| Load several configuration classes | Pass them all to the context, or pass one class that names the others in `@Import` |
| Load an XML bean file from Java configuration | `@ImportResource("classpath:legacy-config.xml")` |
| Use a bean that another configuration class defines | A parameter of the `@Bean` method (preferred), or `@Autowired` in the configuration class |
| Pick up configuration classes without listing them | Component scanning: `@Configuration` is itself annotated with `@Component` |

`@Import` also accepts regular component classes. A `static` nested `@Configuration` class is registered together with its enclosing class.

## Bean scopes

| Scope | Instances | Notes |
|---|---|---|
| `singleton` (default) | One per container and per bean definition | Two bean definitions of the same class give two objects. This is not the "one per class loader" singleton pattern |
| `prototype` | A new one for every `getBean` call and every injection point | Spring creates and initializes it, then keeps no record of it: destruction callbacks are not called |
| `request` | One per HTTP request | Web-aware context only |
| `session` | One per HTTP session | Web-aware context only |
| `application` | One per `ServletContext` | Web-aware context only |
| `websocket` | One per WebSocket session | Web-aware context only |

```java
@Bean
@Scope("prototype")
public ShoppingCart shoppingCart() {
    return new ShoppingCart();
}
```

A dependency is injected once, when the receiving bean is created. A singleton that has a prototype bean injected therefore keeps the same instance for its whole life. To get a fresh instance on each use, inject an `ObjectProvider<ShoppingCart>` and call `getObject()`, or give the prototype a scoped proxy with `@Scope(value = "prototype", proxyMode = ScopedProxyMode.TARGET_CLASS)`. The same proxy is how a request-scoped or session-scoped bean is injected into a singleton: the singleton holds the proxy, and each call goes to the instance of the current request or session. `@RequestScope` and `@SessionScope` set that proxy mode for you.

## Exam traps

- **"A singleton bean exists once per JVM."** It exists once per container and per bean definition. Two `@Bean` methods that return the same class make two singletons.
- **"Calling a `@Bean` method twice creates two objects."** Not inside a `@Configuration` class, where the CGLIB subclass returns the existing bean. It does in a `@Component` class.
- **"A prototype bean injected into a singleton is new on every method call."** Injection happens once. Without a provider or a scoped proxy the singleton keeps one instance.
- **"Spring calls the destroy method of prototype beans at shutdown."** It runs initialization callbacks for every scope, but destruction callbacks are not called for prototypes.
- **"The name of a `@Bean` is its class name."** It is the method name. The class name with a lower-case first letter is the default for scanned components.
- **"`getBean(Class)` returns the first of two matching beans."** It throws `NoUniqueBeanDefinitionException`.
- **"`@Import` loads XML files."** `@Import` takes classes. XML needs `@ImportResource`.
- **"The `request` scope works in any context."** The four web scopes need a web-aware `ApplicationContext`.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "class from a third-party library must become a bean" | A `@Bean` method in a `@Configuration` class |
| "how many instances are created" with `@Bean` methods calling each other | One per singleton in a `@Configuration` class (CGLIB subclass); more in lite mode |
| "the configuration class is declared `final`" | Fails with the default `proxyBeanMethods = true` |
| "more than one bean of the requested type" | `NoUniqueBeanDefinitionException` |
| "split the configuration", "combine configuration classes" | `@Import`, or several classes passed to the context |
| "a new instance each time it is requested" | `@Scope("prototype")` |
| "stateful bean per user in a singleton service" | Session scope with a scoped proxy |
| "default scope" | `singleton` |
| "created only when first used" | `@Lazy` |

## Read more

- [Introduction to the Spring IoC container and beans](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-introduction)
- [Basic concepts: @Bean and @Configuration](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-java-basic-concepts)
- [How Java-based configuration works internally](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-java-further-information-java-config)
- [Composing Java-based configurations](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-java-composing-configuration-classes)
- [Bean scopes](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-factory-scopes)
- [Using the container](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-factory-client)
