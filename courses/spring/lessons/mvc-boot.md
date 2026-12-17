---
id: mvc-boot
title: "Web applications with Spring Boot: request processing, a GET controller and deployment"
domain: mvc
competency: mvc-boot
order: 1
minutes: 17
---

## The idea

A web application needs three things besides your code: a server that listens on a port, one servlet that receives every request, and machinery that gets from a URL to a Java method and from the method's return value to bytes on the wire. Spring MVC supplies the servlet, the `DispatcherServlet`, and the machinery. Spring Boot supplies the server and wires everything together. You write the controller.

The mental model for the exam: the `DispatcherServlet` is a front controller that does none of the work itself. It asks one helper for each step. Most questions name a step and ask which helper does it.

## What the web starter sets up

`spring-boot-starter-web` brings Spring MVC, Jackson (through `spring-boot-starter-json`) and an embedded Tomcat (through `spring-boot-starter-tomcat`). Auto-configuration does the rest.

| What you get | Detail |
|---|---|
| Application context | Spring MVC on the classpath makes `SpringApplication` create an `AnnotationConfigServletWebServerApplicationContext`, which starts the server |
| Embedded server | Tomcat, listening on port 8080 |
| `DispatcherServlet` | Registered and mapped to `/` (`spring.mvc.servlet.path` changes that) |
| `HttpMessageConverter` instances | Objects become JSON with Jackson; strings are encoded in UTF-8 |
| Error handling | An `/error` mapping that answers machine clients with JSON |

To add interceptors or formatters and keep all of this, declare a `@Configuration` class that implements `WebMvcConfigurer`, without `@EnableWebMvc`. Adding `@EnableWebMvc` means you take complete control: Spring Boot's MVC auto-configuration backs off.

## How a REST request is processed

For `GET /accounts/42` with the header `Accept: application/json`:

1. The embedded server receives the request. Servlet filters run first (Spring Security is a filter), then the `DispatcherServlet`.
2. The `DispatcherServlet` asks its `HandlerMapping` beans for a handler. `RequestMappingHandlerMapping` knows every `@RequestMapping` method and returns the matching one, together with its interceptors.
3. A `HandlerAdapter` invokes the handler. `RequestMappingHandlerAdapter` resolves each method argument (a path variable, a request parameter, a request body) and converts it to the declared type.
4. Your controller method runs and returns an object.
5. Because of `@ResponseBody`, an `HttpMessageConverter` writes that object to the response. It is chosen from the return type and the media types the client accepts. This happens inside the `HandlerAdapter`. No view is resolved.
6. If an exception was thrown, the chain of `HandlerExceptionResolver` beans turns it into an error response.

If no handler matches, the `DispatcherServlet` sets status 404.

| Component | Its one job |
|---|---|
| `HandlerMapping` | Find the handler for the request |
| `HandlerAdapter` | Invoke the handler: resolve arguments, handle the return value |
| `HttpMessageConverter` | Read a request body into an object, write an object as a response body |
| `ViewResolver` | Turn a view name into a view. Used only when a handler returns a view name, so not for REST |
| `HandlerExceptionResolver` | Turn an exception into a response |

## A controller for GET requests

```java
@RestController
@RequestMapping("/accounts")
public class AccountController {

    @GetMapping("/{id}")
    public Account one(@PathVariable long id) { ... }

    @GetMapping
    public List<Account> find(@RequestParam(required = false) String owner,
                              @RequestParam(defaultValue = "20") int size) { ... }
}
```

| Annotation | What it does | The fact the exam picks |
|---|---|---|
| `@Controller` | Stereotype: the class is found by component scanning and may hold handler methods | A returned `String` is a view name |
| `@ResponseBody` | The return value is written to the response body by an `HttpMessageConverter` | Without it a returned `Account` is not written to the body |
| `@RestController` | `@Controller` plus `@ResponseBody` | Every method of the class writes to the body |
| `@RequestMapping` | Maps requests by path, HTTP method, parameters, headers and media types. On the class it gives a shared prefix | Without `method` it matches all HTTP methods |
| `@GetMapping` | Shortcut for `@RequestMapping(method = RequestMethod.GET)`, on methods only | Also answers HTTP HEAD |
| `@PathVariable` | Binds a URI template variable such as `{id}` | Required by default. `@PathVariable("id")` names the variable when the parameter has another name |
| `@RequestParam` | Binds a query parameter or form field | Required by default: a missing one gives 400 |

Three ways make a `@RequestParam` optional: `required = false` (the argument is `null`), a `defaultValue` (which implies `required = false`), or the type `Optional<String>`. Values are converted to the declared type, and a value that cannot be converted (`/accounts/abc` for a `long`) gives 400.

A handler method can declare more arguments, in any order:

| Argument | Gives access to |
|---|---|
| `HttpServletRequest`, `HttpServletResponse`, `HttpSession` | The Servlet API objects |
| `Principal`, `Locale` | The authenticated user, the locale of the request |
| `@RequestHeader`, `@CookieValue` | One header, one cookie |
| `@RequestBody`, `HttpEntity<T>` | The body, converted by an `HttpMessageConverter` (with `HttpEntity` also the headers) |
| `UriComponentsBuilder` | A builder for URLs relative to the current request |
| Any other simple type (`int`, `String`) | Treated as if it had `@RequestParam` |

## Configuring for deployment

| | Executable JAR | WAR in an external container |
|---|---|---|
| Server | Embedded, inside the archive | The servlet container you deploy to |
| Start | `java -jar app.jar`, which runs `main` | The container starts the application through `SpringBootServletInitializer` |
| What you change | Nothing: this is the default | Three things, listed below |

For a deployable WAR: make the main class extend `SpringBootServletInitializer` and override `configure`, set the packaging to `war`, and mark the embedded container dependency (`spring-boot-starter-tomcat`) as `provided`. A WAR built this way with the Spring Boot build plugin still starts with `java -jar` too.

```java
@SpringBootApplication
public class BankApplication extends SpringBootServletInitializer {

    @Override
    protected SpringApplicationBuilder configure(SpringApplicationBuilder builder) {
        return builder.sources(BankApplication.class);
    }
}
```

The embedded server is configured with properties:

```properties
server.port=9000
server.servlet.context-path=/bank
spring.mvc.servlet.path=/api
```

With these lines, `@GetMapping("/accounts")` answers on port 9000 at `/bank/api/accounts`: context path first, then the path of the `DispatcherServlet`, then the mapping.

| Setting | Effect |
|---|---|
| `server.port` not set | 8080 |
| `server.port=0` | A random free port |
| `server.port=-1` | No HTTP port, but still a web application context |
| `spring.main.web-application-type=none` | No web server at all |

To use another embedded server, change dependencies, not properties: exclude `spring-boot-starter-tomcat` from `spring-boot-starter-web` and add `spring-boot-starter-jetty` or `spring-boot-starter-undertow`. No code changes.

**Newer versions:** Spring Framework 6 and Spring Boot 3 use the `jakarta.servlet` packages in place of `javax.servlet`.

## Exam traps

- **"A `@Controller` method that returns an `Account` produces JSON."** Only with `@ResponseBody` or `@RestController`. Otherwise Spring MVC looks for a view.
- **"`@RequestMapping` maps GET by default."** It maps every HTTP method until `method` narrows it.
- **"A missing `@RequestParam` arrives as `null`."** It is required by default, and the client gets 400.
- **"The `ViewResolver` renders the JSON."** An `HttpMessageConverter` writes the body. No view takes part in a `@ResponseBody` response.
- **"The `HandlerMapping` calls the controller."** It only finds the handler. The `HandlerAdapter` invokes it.
- **"Set a property to switch to Jetty."** The server is chosen by the starter on the classpath.
- **"Every Spring Boot web application needs `SpringBootServletInitializer`."** Only a WAR deployed to an external container does.
- **"`server.port=0` turns the server off."** It picks a random port. `-1` switches the HTTP port off.
- **"`@EnableWebMvc` is needed to enable Spring MVC in Spring Boot."** It switches Spring Boot's MVC auto-configuration off.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "finds the controller method for the URL" | `HandlerMapping` (`RequestMappingHandlerMapping`) |
| "invokes the handler", "resolves the method arguments" | `HandlerAdapter` |
| "converts the returned object to JSON" | `HttpMessageConverter`, Jackson |
| "every method writes to the response body" | `@RestController` |
| "part of the URL path", "`/accounts/{id}`" | `@PathVariable` |
| "query string", "`?page=2`" | `@RequestParam` |
| "deploy to an existing Tomcat", "traditional deployment" | WAR, `SpringBootServletInitializer`, `provided` |
| "random free port" | `server.port=0` |
| "use Undertow or Jetty" | Exclude `spring-boot-starter-tomcat`, add the other starter |

## Read more

- [The Spring Web MVC framework in Spring Boot](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.developing-web-applications.spring-mvc)
- [DispatcherServlet: processing](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/web.html#mvc-servlet-sequence)
- [Request mapping](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/web.html#mvc-ann-requestmapping)
- [Handler method arguments](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/web.html#mvc-ann-arguments)
- [Embedded servlet container support](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.developing-web-applications.embedded-container)
- [Create a deployable WAR file](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/howto.html#howto.traditional-deployment.war)
