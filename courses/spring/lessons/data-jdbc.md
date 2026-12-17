---
id: data-jdbc
title: "Spring JDBC: JdbcTemplate, callbacks for result sets and the data access exceptions"
domain: data
competency: data-jdbc
order: 1
minutes: 14
---

## The idea

Plain JDBC makes you repeat the same steps around every SQL statement: get a connection, create a statement, loop over the result set, catch the checked `SQLException`, and close everything in the right order even when something fails. Most bugs sit in that repeated part, not in the SQL.

`JdbcTemplate` is the template method pattern applied to JDBC. The template owns the fixed steps. You hand it the parts that differ: the SQL, the parameter values, and a callback that says what to do with the rows. The reference documentation shows the split as a table:

| Step | Spring | You |
|---|---|---|
| Define connection parameters (the `DataSource`) | | X |
| Open the connection | X | |
| Specify the SQL statement | | X |
| Declare parameters and provide their values | | X |
| Prepare and run the statement | X | |
| Set up the loop over the results | X | |
| Do the work for each row | | X |
| Process any exception | X | |
| Handle transactions | X | |
| Close the connection, the statement and the result set | X | |

"Process any exception" means two things: `JdbcTemplate` catches every `SQLException`, and it translates it into an unchecked exception of the `DataAccessException` hierarchy.

## Configuring a JdbcTemplate

A `JdbcTemplate` needs one thing: a `javax.sql.DataSource`, the connection factory of the JDBC specification. The template asks it for a connection for each operation and releases the connection afterwards. Inside a Spring-managed transaction, it uses the connection that the transaction manager has bound to the current thread instead.

```java
@Bean
public JdbcTemplate jdbcTemplate(DataSource dataSource) {
    return new JdbcTemplate(dataSource);
}
```

Facts the exam picks from this:

- **Thread safety.** An instance is thread-safe once configured. Configure one and inject it into as many repositories as you like. The only state it holds is the reference to the `DataSource`, which is not conversational state. You need a second instance only for a second database.
- **Spring Boot.** With a single `DataSource` bean and `spring-jdbc` on the classpath, Spring Boot auto-configures a `JdbcTemplate` and a `NamedParameterJdbcTemplate`. You inject them, you do not declare them.
- **`NamedParameterJdbcTemplate`** wraps a `JdbcTemplate` and lets you write `:firstName` instead of `?`.
- **`@Repository`** is not what makes `JdbcTemplate` translate exceptions. The template does that itself. `@Repository` marks the class for component scanning, and it switches on exception translation for code that uses a persistence API such as the Java Persistence API (JPA) directly.

## Query and update methods

| Method | Use it for | Returns |
|---|---|---|
| `queryForObject(sql, Integer.class, args...)` | One row with one column: a count, a name | The value, converted to the given type |
| `queryForObject(sql, rowMapper, args...)` | One row, mapped to a domain object | The mapped object |
| `queryForMap(sql, args...)` | One row, generic | `Map<String, Object>`: column name to value |
| `queryForList(sql, args...)` | Many rows, generic | `List<Map<String, Object>>`: one map per row |
| `queryForList(sql, String.class, args...)` | Many rows with one column | `List<String>` |
| `query(sql, callback, args...)` | Many rows, handled by a callback | Depends on the callback (next section) |
| `update(sql, args...)` | `INSERT`, `UPDATE`, `DELETE` | `int`: the number of rows affected |
| `execute(sql)` | Any other SQL, often data definition language (DDL) | Nothing |

```java
int count = jdbcTemplate.queryForObject(
        "select count(*) from t_actor where first_name = ?", Integer.class, "Joe");

int rows = jdbcTemplate.update(
        "update t_actor set last_name = ? where id = ?", "Banjo", 5276L);
```

Parameters are bound to the `?` placeholders in order, as varargs.

`queryForObject` and `queryForMap` expect **exactly one row**. No row throws `EmptyResultDataAccessException`. More than one row throws `IncorrectResultSizeDataAccessException`, which is the superclass of the first. Neither method returns `null` for "no row". A `null` comes back only when the single row holds an SQL `NULL` or your `RowMapper` returns `null`.

## Callbacks for result sets

`query(...)` takes one of three callback interfaces. All three are functional interfaces, so a lambda works. All three may throw `SQLException` from their method: the calling `JdbcTemplate` catches and translates it, so you write no `try` block.

| Callback | Method | Called | Returns | Use it when |
|---|---|---|---|---|
| `RowMapper<T>` | `T mapRow(ResultSet rs, int rowNum)` | Once per row | One object per row; `query` collects them into a `List<T>` | Each row becomes one object. The usual choice |
| `RowCallbackHandler` | `void processRow(ResultSet rs)` | Once per row | Nothing | You act on each row without building a list: write it to a file, count, add to a total. Typically stateful |
| `ResultSetExtractor<T>` | `T extractData(ResultSet rs)` | Once for the whole result set | One object for the whole result set | Several rows make up one object, for example an order joined with its line items |

```java
RowMapper<Actor> mapper = (rs, rowNum) ->
        new Actor(rs.getString("first_name"), rs.getString("last_name"));

List<Actor> all = jdbcTemplate.query(
        "select first_name, last_name from t_actor", mapper);
Actor one = jdbcTemplate.queryForObject(
        "select first_name, last_name from t_actor where id = ?", mapper, 1212L);
```

Who moves the cursor decides how the code looks. With `RowMapper` and `RowCallbackHandler` the template runs the loop: your method sees the current row and must not call `rs.next()`. With `ResultSetExtractor` you get the untouched `ResultSet` and write the loop yourself. In no case do you close the `ResultSet`.

A `RowMapper` is normally stateless, so one instance can be kept in a field and reused by every query that returns that type.

## Data access exceptions

JDBC reports every failure as the checked `SQLException`, with a vendor-specific error code inside. Spring replaces that with its own hierarchy in `org.springframework.dao`, with `DataAccessException` at the root.

- **Unchecked.** `DataAccessException` extends `RuntimeException`. Nothing forces you to catch or declare it. Catch a subclass only where you can do something about it.
- **Independent of the technology.** JDBC, JPA and Hibernate failures are translated into the same hierarchy, so a service does not know which one the repository uses.
- **Nothing is lost.** The original exception is wrapped as the cause.

| Exception | Thrown when |
|---|---|
| `DataIntegrityViolationException` | A constraint is violated. Its subclass `DuplicateKeyException` is for a primary key or unique constraint |
| `BadSqlGrammarException` | The SQL is invalid |
| `EmptyResultDataAccessException` | At least one row was expected, none came |
| `IncorrectResultSizeDataAccessException` | The result does not have the expected size |
| `CannotGetJdbcConnectionException` | No connection could be obtained |
| `OptimisticLockingFailureException`, `QueryTimeoutException` | Transient failures: a retry may succeed |

The translation is done by an `SQLExceptionTranslator`. The default, `SQLErrorCodeSQLExceptionTranslator`, looks up the vendor error code in the file `sql-error-codes.xml` for the database in use.

Because these exceptions are unchecked, they roll back a transaction by default when they leave a `@Transactional` method. The next lesson covers that.

**Newer versions:** Spring Framework 6.1 adds `JdbcClient`, a fluent API in front of `JdbcTemplate` and `NamedParameterJdbcTemplate`. `JdbcTemplate` itself works as described here.

## Exam traps

- **"`queryForObject` returns `null` when no row matches."** It throws `EmptyResultDataAccessException`. It expects exactly one row.
- **"`JdbcTemplate` is not thread-safe, so create one per request or per thread."** It is thread-safe once configured. One shared instance is the normal setup.
- **"`DataAccessException` is checked, so the method must declare it."** It is a `RuntimeException`.
- **"A callback has to catch `SQLException`."** `mapRow`, `processRow` and `extractData` declare `throws SQLException`. The template catches and translates.
- **"`RowMapper` for one object built from many rows."** `RowMapper` gives one object per row. One object for the whole result set is a `ResultSetExtractor`.
- **"`RowCallbackHandler` returns the list of mapped rows."** `processRow` returns `void`. The result lives in whatever state the handler keeps.
- **"`update` returns the generated key" or "`update` returns `true` on success."** It returns the number of rows affected.
- **"Without `@Repository`, `JdbcTemplate` throws `SQLException`."** The template translates on its own. `@Repository` matters for exception translation with JPA or Hibernate.
- **"Call `rs.next()` in `mapRow` to move to the row."** The template has already positioned the cursor. An extra `next()` skips rows.

## How the exam asks it

| Phrase in the question | Points to |
|---|---|
| "what does the developer still have to provide" | SQL, parameter values, the work per row. Not connections, loops, closing or exception handling |
| "a single value", "a count" | `queryForObject(sql, Integer.class)` |
| "no row matches the query" with `queryForObject` | `EmptyResultDataAccessException` |
| "each row as a `Map` keyed by column name" | `queryForList(sql)`; a single row: `queryForMap` |
| "map each row to a domain object" | `RowMapper` |
| "process each row, return nothing", "stream rows to a file" | `RowCallbackHandler` |
| "several rows into one object", "process the entire `ResultSet`" | `ResultSetExtractor` |
| "number of rows affected" | Return value of `update` |
| "shared by several repositories", "concurrent requests" | Thread-safe once configured |
| "without database-specific error codes", "unchecked" | `DataAccessException` hierarchy |
| "primary key or unique constraint violated" | `DuplicateKeyException`, a `DataIntegrityViolationException` |

## Read more

- [Data access with JDBC: who does what](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/data-access.html#jdbc)
- [Using JdbcTemplate](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/data-access.html#jdbc-JdbcTemplate)
- [Running queries](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/data-access.html#jdbc-statements-querying)
- [Consistent exception hierarchy](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/data-access.html#dao-exceptions)
- [Using SQLExceptionTranslator](https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/data-access.html#jdbc-SQLExceptionTranslator)
- [JdbcTemplate Javadoc](https://docs.spring.io/spring-framework/docs/5.3.x/javadoc-api/org/springframework/jdbc/core/JdbcTemplate.html)
