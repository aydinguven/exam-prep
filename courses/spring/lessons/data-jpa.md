---
id: data-jpa
title: "JPA with Spring Boot and Spring Data repositories"
domain: data
competency: data-jpa
order: 3
minutes: 16
---

## The idea

The Java Persistence API (JPA) maps objects to tables, so you work with entities instead of SQL and result sets. The price is setup: a `DataSource`, an `EntityManagerFactory` that knows your entity classes, a transaction manager, and a repository class per entity that repeats the same create, read, update and delete (CRUD) code.

Two projects remove that work, and the exam wants you to keep them apart:

- **Spring Boot** does the setup. With `spring-boot-starter-data-jpa` on the classpath it auto-configures the infrastructure beans from what it finds.
- **Spring Data JPA** removes the repository code. You declare an interface, and Spring Data creates the implementation at runtime.

## What Spring Boot configures

`spring-boot-starter-data-jpa` brings Hibernate (the JPA provider), Spring Data JPA and Spring ORM, and with them `spring-jdbc` and the HikariCP connection pool. From that classpath Spring Boot auto-configures:

| Bean | Rule |
|---|---|
| `DataSource` | With `spring.datasource.url`: a pooled connection to that database. Without it: an embedded H2, HSQL or Derby database, if one is on the classpath |
| `EntityManagerFactory` | A `LocalContainerEntityManagerFactoryBean` with Hibernate. No `persistence.xml` needed: entities are found by scanning |
| Transaction manager | A `JpaTransactionManager`, with `@Transactional` support enabled |
| Spring Data repositories | A bean for every repository interface found |

The first three back off when you define your own bean of that type. The repository scan backs off when you declare `@EnableJpaRepositories` yourself. Scanning starts at the package of the class annotated with `@SpringBootApplication` and covers its sub-packages. That holds for entities and for repository interfaces, and two different annotations move the two scans:

| What lives elsewhere | Annotation |
|---|---|
| Entity classes (`@Entity`, `@Embeddable`, `@MappedSuperclass`) | `@EntityScan` |
| Repository interfaces | `@EnableJpaRepositories` |

Inside the main package you need neither. Without Spring Boot, `@EnableJpaRepositories` on a `@Configuration` class is required, and so are the `EntityManagerFactory` and transaction manager beans.

An entity needs little:

```java
@Entity
public class City {
    @Id
    @GeneratedValue
    private Long id;
    private String name;

    protected City() { }          // JPA requires a no-argument constructor
    public City(String name) { this.name = name; }
}
```

`@Entity` and an identifier (`@Id`) are mandatory. `@Table` and `@Column` are only needed where the names in the database differ from the defaults. In the versions of this exam the annotations come from `javax.persistence`.

## The spring.jpa properties and database initialization

```properties
spring.datasource.url=jdbc:postgresql://localhost/rewards
spring.jpa.hibernate.ddl-auto=validate
spring.jpa.show-sql=true
spring.jpa.properties.hibernate.jdbc.batch_size=20
```

| Property | What it does | Default |
|---|---|---|
| `spring.jpa.hibernate.ddl-auto` | What Hibernate does to the schema at startup: `none`, `validate`, `update`, `create`, `create-drop` | `create-drop` with an embedded database and no schema manager such as Flyway or Liquibase, otherwise `none` |
| `spring.jpa.show-sql` | Logs the SQL statements | `false` |
| `spring.jpa.properties.*` | Passed to the JPA provider as native properties, with the prefix removed | |
| `spring.sql.init.mode` | When `schema.sql` and `data.sql` run: `embedded`, `always`, `never` | `embedded` |
| `spring.jpa.defer-datasource-initialization` | Run the scripts after Hibernate has created the schema | `false` |

The default of `ddl-auto` explains a classic surprise: the tables appear by themselves with H2 and are missing after the switch to a real database.

Spring Boot also runs SQL scripts. It loads `schema.sql` for the schema (data definition language, DDL) and `data.sql` for the data from the root of the classpath, by default only for an embedded database. A failing script stops the startup. The scripts run **before** the `EntityManagerFactory` is created. To fill tables that Hibernate creates, set `spring.jpa.defer-datasource-initialization=true`. The documentation recommends one mechanism for the schema, not both.

## Repository interfaces

You pick the interface to extend by the methods you want. Each one adds to the one before it:

| Interface | Adds |
|---|---|
| `Repository<T, ID>` | Nothing. A marker that captures the entity type and the ID type |
| `CrudRepository<T, ID>` | `save`, `findById` (returns `Optional<T>`), `findAll` (returns `Iterable<T>`), `count`, `delete`, `existsById` and more |
| `PagingAndSortingRepository<T, ID>` | `findAll(Sort)` and `findAll(Pageable)`, which returns a `Page<T>` |
| `JpaRepository<T, ID>` | JPA specifics: `flush`, `saveAndFlush`, batch deletes, and `findAll` variants that return a `List<T>` |

No class implements your interface. For each interface, Spring Data registers a factory bean that creates a **proxy at runtime**. Calls to the CRUD methods go to Spring Data's `SimpleJpaRepository`; calls to your own methods run a query. You do not annotate the interface with `@Repository`.

The CRUD methods are transactional out of the box: reads with `readOnly = true`, the others with a plain `@Transactional`. Called from a `@Transactional` service method, they join that transaction.

**Newer versions:** in Spring Data 3 (Spring Boot 3), `PagingAndSortingRepository` no longer extends `CrudRepository`, new `ListCrudRepository` variants return `List`, and the JPA annotations move to `jakarta.persistence`.

## Query methods

```java
public interface CustomerRepository extends CrudRepository<Customer, Long> {
    List<Customer> findByLastNameOrderByFirstNameAsc(String lastName);   // derived
    Optional<Customer> findByEmailIgnoreCase(String email);              // derived
    long countByCity(String city);                                       // derived count

    @Query("select c from Customer c where c.city = :city and c.active = true")
    List<Customer> activeIn(@Param("city") String city);                 // declared, JPQL
}
```

A **derived query** is built from the method name. The subject (`find…By`, `read…By`, `get…By`, `count…By`, `exists…By`, `delete…By`) says what to do, and everything after the first `By` is the condition: entity property names joined with `And` and `Or`, with keywords such as `Between`, `LessThan`, `Like`, `Containing`, `In`, `IsNull`, `IgnoreCase` and `OrderBy…Asc`. `findFirst` or `findTop3` limits the result. The names are checked against the entity when the repository is created, which by default happens at startup. A method that names a property the entity does not have therefore makes the application fail **at startup**, not at the first call.

A **declared query** is given with `@Query`. It is a Java Persistence Query Language (JPQL) query unless `nativeQuery = true` makes it SQL. Parameters bind by position (`?1`) or by name (`:city` with `@Param`). An `update` or `delete` in `@Query` also needs `@Modifying`. Spring Data looks for a declared query first and derives one from the name only if it finds none.

| Return type | No match gives |
|---|---|
| `Customer` | `null` |
| `Optional<Customer>` | An empty `Optional` |
| `List<Customer>`, `Page<Customer>` | An empty result, never `null` |

A `Pageable` or `Sort` parameter adds paging or sorting to a query method. Returning a `Page` costs an extra count query.

## Exam traps

- **"A repository interface needs an implementation class or `@Repository`."** Spring Data creates a proxy at runtime. Extending `Repository` or a sub-interface is enough.
- **"The implementation is generated at compile time."** It is a runtime proxy. Nothing is generated in the build.
- **"A Spring Boot application needs `@EnableJpaRepositories`."** Auto-configuration does the same from the main class's package down. The annotation is for other packages, or for applications without Spring Boot.
- **"`@ComponentScan` or `@EnableJpaRepositories` finds entities in another package."** Entities are found by `@EntityScan`.
- **"Spring Boot always creates the tables."** `ddl-auto` defaults to `create-drop` only for an embedded database. For any other database it is `none`.
- **"`data.sql` can insert into tables that Hibernate creates."** The scripts run first, unless `spring.jpa.defer-datasource-initialization` is `true`.
- **"`@Query` takes SQL."** JPQL by default: entity and property names, not table and column names. SQL needs `nativeQuery = true`.
- **"A derived query that finds nothing throws `EmptyResultDataAccessException`."** That is `JdbcTemplate.queryForObject`. A query method returns `null`, an empty `Optional` or an empty collection.
- **"`findAll()` of `CrudRepository` returns a `List`."** It returns `Iterable`. `JpaRepository` narrows it to `List`.
- **"A misspelled property in a method name fails when the method is called."** It fails when the repository is created, at startup.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "which beans does Spring Boot auto-configure for JPA" | `DataSource`, `EntityManagerFactory`, `JpaTransactionManager`, the repositories |
| "entities in a package outside the application's base package" | `@EntityScan` |
| "repository interfaces in another package", "without Spring Boot" | `@EnableJpaRepositories` |
| "tables are no longer created after moving off H2" | Default of `spring.jpa.hibernate.ddl-auto` |
| "log the SQL statements" | `spring.jpa.show-sql=true` |
| "no implementation class exists" | Runtime proxy, backed by `SimpleJpaRepository` |
| "paging", "`Pageable`" | `PagingAndSortingRepository` or `JpaRepository` |
| "`saveAndFlush`", "`flush`", batch delete | `JpaRepository` |
| "query is not expressible in a method name", "JPQL" | `@Query` |
| "native SQL" | `@Query(nativeQuery = true)` |
| "marker interface" | `Repository<T, ID>` |

## Read more

- [Spring Boot: JPA and Spring Data JPA](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.sql.jpa-and-spring-data)
- [Spring Boot: configure a DataSource](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/features.html#features.sql.datasource)
- [Spring Boot: database initialization](https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/howto.html#howto.data-initialization)
- [Spring Data JPA: core concepts of repositories](https://docs.spring.io/spring-data/jpa/docs/2.5.x/reference/html/#repositories.core-concepts)
- [Spring Data JPA: defining query methods](https://docs.spring.io/spring-data/jpa/docs/2.5.x/reference/html/#repositories.query-methods.details)
- [Spring Data JPA: query creation and @Query](https://docs.spring.io/spring-data/jpa/docs/2.5.x/reference/html/#jpa.query-methods)
