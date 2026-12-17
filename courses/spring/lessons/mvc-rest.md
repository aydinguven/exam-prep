---
id: mvc-rest
title: "REST applications: controllers for every verb, status codes and RestTemplate"
domain: mvc
competency: mvc-rest
order: 2
minutes: 17
---

## The idea

REST uses HTTP as it was designed. The URL names a resource, the verb says what to do with it, the status code reports the outcome, and headers carry the rest (`Location`, `Content-Type`, `Accept`). A REST controller therefore has more to decide than a return value: which verb it answers, which status it sends and which headers go with it.

Spring MVC gives one mapping annotation per verb, converts bodies in both directions with `HttpMessageConverter` beans, and offers three places to set the status: an annotation, the return value, or an exception. `RestTemplate` is the same idea seen from the client: one method per verb, and the same converters.

## One handler per verb

| Verb | Annotation | Usual success status | Notes |
|---|---|---|---|
| GET | `@GetMapping` | 200 OK | The body holds the resource |
| POST | `@PostMapping` | 201 Created | A `Location` header holds the URI of the new resource |
| PUT | `@PutMapping` | 204 No Content, or 200 | Replaces the resource at a known URI |
| PATCH | `@PatchMapping` | 204 No Content, or 200 | Changes part of the resource |
| DELETE | `@DeleteMapping` | 204 No Content | No body |

Spring MVC does not choose these codes for you. A handler method that returns normally sends **200**, also when it returns `void` (a `void` method of a REST controller means "no response body"). Everything else you state yourself.

```java
@PostMapping("/accounts")
public ResponseEntity<Void> create(@RequestBody Account account) {
    Account saved = service.save(account);
    URI location = ServletUriComponentsBuilder.fromCurrentRequest()
            .path("/{id}").buildAndExpand(saved.getId()).toUri();
    return ResponseEntity.created(location).build();
}

@DeleteMapping("/accounts/{id}")
@ResponseStatus(HttpStatus.NO_CONTENT)
public void delete(@PathVariable long id) { service.delete(id); }
```

| Tool | Use it when |
|---|---|
| `@ResponseStatus` on the method | The success status is always the same |
| `ResponseEntity<T>` as return type | Status, headers or body are decided at run time. It needs no `@ResponseBody` |
| `@RequestBody` on an argument | The request body must become an object. The converter is chosen from the `Content-Type` of the request. A body is required by default |
| `ServletUriComponentsBuilder` | You build a URI from the current request: `fromCurrentRequest()` copies scheme, host, port, path and query string |
| `UriComponentsBuilder` as a method argument | The same without a static call: Spring passes a builder that points at the application's base URL |

`ResponseEntity` has a factory method for the common cases: `ok(body)`, `created(location)`, `noContent()`, `notFound()`, `badRequest()` and `status(HttpStatus)`.

## Content negotiation

`consumes` and `produces` narrow a mapping by media type. They look at different headers and fail with different codes.

| Attribute | Compared with | No match gives |
|---|---|---|
| `consumes = "application/json"` | The `Content-Type` header of the request | 415 Unsupported Media Type |
| `produces = "application/json"` | The `Accept` header of the request | 406 Not Acceptable |

Declared on the class and on a method, the method-level value overrides the class-level one. Most other mapping attributes are combined instead.

Spring MVC maps its own exceptions to these statuses:

| Situation | Status |
|---|---|
| The URL matches, the HTTP method does not | 405 Method Not Allowed |
| A required request parameter is missing, or a value has the wrong type | 400 Bad Request |
| The body cannot be read (malformed JSON) | 400 Bad Request |
| A `@Valid @RequestBody` argument fails validation | 400 Bad Request |
| No handler for the URL | 404 Not Found |

## Reporting errors

| Mechanism | Scope | What happens |
|---|---|---|
| `@ResponseStatus` on an exception class | Wherever that exception is thrown | The status of the annotation is sent with `sendError`, so you cannot add a body of your own |
| Throwing `ResponseStatusException` | The place where it is thrown | The same, without writing an exception class |
| `@ExceptionHandler` method in a controller | That controller only | The method builds the response and can return a body or a `ResponseEntity` |
| `@ExceptionHandler` method in a `@ControllerAdvice` class | All controllers | The same, in one place. Handlers in the controller itself are tried first |
| None of these | | The exception reaches the servlet container: 500 |

```java
@RestControllerAdvice
public class ApiErrors {

    @ExceptionHandler(AccountNotFoundException.class)
    @ResponseStatus(HttpStatus.NOT_FOUND)
    public ErrorInfo notFound(AccountNotFoundException ex) {
        return new ErrorInfo(ex.getMessage());
    }
}
```

`@RestControllerAdvice` is `@ControllerAdvice` plus `@ResponseBody`, in the way `@RestController` is `@Controller` plus `@ResponseBody`.

## Calling REST services with RestTemplate

`RestTemplate` is a synchronous client. Its method names say the verb and what comes back.

| Method | Verb | Returns |
|---|---|---|
| `getForObject` | GET | The body, converted to the given type |
| `getForEntity` | GET | A `ResponseEntity`: status, headers and body |
| `postForLocation` | POST | The `URI` from the `Location` header |
| `postForObject` | POST | The body of the response |
| `postForEntity` | POST | A `ResponseEntity` |
| `put` | PUT | Nothing (`void`) |
| `delete` | DELETE | Nothing (`void`) |
| `exchange` | Any | A `ResponseEntity`. It takes an `HttpEntity` with request headers and body, and a `ParameterizedTypeReference` for a type such as `List<Account>` |
| `execute` | Any | Whatever your callbacks extract: the most general form |

```java
String accounts = bankUrl + "/accounts";

Account account = restTemplate.getForObject(accounts + "/{id}", Account.class, 42);

URI location = restTemplate.postForLocation(accounts, newAccount);

restTemplate.delete(location);
```

- **URI templates.** Variables are filled from a varargs list, in order, or from a `Map`, by name. The expanded template is encoded for you.
- **Conversion.** Request and response bodies pass through `HttpMessageConverter` instances, the same types the server side uses. You do not need to set `Content-Type` or `Accept` yourself. To send your own headers, use `exchange`.
- **Errors.** The default `DefaultResponseErrorHandler` treats every 4xx and 5xx response as an error. A 4xx throws `HttpClientErrorException`, a 5xx throws `HttpServerErrorException`. Both are unchecked: they extend `RestClientException`. An I/O failure, such as a refused connection, throws `ResourceAccessException`. Set another `ResponseErrorHandler` to change this.
- **Spring Boot.** There is no auto-configured `RestTemplate` bean. Spring Boot auto-configures a `RestTemplateBuilder`: inject it and call `build()`. Its methods (`rootUri`, `basicAuthentication`, `setConnectTimeout`) each return a new builder, so one client's settings do not leak into another.

**Newer versions:** `RestClient`, a synchronous client with a fluent API, replaces `RestTemplate`, which is deprecated as of Spring Framework 7.0.

## Exam traps

- **"A `void` handler method answers 204 No Content."** It answers 200 with an empty body. 204 needs `@ResponseStatus` or `ResponseEntity.noContent()`.
- **"`@PostMapping` sends 201 by itself."** No mapping annotation sets a status.
- **"A wrong `Content-Type` gives 406."** `Content-Type` belongs to `consumes` and 415. `Accept` belongs to `produces` and 406.
- **"An `@ExceptionHandler` method in one controller covers all controllers."** It covers its own class. A global handler lives in a `@ControllerAdvice` class.
- **"`getForObject` returns `null` on a 404."** It throws `HttpClientErrorException`.
- **"`RestTemplate` exceptions are checked."** They are all runtime exceptions.
- **"Spring Boot gives you a `RestTemplate` bean."** It gives you a `RestTemplateBuilder`.
- **"`put` and `delete` return the response."** Both return `void`. Use `exchange` to see the status.
- **"`postForLocation` returns the created object."** It returns the `Location` URI. `postForObject` returns the body.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "a new resource was created" | 201 Created with a `Location` header |
| "set headers and status in the method" | `ResponseEntity` |
| "always the same success status" | `@ResponseStatus` on the handler method |
| "the client sent XML, the endpoint takes JSON" | `consumes`, 415 |
| "the client accepts only XML, the endpoint writes JSON" | `produces`, 406 |
| "handle the exception for all controllers" | `@ControllerAdvice` with `@ExceptionHandler` |
| "status and headers of the response, on the client" | `getForEntity` or `exchange` |
| "send a request header", "a generic response type" | `exchange` |
| "the server answered 404 or 500, on the client" | `HttpClientErrorException`, `HttpServerErrorException` |

## Read more

- [Consumable and producible media types](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/web.html#mvc-ann-requestmapping-consumes)
- [ResponseEntity](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/web.html#mvc-ann-responseentity)
- [Exceptions and @ExceptionHandler methods](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/web.html#mvc-ann-exceptionhandler)
- [URI links and ServletUriComponentsBuilder](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/web.html#mvc-uri-building)
- [RestTemplate](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/integration.html#rest-resttemplate)
- [Calling REST services with RestTemplate in Spring Boot](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.resttemplate)
