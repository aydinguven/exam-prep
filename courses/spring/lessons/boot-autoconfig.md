---
id: boot-autoconfig
title: "Properties and auto-configuration: loading order, @ConfigurationProperties, conditions and overriding defaults"
domain: boot
competency: boot-autoconfig
order: 2
minutes: 17
---

## The idea

Spring Boot ships a large set of ordinary `@Configuration` classes for the technologies it supports. Each class is guarded by conditions: is this library on the classpath, has the developer not defined this bean already, is this property set? The classes whose conditions pass add their beans. That is auto-configuration.

Three inputs steer it, and each has its own job:

| Input | Decides |
|---|---|
| The classpath (your dependencies) | **What** gets configured |
| Properties | **How** it is configured: a port, a URL, a pool size |
| Your own beans | What is **replaced**: an auto-configured bean backs off when you define one of the same type |

Properties come from many places, so the first thing to learn is which place wins.

## Where properties come from and which one wins

Spring Boot loads `application.properties` and `application.yml` without any `@PropertySource`, and it adds several other sources to the `Environment`. The main ones, from highest to lowest precedence:

| Rank | Source | Example |
|---|---|---|
| 1 | Command-line arguments | `--server.port=9000` |
| 2 | `SPRING_APPLICATION_JSON` | Inline JSON in an environment variable or system property |
| 3 | Java system properties | `-Dserver.port=9000` |
| 4 | Operating system environment variables | `SERVER_PORT=9000` |
| 5 | Config data files | `application.properties`, `application.yml`, profile-specific files |
| 6 | `@PropertySource` on `@Configuration` classes | |
| 7 | Default properties | `SpringApplication.setDefaultProperties` |

In a test, `@TestPropertySource` and the `properties` attribute of `@SpringBootTest` rank above the command line.

Among the config data files, a later row overrides an earlier one:

| Order | File |
|---|---|
| 1 | `application.properties` inside the JAR |
| 2 | `application-{profile}.properties` inside the JAR |
| 3 | `application.properties` outside the JAR |
| 4 | `application-{profile}.properties` outside the JAR |

So a file outside the JAR beats every file inside it, and at the same place the profile-specific file beats the general one. The default locations, again with the later one winning: the classpath root, the classpath `/config` package, the current directory, the `config/` subdirectory of the current directory, and the immediate child directories of `config/`.

| Fact | Detail |
|---|---|
| `.properties` and `.yml` in the same location | `.properties` takes precedence |
| Several active profiles | Last wins: with `prod,live`, `application-live` overrides `application-prod` |
| `spring.config.name` | Another base name than `application` |
| `spring.config.location` | **Replaces** the default locations |
| `spring.config.additional-location` | **Adds** locations, which override the default ones |
| One file, several documents | `---` in YAML, `#---` in properties, with `spring.config.activate.on-profile` |
| YAML and `@PropertySource` | A YAML file cannot be loaded with `@PropertySource` |

## Binding properties to objects

`@Value` injects one property. `@ConfigurationProperties` binds every property under one prefix onto an object, with nested objects, lists and maps.

```java
@ConfigurationProperties(prefix = "shop.mail")
public class MailProperties {
    private String host;
    private int port = 25;
    // getters and setters
}
```

```properties
shop.mail.host=smtp.example.com
shop.mail.port=587
```

The annotation alone does not create a bean. Register the class in one of three ways:

| Way | Where |
|---|---|
| `@EnableConfigurationProperties(MailProperties.class)` | On any `@Configuration` class |
| `@ConfigurationPropertiesScan` | On the main class: scans its package for annotated classes |
| Make it a bean yourself | `@Component` on the class, or `@ConfigurationProperties` on a `@Bean` method (for a third-party class) |

| | `@ConfigurationProperties` | `@Value` |
|---|---|---|
| Binds | A group of properties onto a typed object | One value per annotation |
| Relaxed binding | Yes | Limited |
| SpEL (Spring Expression Language) | No | Yes |
| Metadata for IDE completion | Yes | No |
| Validation | `@Validated` with constraint annotations | None |

**Relaxed binding** means the property name need not match the field name exactly. The field `remoteAddress` under the prefix `shop.mail` binds from `shop.mail.remote-address` (kebab case, recommended in files), `shop.mail.remoteAddress`, `shop.mail.remote_address`, and from the environment variable `SHOP_MAIL_REMOTEADDRESS`. The rule for environment variables: replace dots with underscores, remove dashes, convert to upper case.

## How auto-configuration works

1. `@EnableAutoConfiguration` (part of `@SpringBootApplication`) imports a selector.
2. The selector reads the names of the auto-configuration classes from the `META-INF/spring.factories` file of every JAR on the classpath, under the key `org.springframework.boot.autoconfigure.EnableAutoConfiguration`. Component scanning plays no part in this.
3. Each class is applied only if its conditions match. Auto-configuration is applied after your own bean definitions are registered, so a condition can see your beans.

| Condition | Matches when |
|---|---|
| `@ConditionalOnClass`, `@ConditionalOnMissingClass` | A class is on the classpath, or is not |
| `@ConditionalOnBean`, `@ConditionalOnMissingBean` | A bean of a type or name is already defined, or is not |
| `@ConditionalOnProperty` | A property is present and not `false`. `havingValue` asks for one value, `matchIfMissing = true` also matches an absent property |
| `@ConditionalOnResource` | A resource exists |
| `@ConditionalOnWebApplication`, `@ConditionalOnNotWebApplication` | The application is a web application, or is not |
| `@ConditionalOnExpression` | A SpEL expression is true |

```java
@Configuration
@ConditionalOnClass(JdbcTemplate.class)
public class ReportAutoConfiguration {

    @Bean
    @ConditionalOnMissingBean
    public ReportService reportService(JdbcTemplate jdbc) {
        return new ReportService(jdbc);
    }
}
```

This class does nothing when Spring JDBC is absent, and its `ReportService` bean is skipped when the application declares one. On a `@Bean` method, `@ConditionalOnMissingBean` without attributes checks for the method's return type.

To see what was applied and why, start with `--debug` (or set `debug=true`): Spring Boot logs the conditions report, with the matches and the non-matches. Actuator's `conditions` endpoint shows the same.

**Newer versions:** current Spring Boot lists auto-configuration classes, one per line, in `META-INF/spring/org.springframework.boot.autoconfigure.AutoConfiguration.imports` instead of `spring.factories`, and the classes carry `@AutoConfiguration`.

## Overriding the defaults

Use the smallest tool that does the job.

| You want to | Do this |
|---|---|
| Change a setting of an auto-configured bean | Set a property: `server.port=8081`, `spring.datasource.url=...` |
| Replace an auto-configured bean | Define your own bean of that type. The auto-configured one backs off |
| Remove an auto-configuration completely | Exclude its class |
| Use another version of a library | Override the version property (previous lesson) |
| Use another library, such as Jetty for Tomcat | Change the dependencies. The conditions do the rest |

```java
@SpringBootApplication(exclude = DataSourceAutoConfiguration.class)
public class ShopApplication { }
```

```properties
spring.autoconfigure.exclude=org.springframework.boot.autoconfigure.jdbc.DataSourceAutoConfiguration
```

`excludeName` takes the class name as a string, for a class that is not on the compile classpath. The annotation attribute and the property can be combined.

## Exam traps

- **"An environment variable overrides a command-line argument."** The command line ranks higher. Both rank above every `application.properties`.
- **"`application.yml` wins over `application.properties` in the same folder."** The `.properties` file takes precedence.
- **"The profile-specific file inside the JAR beats a general file outside it."** Files outside the JAR override files inside it, profile-specific or not.
- **"`spring.config.location` adds a location."** It replaces the defaults. `spring.config.additional-location` adds.
- **"`@ConfigurationProperties` on a class is enough."** The class must also be registered, or no bean exists.
- **"`@ConfigurationProperties` evaluates SpEL."** Only `@Value` does.
- **"Auto-configuration classes are found by component scanning."** They are listed in `META-INF/spring.factories`.
- **"The auto-configured bean replaces mine."** The opposite: auto-configuration runs after your configuration and backs off.
- **"`@ConditionalOnProperty` matches when the property is absent."** Only with `matchIfMissing = true`.
- **"`@ConditionalOnClass` checks for a bean."** It checks the classpath. `@ConditionalOnBean` checks for a bean.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "same key in several places, which value" | Command line, then system properties, then environment variables, then files |
| "outside the packaged JAR", "`config` subdirectory" | External files override packaged ones |
| "type-safe", "group of related properties", "validate at startup" | `@ConfigurationProperties` |
| "`SHOP_MAIL_HOST` sets `shop.mail.host`" | Relaxed binding |
| "how does Spring Boot find the auto-configuration classes" | `META-INF/spring.factories`, key `EnableAutoConfiguration` |
| "only if the library is present" | `@ConditionalOnClass` |
| "unless the application defines its own" | `@ConditionalOnMissingBean` |
| "why was this not configured" | `--debug`, the conditions report |
| "never apply this auto-configuration" | `exclude`, `excludeName`, `spring.autoconfigure.exclude` |

## Read more

- [Externalized configuration](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.external-config)
- [External application properties: locations and profile-specific files](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.external-config.files)
- [Type-safe configuration properties](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.external-config.typesafe-configuration-properties)
- [Auto-configuration: replacing and disabling it](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/using.html#using.auto-configuration)
- [Condition annotations](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.developing-auto-configuration.condition-annotations)
- [Locating auto-configuration candidates](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.developing-auto-configuration.locating-auto-configuration-candidates)
