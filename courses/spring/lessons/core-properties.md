---
id: core-properties
title: "Properties, profiles and SpEL: @PropertySource, @Value, the Environment and @Profile"
domain: core
competency: core-properties
order: 2
minutes: 16
---

## The idea

A database address, a pool size or a mail host differs between your laptop, the test server and production. Such values do not belong in compiled code. Sometimes not only a value differs but the whole bean: an in-memory database during development, a `DataSource` from the application server in production.

Spring puts both behind one object, the `Environment`. It models two things:

- **Properties**: key and value pairs that come from several sources. The `Environment` searches the sources in a fixed order and returns the first hit.
- **Profiles**: named groups of bean definitions. A group is registered only when its profile is active.

Use a property when a value changes, and a profile when a bean definition changes. `@Value` brings property values into your beans, and the Spring Expression Language (SpEL) computes a value when a lookup is not enough.

## Property sources, @PropertySource and the Environment

A plain `StandardEnvironment` starts with two property sources: the Java virtual machine (JVM) system properties (`-Dkey=value`) and the operating system environment variables. System properties are searched first, so they win. Values are not merged: the first source that has the key supplies the value.

`@PropertySource` on a `@Configuration` class adds a properties file to the `Environment`.

```java
@Configuration
@PropertySource("classpath:db.properties")
public class DbConfig {

    @Autowired
    Environment env;

    @Bean
    public ConnectionSettings connectionSettings() {
        String url = env.getProperty("db.url");
        int max = env.getProperty("db.pool.max", Integer.class, 10);
        return new ConnectionSettings(url, max);
    }
}
```

| `@PropertySource` | Fact |
|---|---|
| Location | A resource string such as `classpath:db.properties` or `file:/etc/app/db.properties`. A `${...}` placeholder in the location is resolved against the sources registered so far |
| File is missing | Startup fails. `ignoreResourceNotFound = true` makes the file optional; the default is `false` |
| Several files | The annotation is repeatable. For a key in more than one file, the last one processed wins |
| Formats | `.properties` files and XML properties files. YAML files cannot be loaded this way |
| In Spring Boot | Boot loads `application.properties` or `application.yml` by itself. A `@PropertySource` file ranks below them, and below environment variables, system properties and command-line arguments |

| `Environment` method | Key is missing |
|---|---|
| `getProperty("k")` | Returns `null` |
| `getProperty("k", "fallback")` | Returns the fallback |
| `getProperty("k", Integer.class)` | Returns `null`; otherwise the converted value |
| `getRequiredProperty("k")` | Throws `IllegalStateException` |
| `containsProperty("k")` | Returns `false` |

## @Value

`@Value` injects one value at an injection point: a field, a setter or other method, or a constructor or `@Bean` method parameter.

```java
@Component
public class MailClient {

    public MailClient(@Value("${mail.host}") String host,
                      @Value("${mail.port:25}") int port) {
        // ...
    }
}
```

| Form | Meaning |
|---|---|
| `${mail.host}` | Property placeholder: look the key up in the `Environment` |
| `${mail.port:25}` | The same, with a default after the colon for a missing key |
| `#{...}` | SpEL expression: evaluate it |

Spring converts the text to the target type (`int`, `boolean` and so on), and a comma-separated value can be injected into a `String[]`.

What happens with a missing key and no default depends on who resolves placeholders. Plain Spring falls back to a lenient resolver that injects the text `${mail.host}` unchanged. With a `PropertySourcesPlaceholderConfigurer` bean, startup fails instead. Spring Boot registers that bean for you; in plain Java configuration you declare it in a `static` `@Bean` method.

`@Value` and `@Autowired` are processed by a `BeanPostProcessor`, so they do not work inside your own `BeanPostProcessor` or `BeanFactoryPostProcessor` classes.

## Profiles

```java
@Configuration
@Profile("dev")
public class DevDataConfig {

    @Bean
    public DataSource dataSource() { /* embedded database */ }
}
```

| Question | Answer |
|---|---|
| Where can `@Profile` go? | On a `@Component` or `@Configuration` class, and on a single `@Bean` method. On a configuration class it switches all its `@Bean` methods and `@Import` annotations on or off |
| A bean without `@Profile`? | Always registered, whichever profiles are active |
| `@Profile({"dev", "test"})` | Registered when at least one of them is active |
| `@Profile("!prod")` | Registered when `prod` is not active |
| Profile expressions | `!` (not), `&` (and), `\|` (or), for example `prod & cloud`. Mixing `&` and `\|` needs parentheses |
| How many can be active? | Any number at once |
| The `default` profile | Active only when no other profile is active. Rename it with `spring.profiles.default` |

Ways to activate a profile:

- The `spring.profiles.active` property, with a comma-separated list: as a JVM system property (`-Dspring.profiles.active=dev,cloud`), an environment variable or a servlet context parameter. Spring Boot also reads it from `application.properties` and from the command line.
- In code, before the context is refreshed: `ctx.getEnvironment().setActiveProfiles("dev")`.
- In integration tests: `@ActiveProfiles("dev")`.

Spring Boot adds one convention: for an active profile `dev` it also loads `application-dev.properties`, and its values override those of `application.properties`.

## The Spring Expression Language

SpEL is an expression language that is evaluated at run time. In bean definitions an expression is written as `#{ ... }`.

| Expression in `@Value` | Result |
|---|---|
| `#{systemProperties['user.region']}` | A system property. `systemProperties`, `systemEnvironment` and `environment` are predefined |
| `#{rewardConfig.maxPoints}` | A property of another bean, referenced by its bean name |
| `#{T(java.lang.Math).random() * 100}` | `T(...)` refers to a class, here to call a static method. Types in `java.lang` need no package name |
| `#{systemProperties['pop3.port'] ?: 25}` | Elvis operator: the right side when the left side is `null` |
| `#{order.customer?.name}` | Safe navigation: `null` instead of a `NullPointerException` |
| `#{catalog.items.?[price > 100]}` | Selection: filters a collection |
| `#{catalog.items.![name]}` | Projection: one value per element |

SpEL also has relational operators (`==`, `<`, `>` with the text forms `eq`, `lt`, `gt`), the logical operators `and`, `or` and `not`, and the ternary operator. Outside bean definitions the same language appears in other annotations, for example in `@PreAuthorize` of Spring Security.

## Exam traps

- **"`#{db.url}` reads the property `db.url`."** `#{...}` is SpEL and would look for a bean named `db`. A property needs `${db.url}`.
- **"`getProperty` throws when the key is missing."** It returns `null`. `getRequiredProperty` throws `IllegalStateException`.
- **"`@Profile({"dev", "test"})` needs both profiles."** One of them is enough. "Both" is the expression `dev & test`.
- **"The default profile is always active."** It applies only while no profile is activated.
- **"With an active profile, beans without `@Profile` are left out."** They are always registered.
- **"Environment variables override system properties."** It is the other way around.
- **"`@PropertySource` can load `application.yml`."** It reads `.properties` and XML properties files only.
- **"A missing `@PropertySource` file is skipped."** Only with `ignoreResourceNotFound = true`.
- **"Only one profile can be active."** `spring.profiles.active` takes a list.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "add a properties file to the environment" | `@PropertySource` on a `@Configuration` class |
| "inject a single configuration value" | `@Value("${key}")` |
| "use 8080 when the property is not set" | `${server.port:8080}` |
| "look a property up in code", "returns null" | `Environment.getProperty` |
| "must fail when the property is missing" | `Environment.getRequiredProperty` |
| "different beans in development and in production" | `@Profile` |
| "registered unless the profile is active" | `@Profile("!name")` |
| "no profile has been activated" | The `default` profile |
| "activate at startup without changing code" | `spring.profiles.active` |
| "call a static method", "another bean's property" in `@Value` | SpEL: `#{T(...)...}`, `#{bean.property}` |

## Read more

- [Environment abstraction](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-environment)
- [Bean definition profiles](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-definition-profiles)
- [Using @PropertySource](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-using-propertysource)
- [Using @Value](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#beans-value-annotations)
- [Spring Expression Language (SpEL)](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#expressions)
- [Profiles in Spring Boot](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.profiles)
