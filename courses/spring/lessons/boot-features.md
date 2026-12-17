---
id: boot-features
title: "Spring Boot features: starters, dependency management, the build plugin and packaging"
domain: boot
competency: boot-features
order: 1
minutes: 16
---

## The idea

A plain Spring application gives you three chores before the first line of business code: choose libraries in versions that work together, write the configuration for infrastructure beans (a `DataSource`, a `DispatcherServlet`, a transaction manager), and install a server to deploy to. Spring Boot takes over all three, with defaults that you can replace one at a time.

| Chore | Spring Boot's answer |
|---|---|
| Choosing libraries and versions | Starters and dependency management |
| Configuring infrastructure beans | Auto-configuration (the next lesson) |
| Running the application | An embedded server inside an executable JAR, started from `main()` |

Spring Boot is "opinionated": it picks sensible defaults and gets out of the way when you decide otherwise. Know also what it is not. It generates no code and needs no XML. It is not an application server and not a replacement for the Spring Framework: it is a library on top of it, and everything it sets up is an ordinary bean in an ordinary `ApplicationContext`.

## The main class

```java
@SpringBootApplication
public class ShopApplication {
    public static void main(String[] args) {
        SpringApplication.run(ShopApplication.class, args);
    }
}
```

`@SpringBootApplication` combines three annotations:

| Annotation | What it brings |
|---|---|
| `@SpringBootConfiguration` | Makes the class a `@Configuration` class, so it may declare `@Bean` methods. Spring Boot tests search for it to find the configuration |
| `@EnableAutoConfiguration` | Turns auto-configuration on |
| `@ComponentScan` | Scans the package of the annotated class and its subpackages |

The scan starts at the package of the main class, so that class belongs in a root package above all the others. A component in a sibling package is not found unless you name the package in `scanBasePackages`. The attributes `exclude` and `excludeName` are aliases for those of `@EnableAutoConfiguration`.

`SpringApplication.run(...)` does the work that you would otherwise write yourself:

1. It chooses the type of `ApplicationContext`: a servlet web context when Spring MVC is on the classpath, a reactive web context when only Spring WebFlux is, and a plain non-web context otherwise.
2. It adds the command-line arguments to the `Environment`: `--server.port=9000` becomes the property `server.port`.
3. It loads `application.properties`, refreshes the context (a web context starts the embedded server here) and calls the runners.
4. It registers a shutdown hook, so `@PreDestroy` methods run when the Java virtual machine (JVM) exits, and it returns the `ConfigurableApplicationContext`.

`spring-boot-starter-web` brings an embedded Tomcat, which listens on port 8080 unless `server.port` says otherwise. To use Jetty or Undertow instead, exclude `spring-boot-starter-tomcat` and add `spring-boot-starter-jetty` or `spring-boot-starter-undertow`. No code changes.

## Starters and dependency management

These are two separate mechanisms, and the exam asks which one does what.

A **starter** is a dependency descriptor: a JAR with almost nothing in it, whose POM lists the libraries you need for one kind of work. A starter answers "which libraries". Official starters are named `spring-boot-starter-*`. A third-party starter puts its own name first (`acme-spring-boot-starter`).

| Starter | Brings |
|---|---|
| `spring-boot-starter` | The core starter: auto-configuration support, logging and YAML |
| `spring-boot-starter-web` | Spring MVC with embedded Tomcat |
| `spring-boot-starter-data-jpa` | Spring Data JPA with Hibernate |
| `spring-boot-starter-test` | JUnit Jupiter, Hamcrest and Mockito |
| `spring-boot-starter-actuator` | Monitoring and management endpoints |

**Dependency management** answers "which version". Every Spring Boot release ships a list of dependency versions that were tested together, the bill of materials (BOM) `spring-boot-dependencies`. With it in your build you write a dependency without `<version>`, and an upgrade of Spring Boot upgrades the whole set consistently. Dependency management sets versions only. It adds no dependency to the project: you still declare each starter.

| Build | How the BOM gets in | How to override one version |
|---|---|---|
| Maven, parent `spring-boot-starter-parent` | The parent inherits from `spring-boot-dependencies` | Set the version property in `<properties>` of your POM: `<slf4j.version>1.7.30</slf4j.version>` |
| Maven, your own parent | Import `spring-boot-dependencies` in `<dependencyManagement>` with `<scope>import</scope>` | Add an entry to `<dependencyManagement>` before the import. Properties do not work here |
| Gradle | The Spring Boot plugin imports the BOM when the `io.spring.dependency-management` plugin is applied | `ext['slf4j.version'] = '1.7.20'` |

The parent POM gives more than versions: Java 1.8 as the compiler level, UTF-8 source encoding, resource filtering for `application.properties`, and plugin configuration, including an execution of the `repackage` goal. The import gives the dependency management only.

## The build plugin and the executable JAR

Java cannot load a JAR that is nested inside another JAR. The Spring Boot Maven plugin solves that with its `repackage` goal: it takes the JAR that Maven built in the `package` phase and rewrites it into an executable "fat" JAR. The plain JAR is kept as `*.jar.original`.

| In the repackaged JAR | Content |
|---|---|
| `BOOT-INF/classes` | Your classes and resources |
| `BOOT-INF/lib` | Every dependency, as an intact nested JAR |
| `org/springframework/boot/loader` | Spring Boot's launcher classes |
| `META-INF/MANIFEST.MF` | `Main-Class` is `org.springframework.boot.loader.JarLauncher`, `Start-Class` is your main class |

`java -jar` starts the launcher, which builds a class loader over the nested JARs and then calls your `main()`. This is not a shaded "uber" JAR, where the classes of all libraries are unpacked into one archive.

| Task | Maven | Gradle |
|---|---|---|
| Build the executable archive | `mvn package` (runs `spring-boot:repackage`) | `bootJar` (run by `assemble` and `build`) |
| Run without packaging | `mvn spring-boot:run` | `gradle bootRun` |

With `spring-boot-starter-parent` you only declare the plugin. Without the parent you must add the `repackage` execution yourself. A WAR for an external server stays possible: the Spring MVC lesson covers it.

**Newer versions:** current Spring Boot needs at least Java 17, and the launcher is `org.springframework.boot.loader.launch.JarLauncher`.

## Runners, logging and devtools

A runner is a bean whose `run` method is called once, after the context is refreshed and just before `SpringApplication.run(...)` returns. Order several runners with `@Order` or `Ordered`.

| Interface | `run` receives |
|---|---|
| `CommandLineRunner` | The raw arguments: `String... args` |
| `ApplicationRunner` | `ApplicationArguments`: option arguments (`--name=value`) and non-option arguments, already parsed |

```java
@Bean
CommandLineRunner seed(ProductRepository repository) {
    return args -> repository.save(new Product("demo"));
}
```

Logging needs no setup. The starters bring Logback, messages of level `INFO` and above go to the console, and no log file is written.

```properties
logging.level.com.example.shop=debug
logging.file.name=shop.log
```

`logging.level.<logger>` sets a level, `logging.file.name` or `logging.file.path` adds a file. The flag `--debug` (or `debug=true`) makes a selection of core loggers more talkative and prints the conditions report. It does not set every logger to `DEBUG`.

`spring-boot-devtools` helps during development: it restarts the application when a file on the classpath changes, runs a LiveReload server that refreshes the browser, and switches template caches off. It is disabled automatically in a fully packaged application started with `java -jar`, and the repackaged archive leaves it out by default.

## Exam traps

- **"Spring Boot generates code or XML configuration."** It generates nothing. It adds beans to the context at run time.
- **"`@SpringBootApplication` includes `@EnableWebMvc`"** (or `@ConfigurationPropertiesScan`). It combines exactly three annotations.
- **A component next to the main package is found.** The scan covers the main class's package and its subpackages only.
- **"`spring-boot-starter-parent` adds Spring to the project."** It provides no dependencies, only versions and build defaults.
- **"A starter contains the auto-configuration."** A starter lists dependencies. Auto-configuration reacts to what is on the classpath, however it got there.
- **Overriding a version with a property after importing the BOM.** Properties work with the parent POM (and with the Gradle plugin), not with an import in Maven.
- **"The fat JAR is a shaded JAR."** The dependencies stay intact as nested JARs in `BOOT-INF/lib`.
- **"`--debug` sets the root logger to `DEBUG`."** It affects a selection of core loggers.
- **"A runner executes before the beans are created."** It runs after the context is refreshed.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "equivalent to which three annotations" | `@SpringBootConfiguration`, `@EnableAutoConfiguration`, `@ComponentScan` |
| "omit the version", "tested set of versions" | Dependency management from `spring-boot-dependencies` |
| "cannot use the starter parent", "corporate parent POM" | Import the BOM with scope `import` |
| "a set of dependencies for one kind of application" | A starter |
| "run with `java -jar`", "self-contained" | The `repackage` goal, nested JARs in `BOOT-INF/lib` |
| "execute code once at startup, access to parsed arguments" | `ApplicationRunner` (raw arguments: `CommandLineRunner`) |
| "no logging configuration" | Logback, `INFO`, console only |
| "Jetty instead of Tomcat" | Exclude `spring-boot-starter-tomcat`, add `spring-boot-starter-jetty` |

## Read more

- [Build systems, dependency management and starters](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/using.html#using.build-systems)
- [Using the @SpringBootApplication annotation](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/using.html#using.using-the-springbootapplication-annotation)
- [SpringApplication](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.spring-application)
- [Spring Boot Maven plugin: packaging executable archives](https://docs.spring.io/spring-boot/docs/2.5.x/maven-plugin/reference/htmlsingle/#packaging)
- [The executable jar format](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/executable-jar.html)
- [Logging](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.logging)
