---
id: sec-web
title: "Security concepts, authentication and authorization of web requests"
domain: sec
competency: sec-web
order: 1
minutes: 18
---

## The idea

Every request raises two questions: who is calling (authentication) and may this caller do this (authorization). Spring Security answers both in servlet filters, before the request reaches the `DispatcherServlet`. A filter that authenticates the caller stores the result, an `Authentication` object, in the `SecurityContext`. A later filter reads it and compares its authorities with the rule for the URL. Controllers and services can read the same object. The exam asks for the vocabulary, the chain of filters, what Spring Boot sets up when you configure nothing, and what a given piece of `HttpSecurity` configuration results in.

## The vocabulary

| Term | Meaning | In the code |
|---|---|---|
| Principal | The user, device or system that acts | `Authentication.getPrincipal()`, often a `UserDetails` |
| Authentication | Verifying the identity of the principal | `AuthenticationManager` |
| Authorization | Deciding whether the authenticated principal may do something | `authorizeRequests()`, method security |
| Authority | A permission granted to the principal, as a string | `GrantedAuthority` |
| Role | An authority whose name starts with `ROLE_` | `hasRole("ADMIN")` checks `ROLE_ADMIN` |
| Secured resource | What is protected: a URL or a method | A matcher, an annotated method |

```java
Authentication auth = SecurityContextHolder.getContext().getAuthentication();
String name = auth.getName();
Object principal = auth.getPrincipal();
Collection<? extends GrantedAuthority> authorities = auth.getAuthorities();
```

`SecurityContextHolder` holds the `SecurityContext`, which holds the `Authentication` (principal, credentials, authorities). By default the holder uses a `ThreadLocal`: any code on the request thread can read the context through the static method, and a thread you start yourself does not see it.

## The filter chain

| Class | Comes from | Job |
|---|---|---|
| `DelegatingFilterProxy` | Spring Framework | A servlet filter registered with the container. It holds no security logic: it looks up a bean that implements `Filter` (named `springSecurityFilterChain`) and delegates to it. |
| `FilterChainProxy` | Spring Security | That bean. It picks the `SecurityFilterChain` for the request and runs its filters. |
| `SecurityFilterChain` | Spring Security | A request matcher plus an ordered list of security filters, built from `HttpSecurity`. |

With several `SecurityFilterChain` beans, only the first chain that matches the request is used. Inside a chain, `ExceptionTranslationFilter` turns security exceptions into responses. A caller who is not authenticated is asked to authenticate: a redirect to the login page with form login, status 401 with a `WWW-Authenticate` header with HTTP Basic. An authenticated caller who lacks the authority gets status 403.

## What Spring Boot sets up

With `spring-boot-starter-security` on the classpath and no security configuration of your own:

- Every request to the application needs an authenticated user.
- There is one user named `user`. Its password is generated at each start and logged at WARN level (`Using generated security password: ...`).
- Form login and HTTP Basic are both on. The `Accept` header of the request decides which one answers.
- Cross-site request forgery (CSRF) protection, logout and the security response headers are on.

```properties
spring.security.user.name=admin
spring.security.user.password=s3cret
```

| You declare | Spring Boot no longer provides |
|---|---|
| A `SecurityFilterChain` bean or a `WebSecurityConfigurerAdapter` bean | Its default web security. Your configuration is all there is: form login and HTTP Basic exist only if you configure them. |
| A `UserDetailsService`, `AuthenticationProvider` or `AuthenticationManager` bean | The generated user |

The two back off separately. A `SecurityFilterChain` bean alone leaves the generated user in place.

## Configuring authorization

Extend `WebSecurityConfigurerAdapter` in a `@Configuration` class and override `configure(HttpSecurity)`:

```java
@Override
protected void configure(HttpSecurity http) throws Exception {
    http.authorizeRequests()
            .antMatchers("/", "/css/**").permitAll()
            .antMatchers("/admin/**").hasRole("ADMIN")
            .antMatchers(HttpMethod.POST, "/orders/**").hasAuthority("order:write")
            .anyRequest().authenticated()
        .and().formLogin()
        .and().httpBasic();
}
```

The other way is a bean method `SecurityFilterChain filterChain(HttpSecurity http)` that ends with `return http.build();`.

**Newer versions:** Spring Security 6 (Spring Boot 3) removed `WebSecurityConfigurerAdapter`, `antMatchers` and `mvcMatchers`. You declare a `SecurityFilterChain` bean and write `authorizeHttpRequests` with `requestMatchers(...)`.

| Rule | Lets through |
|---|---|
| `permitAll()` | Everyone, also anonymous callers |
| `authenticated()` | Any authenticated user |
| `hasRole("ADMIN")` | Users with the authority `ROLE_ADMIN`: the prefix is added for you |
| `hasAuthority("order:write")` | Users with exactly that authority: nothing is added |
| `hasAnyRole(...)`, `hasAnyAuthority(...)` | Users with at least one of them |
| `denyAll()` | Nobody |
| `access("...")` | Whoever the Spring Expression Language (SpEL) expression allows, for example `hasRole('ADMIN') and hasRole('DBA')` |

**The order matters.** The rules are tried in the order they are declared, and the first one that matches the request decides. Put the specific patterns first and `anyRequest()` last. A rule after a broader one that matches the same URLs is never reached.

**The `ROLE_` prefix.** `hasRole("ADMIN")` and `hasAuthority("ROLE_ADMIN")` check the same authority. `User.roles("ADMIN")` grants `ROLE_ADMIN`, and `User.authorities("ROLE_ADMIN")` does the same. Do not write `hasRole("ROLE_ADMIN")` in Java configuration: it is rejected because the prefix is inserted automatically.

`antMatchers("/admin")` matches that path only. `mvcMatchers("/admin")` matches with the rules of Spring MVC, so it also covers what MVC maps to the same handler, such as `/admin/`.

| Feature | Default behaviour |
|---|---|
| `formLogin()` | Generates a login page at `/login` unless `loginPage(...)` names your own. The form posts `username` and `password` to `/login`. |
| `httpBasic()` | Reads the credentials from the `Authorization` header of each request |
| `logout()` | `POST /logout` invalidates the HTTP session, clears the `SecurityContextHolder` and redirects to `/login?logout` |
| `csrf()` | On by default. Every request except GET, HEAD, TRACE and OPTIONS must carry the CSRF token, or it is refused with 403. `csrf().disable()` switches it off. |

## Configuring authentication

```java
@Bean
UserDetailsService users() {
    UserDetails admin = User.withUsername("admin")
        .password("{bcrypt}$2a$10$GRLdNijSQMUvl/au9ofL.eDwmoohzzS7.rmNSJZ.0FxO/BTk76klW")
        .roles("ADMIN")
        .build();
    return new InMemoryUserDetailsManager(admin);
}
```

| Type | Job |
|---|---|
| `AuthenticationManager` | The one entry point: takes an `Authentication` with credentials, returns an authenticated one or throws an `AuthenticationException` |
| `ProviderManager` | The usual `AuthenticationManager`. It asks a list of `AuthenticationProvider` objects. |
| `AuthenticationProvider` | Performs one kind of authentication. `DaoAuthenticationProvider` does username and password. |
| `UserDetailsService` | Loads a user by name: `loadUserByUsername` returns a `UserDetails` with the stored password and the authorities |
| `PasswordEncoder` | Compares the submitted password with the stored one |

For a login, the filter builds a `UsernamePasswordAuthenticationToken`, the `ProviderManager` hands it to `DaoAuthenticationProvider`, which loads the user from the `UserDetailsService` and checks the password with the `PasswordEncoder`. The filter stores the result in the `SecurityContextHolder`.

| User store | Class |
|---|---|
| In memory | `InMemoryUserDetailsManager` |
| Relational database (JDBC) | `JdbcUserDetailsManager`, with default queries for the tables `users` and `authorities` |
| Anything else | Your own `UserDetailsService` bean |

In a `WebSecurityConfigurerAdapter` you can also override `configure(AuthenticationManagerBuilder auth)` and call `auth.inMemoryAuthentication()`, `auth.jdbcAuthentication().dataSource(dataSource)`, `auth.userDetailsService(...)` or `auth.authenticationProvider(...)`.

**Passwords.** A `PasswordEncoder` is a one-way transformation: nothing decodes a stored password. The default is `DelegatingPasswordEncoder`, which expects `{id}encodedPassword`. The id selects the encoder that checks the password: `{bcrypt}` for `BCryptPasswordEncoder`, `{noop}` for plain text (demos only). New passwords are encoded with bcrypt. A stored password without an id fails with `There is no PasswordEncoder mapped for the id "null"`. If you declare your own `PasswordEncoder` bean, for example a `BCryptPasswordEncoder`, it replaces the delegating one, and the stored passwords then carry no prefix.

## Exam traps

- **`hasRole("ROLE_ADMIN")` in Java configuration.** The prefix is added for you. Write `hasRole("ADMIN")` or `hasAuthority("ROLE_ADMIN")`.
- **A broad matcher before a specific one.** `antMatchers("/api/**").authenticated()` followed by `antMatchers("/api/public/**").permitAll()` never permits anything: the first match wins, not the most specific.
- **Expecting form login after declaring your own `SecurityFilterChain`.** Spring Boot's defaults back off completely. What you do not configure is not there.
- **Thinking a `UserDetailsService` bean switches off the default web security.** It only replaces the generated user. Every request still needs authentication.
- **401 for a logged-in user without the role.** Not authenticated leads to a login challenge. Authenticated without the authority is 403.
- **`DelegatingFilterProxy` as a Spring Security class with security logic.** It is a Spring Framework class that only delegates to the `FilterChainProxy` bean.
- **A stored password without `{id}` with the default encoder.** Add the prefix or declare the matching `PasswordEncoder` bean.
- **`web.ignoring()` as a synonym of `permitAll()`.** Requests ignored in `configure(WebSecurity web)` skip the security filters completely, so they get no CSRF protection and no security headers. `permitAll()` keeps the filters and only opens the rule.
- **Blaming the role when a POST fails with 403 and the same user's GET works.** With CSRF protection on, a POST without the token is refused, whatever the role.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "verifies who the caller is" | Authentication |
| "decides whether the user may" | Authorization |
| "registered with the servlet container, delegates to a bean" | `DelegatingFilterProxy` |
| "chooses the `SecurityFilterChain` for the request" | `FilterChainProxy` |
| "where is the current user stored" | `SecurityContextHolder`, `ThreadLocal` by default |
| "only the starter was added", "generated password" | Spring Boot defaults: user `user`, everything secured |
| "the more specific rule is never applied" | Order of the matchers: first match wins |
| "authority `ROLE_ADMIN`" | `hasRole("ADMIN")` or `hasAuthority("ROLE_ADMIN")` |
| "loads the user by name" | `UserDetailsService` |
| "`{bcrypt}`", "`{noop}`" | `DelegatingPasswordEncoder` |
| "authenticated, but lacks the role" | 403 |

## Read more

- [Servlet security: the big picture](https://docs.spring.io/spring-security/site/docs/5.5.x/reference/html5/#servlet-architecture)
- [Authentication architecture](https://docs.spring.io/spring-security/site/docs/5.5.x/reference/html5/#servlet-authentication)
- [Authorize HttpServletRequest with FilterSecurityInterceptor](https://docs.spring.io/spring-security/site/docs/5.5.x/reference/html5/#servlet-authorization-filtersecurityinterceptor)
- [Password storage and DelegatingPasswordEncoder](https://docs.spring.io/spring-security/site/docs/5.5.x/reference/html5/#authentication-password-storage)
- [Java configuration and HttpSecurity](https://docs.spring.io/spring-security/site/docs/5.5.x/reference/html5/#jc-httpsecurity)
- [Security in Spring Boot](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.security)
