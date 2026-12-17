---
id: test-boot
title: "Testing with Spring Boot: @SpringBootTest, MockMvc and slice tests"
domain: test
competency: test-boot
order: 2
minutes: 17
---

## The idea

The TestContext framework loads the configuration you name. A Spring Boot application is more than that: `SpringApplication` reads `application.properties`, applies auto-configuration and may start an embedded server. Spring Boot's test support brings this into tests and adds three choices. How much of the application do you load: all of it with `@SpringBootTest`, or one layer with a slice annotation such as `@WebMvcTest`? How real is the web layer: a mock environment or a running server? And which beans do you replace with mocks?

The mental model: `@SpringBootTest` is the application as it starts in production, with the web part mocked unless you ask for a server. A slice is the same application with everything outside one layer left out.

## Enabling Spring Boot testing

The starter `spring-boot-starter-test` (in test scope) brings JUnit 5, Spring Test and Spring Boot Test, AssertJ, Hamcrest, Mockito, JSONassert and JsonPath.

`@SpringBootTest` creates the `ApplicationContext` through `SpringApplication`, so external properties, logging and auto-configuration work as in the real application. It is already annotated with `@ExtendWith(SpringExtension.class)`, as are the slice annotations, so you do not add that yourself.

You normally name no configuration. `@SpringBootTest` finds it in this order:

| Step | What is used |
|---|---|
| 1 | The `classes` attribute (or `@ContextConfiguration`), when given |
| 2 | `static` nested `@Configuration` classes of the test class |
| 3 | A search from the package of the test class upwards for a class annotated with `@SpringBootApplication` or `@SpringBootConfiguration` |

A nested `@Configuration` class is therefore used **instead of** the application's configuration. To add or override a few beans, use `@TestConfiguration`: a nested one is used **in addition to** the primary configuration. A top-level `@TestConfiguration` class is not picked up by component scanning; a test that wants it declares `@Import`.

## The web environment and a running server

| `webEnvironment` | What you get | Server |
|---|---|---|
| `MOCK` (default) | A web application context with a mock web environment; a plain context when no web classes are on the classpath | Not started |
| `RANDOM_PORT` | A real web environment | Started on a random free port |
| `DEFINED_PORT` | A real web environment | Started on `server.port`, or 8080 |
| `NONE` | A context without any web environment | Not started |

```java
@SpringBootTest(webEnvironment = WebEnvironment.RANDOM_PORT)
class AccountApiTests {

    @Autowired TestRestTemplate rest;
    @LocalServerPort int port;

    @Test
    void unknownAccount() {
        ResponseEntity<String> response = rest.getForEntity("/accounts/99", String.class);
        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.NOT_FOUND);
    }
}
```

With a running server, a `TestRestTemplate` bean is available. Relative URLs go to the embedded server. Unlike `RestTemplate`, it does not throw an exception on a 4xx or 5xx response: you check the status of the `ResponseEntity`. It does not extend `RestTemplate`. `@LocalServerPort` injects the port that was chosen; it is short for `@Value("${local.server.port}")`.

One consequence of a real server: the test and the server run in different threads. `@Transactional` on such a test rolls back only what the test thread did. What the server wrote while it handled the request is committed.

## Mocking beans

| Annotation | Effect on the context | Calls that are not stubbed |
|---|---|---|
| `@MockBean` | Replaces the existing bean of that type with a Mockito mock, or adds the mock when there is no such bean | Return Mockito's defaults (`null`, 0, empty) |
| `@SpyBean` | Wraps the existing bean in a Mockito spy | Run the real method |

On a field, the mock is also injected into that field. Mocks are reset after each test method. Both annotations change the cache key of the context, so tests with different mocks do not share a context.

**Newer versions:** Spring Boot 3.4 deprecates `@MockBean` and `@SpyBean` in favor of `@MockitoBean` and `@MockitoSpyBean` from Spring Framework 6.2.

## MockMvc

MockMvc tests Spring MVC without a server. The request goes through the `DispatcherServlet` and the full Spring MVC handling (mappings, data binding, message conversion, validation, exception handlers), but with mock request and response objects. No port is opened and nothing travels over the network.

```java
@SpringBootTest
@AutoConfigureMockMvc
class AccountMvcTests {

    @Autowired MockMvc mockMvc;

    @Test
    void returnsAccount() throws Exception {
        mockMvc.perform(get("/accounts/{id}", 1).accept(MediaType.APPLICATION_JSON))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.owner").value("Ann"));
    }
}
```

| Part | Where it comes from | Examples |
|---|---|---|
| The request | `MockMvcRequestBuilders` | `get`, `post`, `put`, `patch`, `delete`, then `.param(...)`, `.content(...)`, `.contentType(...)`, `.accept(...)`, `.header(...)` |
| The expectations | `MockMvcResultMatchers`, passed to `andExpect` | `status()`, `content()`, `jsonPath(...)`, `header()`, `model()`, `view()`, `redirectedUrl(...)` |
| Other actions | `MockMvcResultHandlers`, passed to `andDo` | `print()` writes the request and response to the console |
| The raw result | `andReturn()` | An `MvcResult` for checks of your own |

`perform` returns a `ResultActions` object; expectations are chained on it, and the first one that fails ends the test. There are two ways to get a `MockMvc` bean. `@AutoConfigureMockMvc` on a `@SpringBootTest` gives MockMvc on top of the full application. `@WebMvcTest` gives MockMvc on top of the web layer only.

Because there is no servlet container, things the container does are missing: there is no real error page handling and a JavaServer Pages (JSP) view is not rendered. You can assert the forwarded URL, not the HTML.

## Slice tests

| Annotation | Loads | Leaves out |
|---|---|---|
| `@WebMvcTest` | `@Controller`, `@ControllerAdvice`, `@JsonComponent`, `Converter`, `Filter`, `HandlerInterceptor` and `WebMvcConfigurer` beans, the Spring MVC infrastructure and `MockMvc` | `@Service`, `@Repository` and other `@Component` beans; no server |
| `@DataJpaTest` | `@Entity` classes, Spring Data JPA repositories, a `TestEntityManager`, an embedded database | Other `@Component` beans, the web layer |
| `@JdbcTest` | A `DataSource` (embedded database) and a `JdbcTemplate` | JPA, repositories, other `@Component` beans |
| `@JsonTest` | The JSON mapper (Jackson `ObjectMapper`, `@JsonComponent` beans) and testers such as `JacksonTester` | Everything else |

```java
@WebMvcTest(AccountController.class)
class AccountControllerTests {
    @Autowired MockMvc mockMvc;
    @MockBean AccountService accountService;   // not loaded by the slice, so mocked
}
```

`@WebMvcTest(AccountController.class)` limits the test to one controller; without a value, all controllers are loaded. A slice finds the `@SpringBootApplication` class in the same way as `@SpringBootTest`, then disables full auto-configuration and applies only what its layer needs.

`@DataJpaTest` and `@JdbcTest` are transactional, so each test is rolled back at the end. Both replace the application's `DataSource` with an embedded in-memory database. `@AutoConfigureTestDatabase(replace = Replace.NONE)` keeps the configured one. You cannot put two slice annotations on one test: choose one and add the `@AutoConfigure...` annotations of the other, or use `@SpringBootTest`.

## Exam traps

- **"`@SpringBootTest` starts the embedded server."** The default is `MOCK`: no server. Only `RANDOM_PORT` and `DEFINED_PORT` start one.
- **"MockMvc sends HTTP requests to the server."** It calls the `DispatcherServlet` directly with mock objects. It needs no server and no port.
- **"`@WebMvcTest` loads the services the controller uses."** It does not load `@Service` or `@Repository` beans. Without `@MockBean` the context fails on the missing dependency.
- **A nested `@Configuration` to add one test bean.** It replaces the primary configuration. `@TestConfiguration` adds to it.
- **"`@DataJpaTest` uses the database from `application.properties`."** By default it replaces the `DataSource` with an embedded database.
- **`@MockBean` and `@SpyBean` as the same thing.** A mock has no real behaviour. A spy keeps the real bean and lets you stub or verify single calls.
- **"`@Transactional` rolls back everything in a `RANDOM_PORT` test."** The server's work runs in another thread and transaction, and it is committed.
- **`@Value("${server.port}")` to find the random port.** With `RANDOM_PORT` that property is 0. Use `@LocalServerPort`.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "full application context", "end to end" | `@SpringBootTest` |
| "without starting a server", "mock servlet environment" | `MOCK` (the default), MockMvc |
| "real HTTP requests", "embedded server", "free port" | `RANDOM_PORT`, `TestRestTemplate`, `@LocalServerPort` |
| "MockMvc with the whole application" | `@SpringBootTest` and `@AutoConfigureMockMvc` |
| "only the web layer", "one controller" | `@WebMvcTest` and `@MockBean` |
| "repositories and entities only", "rolled back after each test" | `@DataJpaTest` |
| "only a `JdbcTemplate` and a `DataSource`" | `@JdbcTest` |
| "serialization of an object to JSON" | `@JsonTest`, `JacksonTester` |
| "replace a bean with a mock" | `@MockBean` |
| "keep the real behaviour, verify the call" | `@SpyBean` |
| "add a bean for tests without replacing the configuration" | `@TestConfiguration` |

## Read more

- [Testing Spring Boot applications](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.testing.spring-boot-applications)
- [Detecting test configuration](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.testing.spring-boot-applications.detecting-configuration)
- [Mocking and spying beans](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.testing.spring-boot-applications.mocking-beans)
- [Auto-configured Spring MVC tests](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.testing.spring-boot-applications.spring-mvc-tests)
- [Auto-configured Data JPA tests](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.testing.spring-boot-applications.autoconfigured-spring-data-jpa)
- [MockMvc in the Spring Framework reference](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/testing.html#spring-mvc-test-framework)
