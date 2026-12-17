---
id: sec-method
title: "Method-level security: @PreAuthorize, @Secured and the others"
domain: sec
competency: sec-method
order: 2
minutes: 16
---

## The idea

URL rules protect paths. But the same service method can be reached through several controllers, and a rule such as "only the owner may read this document" depends on an argument or on the returned object, which no URL pattern can see. Method security puts the rule on the method itself, as an annotation.

It works like `@Transactional`: Spring wraps the bean in a proxy. On each call that passes the proxy, a security interceptor reads the current `Authentication` from the `SecurityContext`, evaluates the rule and either lets the call through or throws an `AccessDeniedException`. Everything the exam asks follows from three facts: nothing is checked until you switch it on, each annotation family has its own switch, and the check lives in a proxy.

## Switching it on

Put `@EnableGlobalMethodSecurity` on a `@Configuration` class. Spring Boot does not do this for you: the security starter secures web requests, not methods.

```java
@Configuration
@EnableGlobalMethodSecurity(prePostEnabled = true, securedEnabled = true)
public class MethodSecurityConfig {
}
```

| Attribute | Default | Enables | Annotations come from |
|---|---|---|---|
| `prePostEnabled` | `false` | `@PreAuthorize`, `@PostAuthorize`, `@PreFilter`, `@PostFilter` | Spring Security, with a Spring Expression Language (SpEL) expression |
| `securedEnabled` | `false` | `@Secured` | Spring Security, with a list of authority names |
| `jsr250Enabled` | `false` | `@RolesAllowed` (also `@PermitAll` and `@DenyAll`) | The JSR-250 standard, package `javax.annotation.security` |

All three are off by default, and each switch enables only its own annotations. With `@EnableGlobalMethodSecurity(securedEnabled = true)`, a `@PreAuthorize` on a method is simply not read: the method runs for every caller. The annotation also has `mode` (default `AdviceMode.PROXY`), `proxyTargetClass` (default `false`) and `order`.

**Newer versions:** Current Spring Security uses `@EnableMethodSecurity`, which enables the four pre and post annotations by default, and deprecates `@EnableGlobalMethodSecurity`.

## The four expression annotations

| Annotation | Evaluated | Effect when the expression is false |
|---|---|---|
| `@PreAuthorize` | Before the method | The method is not called. `AccessDeniedException`. |
| `@PostAuthorize` | After the method has returned | `AccessDeniedException` instead of the return value. The method has already run. |
| `@PreFilter` | Before the method, once per element of a collection argument | The element is removed from the collection. No exception. |
| `@PostFilter` | After the method, once per element of the returned collection | The element is removed from the result. No exception. |

```java
@PreAuthorize("hasRole('ADMIN') or #username == authentication.name")
public Account findAccount(String username) { ... }

@PostAuthorize("returnObject.owner == authentication.name")
public Document load(long id) { ... }

@PostFilter("filterObject.owner == principal.username")
public List<Document> findAll() { ... }
```

| In the expression | Meaning |
|---|---|
| `hasRole('ADMIN')`, `hasAnyRole(...)` | The user has the authority `ROLE_ADMIN`. The prefix `ROLE_` is added when it is missing. |
| `hasAuthority('doc:read')`, `hasAnyAuthority(...)` | The user has exactly this authority. Nothing is added. |
| `isAuthenticated()`, `isAnonymous()`, `permitAll`, `denyAll` | State of the caller, always true, always false |
| `authentication` | The current `Authentication` from the `SecurityContext` |
| `principal` | Its principal, often a `UserDetails`, so `principal.username` works |
| `#username` | The method argument with that name |
| `returnObject` | The value the method returned (`@PostAuthorize`) |
| `filterObject` | The current element (`@PreFilter`, `@PostFilter`) |

Expressions combine with `and`, `or` and `!`. `@PostAuthorize` suits rules that need the loaded object. Because the method has already run, do not rely on it to stop a method that changes data.

`@PreFilter` needs a collection argument. When the method has more than one, name the one to filter with `filterTarget`:

```java
@PreFilter(value = "filterObject.owner == authentication.name", filterTarget = "docs")
public void archive(List<Document> docs, List<String> labels) { ... }
```

Filtering loads everything and then throws elements away. It does not replace a query that selects only the right rows.

## @Secured and @RolesAllowed

```java
@Secured("ROLE_ADMIN")
public void deleteAccount(long id) { ... }

@RolesAllowed("ADMIN")
public void closeAccount(long id) { ... }
```

| | `@PreAuthorize` | `@Secured` | `@RolesAllowed` |
|---|---|---|---|
| Switch | `prePostEnabled` | `securedEnabled` | `jsr250Enabled` |
| Value | One SpEL expression | Authority names | Role names |
| Several values | `and`, `or` as you write them | Any one is enough | Any one is enough |
| `ROLE_` prefix | `hasRole` adds it, `hasAuthority` does not | Not added: write `ROLE_ADMIN` | Added by default when missing |
| Arguments, return value | Yes | No | No |
| Origin | Spring Security | Spring Security | JSR-250 |

`@Secured({"ROLE_A", "ROLE_B"})` and `@RolesAllowed({"A", "B"})` mean one or the other. "Both roles" needs `@PreAuthorize("hasRole('A') and hasRole('B')")`. All of these annotations can sit on a method or on a type. You may enable more than one family in an application, but use only one family on a given class or interface: the reference documentation calls the behaviour not well defined otherwise.

## Proxies and denied access

| Consequence of the proxy | What it means |
|---|---|
| Only Spring beans are secured | An object you create with `new` has no proxy. Its annotations do nothing. |
| Self-invocation is not secured | A call through `this` to another method of the same object does not pass the proxy, so the annotation on the called method is not evaluated. |
| The check is where the proxy is | A secured service method is checked for every caller that uses the bean: controllers, other services, scheduled jobs. |

Proxying is the default mode. `mode = AdviceMode.ASPECTJ` weaves the check into the class instead, which also covers objects that Spring did not create.

When a check fails, the caller gets an `AccessDeniedException` (`org.springframework.security.access`, a `RuntimeException`). In a web request, `ExceptionTranslationFilter` turns it into a response: status 403 for a logged-in user, the start of authentication (login page or 401) for an anonymous one. If there is no `Authentication` in the `SecurityContext` at all, for example on a thread outside a web request, the call fails with an `AuthenticationCredentialsNotFoundException`.

## URL-level or method-level

| Use URL rules (`authorizeRequests`) when | Use method security when |
|---|---|
| The rule is about a path or an HTTP method: `/admin/**`, every `POST` | The rule depends on an argument or on the returned object |
| Whole areas of the application share one rule | One business operation is reached through several URLs or callers |
| The request should be refused early, before any controller runs | The rule belongs to the service layer and must hold whoever calls it |
| Static resources and pages without a method to annotate | The rule needs more than "has this role" |

They are not alternatives. The reference documentation recommends both: URL rules reduce what an attacker can reach, and method security still holds if a URL rule was forgotten or bypassed (defence in depth).

## Exam traps

- **Annotations without the switch.** `@PreAuthorize` protects nothing when method security is not enabled at all or only another switch is set. Nothing warns you.
- **The wrong switch.** `securedEnabled` does not enable `@RolesAllowed`, and `jsr250Enabled` does not enable `@Secured`.
- **`@Secured("ADMIN")` for a user with `ROLE_ADMIN`.** `@Secured` adds no prefix. Write `@Secured("ROLE_ADMIN")`.
- **`@PostAuthorize` as a guard.** The method runs first. Only the return value is withheld.
- **Expecting an exception from `@PostFilter` or `@PreFilter`.** They remove elements silently.
- **Calling a secured method through `this`.** No proxy, no check. The same holds for objects created with `new`.
- **401 or `AuthenticationException` for a denied method call.** A logged-in user without the authority gets an `AccessDeniedException`, which becomes 403.
- **`@Secured({"ROLE_A", "ROLE_B"})` read as "both".** It means either.
- **`@RolesAllowed` taken for a Spring annotation.** It is JSR-250 and needs `jsr250Enabled`.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "expression", "SpEL", "depends on a method argument" | `@PreAuthorize` with `#argument` |
| "after the method", "depends on the returned object" | `@PostAuthorize` with `returnObject` |
| "remove elements the user may not see from the returned list" | `@PostFilter` with `filterObject` |
| "standard annotation", "JSR-250" | `@RolesAllowed`, `jsr250Enabled` |
| "list of roles, no expression, Spring Security's own" | `@Secured`, `securedEnabled` |
| "annotation is present but everyone can call the method" | Switch not set, self-invocation, or not a Spring bean |
| "calls another method of the same class" | Self-invocation bypasses the proxy |
| "what does the caller get when access is denied" | `AccessDeniedException`, 403 in a web request |
| "the same service is used by several controllers" | Method security |

## Read more

- [EnableGlobalMethodSecurity](https://docs.spring.io/spring-security/site/docs/5.5.x/reference/html5/#enableglobalmethodsecurity)
- [Method security expressions](https://docs.spring.io/spring-security/site/docs/5.5.x/reference/html5/#method-security-expressions)
- [Common built-in expressions](https://docs.spring.io/spring-security/site/docs/5.5.x/reference/html5/#el-common-built-in)
- [EnableGlobalMethodSecurity (Javadoc)](https://docs.spring.io/spring-security/site/docs/5.5.x/api/org/springframework/security/config/annotation/method/configuration/EnableGlobalMethodSecurity.html)
- [Understanding AOP proxies](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html#aop-understanding-aop-proxies)
- [Handling security exceptions](https://docs.spring.io/spring-security/site/docs/5.5.x/reference/html5/#servlet-exceptiontranslationfilter)
