---
id: question-technique
title: Question technique
---

Two kinds of question make up most of the exam. One shows a few lines of code or configuration and asks what happens. The other asks which statement, or which two statements, about a feature are true. In both, the wrong options are real Spring: an annotation from a neighbouring feature, a default that belongs to something else, behaviour that would be true with one more attribute.

## Read the question line first

The last line tells you what is wanted and how many answers.

| The question says | What decides |
|---|---|
| Which statement is true | Exactly one option is fully correct. An option with one wrong word in it is wrong. |
| Which two statements are true | Judge each option alone as true or false. You need both for the mark. |
| What is the result / What happens | Walk through what Spring does, step by step: is there a proxy, which bean is injected, which property source wins. |
| Which annotation / interface / class | The options are near neighbours. Know what each one is for. |
| by default / without further configuration | The default is the answer, not what most projects configure. |
| What is the best / simplest way | Several options may work. Choose the one Spring intends: less code, a ready-made annotation, a starter. |

## Defaults decide many questions

The exam likes what Spring does when you say nothing. These come up again and again:

| Area | Default |
|---|---|
| Bean scope | `singleton`: one instance per container |
| Singleton beans | Created when the context starts, unless marked `@Lazy` |
| `@Autowired` | The dependency is required: with no candidate, the context fails to start. With several, Spring needs a `@Primary` bean, a qualifier or a matching name to choose. |
| `@Transactional` rollback | On `RuntimeException` and `Error`. A checked exception commits. |
| Transaction propagation | `REQUIRED`: join the current transaction or start one |
| A transactional test method | Rolls back when the test ends |
| `@SpringBootTest` | A mock web environment: no server is started |
| Actuator over HTTP (Spring Boot 2.5) | Only `health` is exposed |
| Authorization rules | Checked in the order they are declared; the first match decides |

The lessons give the default of every feature they teach. When a card asks for one, answer before you turn it.

## Think in proxies

Transactions, method security, caching and aspects all work the same way: Spring wraps the bean in a proxy, and the proxy adds the behaviour around the call. Three consequences answer a whole family of questions:

1. **Only calls that come through the proxy are intercepted.** A method that calls another method of its own object, through `this`, gets no transaction, no security check and no advice.
2. **Only what a proxy can override is intercepted.** A `private` method is never advised, and a class-based (CGLIB) proxy cannot override a `final` method or extend a `final` class.
3. **The annotation alone does nothing.** Something must switch the feature on (`@EnableTransactionManagement`, `@EnableGlobalMethodSecurity`, `@EnableAspectJAutoProxy`, or Spring Boot's auto-configuration), and the object must be a Spring bean.

## Read code the way Spring does

When a question shows code, do not skim it for the familiar parts. Check, in this order:

1. **Is it a bean at all?** A class without a stereotype annotation or a `@Bean` method is invisible to Spring, whatever other annotations it has.
2. **What is missing?** A missing `@Configuration`, `@EnableTransactionManagement`, `static` on a post-processor's `@Bean` method, or `@Transactional` on the method that is actually called from outside is often the point of the question.
3. **Which one wins?** Two beans of one type, two property sources with the same key, two matchers that fit a request: the question is about the rule that chooses.
4. **When does it run?** Constructor, then injection, then `@PostConstruct`. An injected field is still `null` inside the constructor.

## Eliminate, then choose

1. Strike every option that contains a false detail. Usually two go at once.
2. Between the remaining two, look for the word that makes one of them too broad: "always", "only", "must", "cannot". Spring has few absolutes, so such a statement needs to be exactly right.
3. If both still seem right, reread the question line. "By default" and "in a test" change the answer.

An option is not wrong because the class is unfamiliar, and not right because it uses more annotations.

## Multiple-response questions

A question that asks for two or three answers says so. You get the mark only when all of them are right, so treat each option as its own true-or-false statement. Do not look for a pair that "belongs together".

## Time

130 minutes for 60 questions is a little over two minutes each, and the exam guide says that already includes extra time for candidates whose first language is not English. Most questions take under a minute; the ones with code take longer.

- Answer every question on the first pass, also when you are unsure, and mark it for review. An unanswered question earns nothing.
- Do not spend more than three minutes on any question on the first pass.
- Use the time left for the marked questions only. Change an answer when you find a detail you missed, not because of doubt.
