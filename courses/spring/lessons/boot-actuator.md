---
id: boot-actuator
title: "Actuator: endpoints, securing them, custom metrics and health indicators"
domain: boot
competency: boot-actuator
order: 3
minutes: 17
---

## The idea

Once an application runs in production, other questions matter than during development. Is it up? Which configuration is it running with? How many requests does it handle, and how slowly? Spring Boot Actuator answers them without code of yours: add `spring-boot-starter-actuator` and the application gets a set of **endpoints**. Each endpoint has an id and answers one question. Over HTTP it is reached under `/actuator/<id>`, over Java Management Extensions (JMX) as a managed bean.

Two things carry most exam questions. First, an endpoint is only available when it is both **enabled** and **exposed**, and those are separate switches with separate defaults. Second, health and metrics are extension points: you add a bean, and Actuator picks it up.

## Endpoints: enabled and exposed

| Endpoint id | Shows |
|---|---|
| `health` | Whether the application and the things it depends on are up |
| `info` | Arbitrary application information, such as `info.*` properties and build data |
| `metrics` | The meters of the application and their values |
| `env` | The properties of the `Environment` |
| `configprops` | All `@ConfigurationProperties` beans |
| `beans` | All beans in the application context |
| `conditions` | Which auto-configuration conditions matched and which did not |
| `mappings` | All `@RequestMapping` paths |
| `loggers` | The log levels, and lets you change them at run time |
| `threaddump`, `heapdump` | A thread dump, a heap dump file |
| `shutdown` | Shuts the application down gracefully |

| | Enabled | Exposed |
|---|---|---|
| Means | The endpoint exists as a bean | The endpoint is reachable over one technology: HTTP ("web") or JMX |
| Property | `management.endpoint.<id>.enabled` | `management.endpoints.web.exposure.include` and `.exclude` (the same under `jmx`) |
| Default in Spring Boot 2.5 | Every endpoint except `shutdown` | Web: only `health`. JMX: all (`*`) |

JMX itself is off unless `spring.jmx.enabled=true`, so out of the box the only thing reachable is `/actuator/health`.

```properties
management.endpoints.web.exposure.include=health,info,metrics
management.endpoint.shutdown.enabled=true
management.endpoints.web.base-path=/manage
management.server.port=8081
```

- `include` and `exclude` take endpoint ids or `*` for all. `exclude` wins over `include`. In YAML, quote the `*`.
- `shutdown` is enabled above but still not reachable over HTTP: it is not in the `include` list.
- `management.endpoints.web.base-path` replaces the `/actuator` prefix. The base path itself answers with a discovery page of links to the endpoints.
- `management.server.port` moves the endpoints to their own port, so a firewall can keep them internal. The application stays on `server.port`. The value `-1` switches the HTTP endpoints off.
- `management.endpoints.enabled-by-default=false` turns enabling into opt-in.

**Newer versions:** current Spring Boot exposes only `health` over JMX as well, and controls an endpoint with `management.endpoint.<id>.access` (`none`, `read-only`, `unrestricted`).

## Securing the HTTP endpoints

Exposure is not security: an exposed endpoint answers everyone who can reach the port. Endpoints such as `env` and `heapdump` reveal secrets, so secure them like any other sensitive URL.

With Spring Security on the classpath and no security configuration of your own, Spring Boot requires authentication for every endpoint except `health`. As soon as you define your own `WebSecurityConfigurerAdapter` or `SecurityFilterChain`, that default backs off and the rules for the endpoints are yours to write. `EndpointRequest` builds the request matchers, and they follow `management.endpoints.web.base-path`, so no path is hard-coded:

```java
@Override
protected void configure(HttpSecurity http) throws Exception {
    http.authorizeRequests()
            .requestMatchers(EndpointRequest.to("health", "info")).permitAll()
            .requestMatchers(EndpointRequest.toAnyEndpoint()).hasRole("OPS")
            .anyRequest().authenticated()
        .and().httpBasic();
}
```

| Matcher | Matches |
|---|---|
| `EndpointRequest.toAnyEndpoint()` | Every endpoint, and the discovery page |
| `EndpointRequest.to("health", "info")` or `to(HealthEndpoint.class)` | The named endpoints |
| `EndpointRequest.toAnyEndpoint().excluding("health")` | Every endpoint except the named ones |

The first matching rule decides, so the specific rule goes first. Endpoints called with `POST` (`shutdown`, changing a level through `loggers`) also need a CSRF token while CSRF protection is on.

How much `health` tells is a separate setting, `management.endpoint.health.show-details`:

| Value | Who sees the details of each indicator |
|---|---|
| `never` (default) | Nobody. The response is only the overall status |
| `when-authorized` | Authenticated users. With `management.endpoint.health.roles` set, only users in one of those roles |
| `always` | Everyone |

## Custom health indicators

The `health` endpoint asks every `HealthIndicator` bean for a `Health`: a `Status` and optional details. Spring Boot registers indicators for what it finds, such as `db` (a `DataSource`), `diskspace` and `ping`. `management.health.<key>.enabled=false` switches one off. Your own indicator is one more bean:

```java
@Component
public class StockHealthIndicator implements HealthIndicator {

    @Override
    public Health health() {
        int failed = failedFeeds();
        if (failed > 0) {
            return Health.down().withDetail("failedFeeds", failed).build();
        }
        return Health.up().build();
    }
}
```

- The entry in the response is named after the bean without the suffix `HealthIndicator`: here `stock`.
- `Health.up()`, `down()`, `outOfService()`, `unknown()` and `status("...")` return a builder. `withDetail` adds data and `build()` finishes.
- With `AbstractHealthIndicator` you implement `doHealthCheck(Health.Builder builder)` instead. An exception thrown from it becomes status `DOWN`.

The overall status is aggregated: a `StatusAggregator` sorts the statuses of all indicators by severity and reports the first. The default order is `DOWN`, `OUT_OF_SERVICE`, `UP`, `UNKNOWN`. One `DOWN` makes the application `DOWN`. `UP` together with `UNKNOWN` is `UP`.

| Overall status | HTTP status of `/actuator/health` |
|---|---|
| `UP`, `UNKNOWN` | 200 |
| `DOWN`, `OUT_OF_SERVICE` | 503 |

For a status of your own (`Health.status("FATAL")`), place it with `management.endpoint.health.status.order` and map it with `management.endpoint.health.status.http-mapping.fatal=503`. A custom mapping replaces the default ones, so list `down` and `out-of-service` there too.

A **health group** is a named subset of the indicators with its own URL:

```properties
management.endpoint.health.group.ready.include=db,stock
```

`/actuator/health/ready` now reports only those two. Kubernetes liveness and readiness probes use such groups.

## Custom metrics

Metrics come from Micrometer, a facade for monitoring systems in the way SLF4J is one for logging. You write against `MeterRegistry`. Spring Boot auto-configures a composite registry and adds a registry for every `micrometer-registry-<system>` on the classpath (Prometheus, Datadog and others). With none, a simple in-memory registry is used, so the `metrics` endpoint still works.

| Meter | Measures | Example |
|---|---|---|
| `Counter` | A count that only goes up | Orders placed |
| `Gauge` | A current value that goes up and down, read when it is sampled | Queue size |
| `Timer` | How often something happened and how long it took: count, total time, maximum | A call to a remote service |
| `DistributionSummary` | The distribution of values that are not durations | Payload sizes |

```java
@Service
public class OrderService {
    private final Counter placed;

    public OrderService(MeterRegistry registry) {
        this.placed = registry.counter("orders.placed", "channel", "web");
    }

    public void place(Order order) {
        placed.increment();
    }
}
```

`"channel", "web"` is a **tag**, a key with a value. A meter is identified by its name together with its tags, so the same name with another tag value is another meter. Tags let you slice one metric by dimension.

`/actuator/metrics` lists the meter names, `/actuator/metrics/orders.placed` shows one, and `?tag=channel:web` narrows it to a tag. Without the tag the values of all matching meters are added up. Spring Boot registers many meters itself, for the JVM and the system, and it times every Spring MVC request as `http.server.requests`. `management.metrics.tags.region=eu` adds a common tag to every meter.

## Exam traps

- **"All endpoints are exposed over HTTP by default."** In Spring Boot 2.5 only `health` is. "Enabled by default" is true for all but `shutdown`, which is another matter.
- **"Enabling `shutdown` makes it callable."** It must also be exposed.
- **"`include=*` overrides `exclude`."** `exclude` takes precedence.
- **"`show-details` defaults to `when-authorized`."** The default is `never`.
- **"`UP` and `UNKNOWN` together give `UNKNOWN`."** `UP` ranks before `UNKNOWN`. Only `DOWN` and `OUT_OF_SERVICE` outrank `UP`.
- **"`OUT_OF_SERVICE` answers 200."** It maps to 503, like `DOWN`.
- **"A health indicator must be registered in a property."** Any `HealthIndicator` bean is picked up.
- **A `Counter` for a value that can fall.** A counter only increments. Use a `Gauge`.
- **"`management.server.port` also moves the application."** Only the endpoints move.
- **"Actuator needs Spring Security."** It works without. Then nothing protects what you expose.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "reachable over HTTP", "make the endpoint available on the web" | `management.endpoints.web.exposure.include` |
| "switch the endpoint on", "`shutdown`" | `management.endpoint.<id>.enabled` |
| "another path than `/actuator`" | `management.endpoints.web.base-path` |
| "endpoints on a separate port" | `management.server.port` |
| "request matcher for Actuator endpoints" | `EndpointRequest.toAnyEndpoint()`, `EndpointRequest.to(...)` |
| "show the health details only to logged-in users" | `show-details=when-authorized` |
| "report whether a downstream system is reachable" | A `HealthIndicator` bean |
| "overall status of several indicators" | Order `DOWN`, `OUT_OF_SERVICE`, `UP`, `UNKNOWN` |
| "count events", "current size", "measure duration" | `Counter`, `Gauge`, `Timer` |
| "slice a metric by region or channel" | Tags |

## Read more

- [Actuator endpoints: enabling and exposing](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/actuator.html#actuator.endpoints)
- [Securing HTTP endpoints](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/actuator.html#actuator.endpoints.security)
- [Health information](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/actuator.html#actuator.endpoints.health)
- [Monitoring and management over HTTP](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/actuator.html#actuator.monitoring)
- [Metrics](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/actuator.html#actuator.metrics)
- [Registering custom metrics](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/actuator.html#actuator.metrics.registering-custom)
