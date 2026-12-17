# Writing content for Spring Trainer

The course teaches with lessons, speed cards, practice questions and a mock exam made of questions. It has no lab: the exam is all questions.

| What | Where | Format |
|---|---|---|
| Lessons | `courses/spring/lessons/<competency-id>.md` | Markdown with frontmatter |
| Speed cards | `courses/spring/cards/<competency-id>.yaml` | YAML list |
| Practice questions | `courses/spring/questions/<competency-id>.yaml` | YAML list |
| Mock exam | `courses/spring/exams/exam-a.yaml` | YAML, the questions are inside the file |
| Guides | `courses/spring/guide/<id>.md` | Markdown with frontmatter |

Domains and competencies are in `course.json`. Every lesson, card and question names one competency.

## The reader

A Java developer with six to twelve months of Spring, who sits the Spring Professional Develop exam (2V0-72.22) within a month or two. Reads Java without help and has built at least one Spring Boot application, but learned most of it from examples: knows that `@Transactional` works, not why it sometimes does not. The exam does not ask for code to be written. It asks what Spring does: which annotation or interface is for what, what a default is, what a piece of configuration results in, which statement about a feature is true. Answers turn on precise facts (the default scope, which exceptions roll a transaction back, what a self-invocation does to a proxy). Teach the mechanism first, in plain words, then the facts the exam picks from it and what each is confused with.

## Which versions

The exam guide names its references: **Spring Framework 5.3, Spring Boot 2.5 and Spring Data 2021.0 (Spring Data JPA 2.5)**. It lists Spring Security without a version of its own; Spring Boot 2.5 brings **Spring Security 5.5**. Teach and ask those versions. Class names, annotations, defaults and property names must be the ones of those versions (`javax.*` packages, `WebSecurityConfigurerAdapter`, `@EnableGlobalMethodSecurity`, `antMatchers`, `spring.factories` for auto-configuration, `@MockBean`).

Where Spring Framework 6 or Spring Boot 3 changed something a reader will meet at work, say so once, in one line that starts with `**Newer versions:**`, and only when you have confirmed it in the current documentation. A question never depends on such a difference unless its stem names the version.

## Sources

The exam guide and the Spring reference documentation and Javadoc on `docs.spring.io`, in the versions above:

| Topic | Address |
|---|---|
| Framework: core, data access, testing, web, integration | `https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/core.html` (and `data-access.html`, `testing.html`, `web.html`, `integration.html`) |
| Framework Javadoc | `https://docs.spring.io/spring-framework/docs/5.3.x/javadoc-api/` |
| Spring Boot | `https://docs.spring.io/spring-boot/docs/2.5.x/reference/html/` (`using.html`, `features.html`, `actuator.html`, `application-properties.html`, `howto.html`, `deployment.html`, `build-tool-plugins.html`) |
| Spring Boot Javadoc | `https://docs.spring.io/spring-boot/docs/2.5.x/api/` |
| Spring Security | `https://docs.spring.io/spring-security/site/docs/5.5.x/reference/html5/` |
| Spring Data JPA | `https://docs.spring.io/spring-data/jpa/docs/2.5.x/reference/html/` |

Check every fact against that documentation before writing it down: a default, an order, the name of an attribute, what an annotation does without its optional attributes. Leave a statement out when you cannot confirm it. Every link must open, and a link with a `#fragment` must name an anchor that exists on that page. Write every question yourself. Never copy or paraphrase questions from the real exam, from exam dumps or from commercial practice tests.

## Lessons

Frontmatter: `id` (the competency id, same as the file name), `title`, `domain`, `competency`, `order` (position inside the domain, from 1), `minutes` (reading time).

Sections, in this order:

1. `## The idea`: the problem this topic solves and the mental model, in plain words.
2. Two to five topic sections. Prefer comparison tables ("which one when") over prose lists.
3. `## Exam traps`: the wrong answers that look right, each with the reason it is wrong.
4. `## How the exam asks it`: a table of phrase in the question and what it points to.
5. `## Read more`: three to six links to `https://docs.spring.io/` pages, as markdown links.

900 to 1400 words of text. Code is part of this exam, so show it: short Java snippets (and `application.properties` lines) in fenced blocks marked `java` or `properties`, each no longer than about 15 lines and each there to show one thing. No complete classes with imports, no XML configuration beyond naming that it exists.

## Speed cards

```yaml
- id: data-tx-c01
  competency: data-tx
  front: Which exceptions roll a `@Transactional` method back by default?
  back: |
    **Unchecked ones**: `RuntimeException` and `Error`. A checked exception commits, unless `rollbackFor` names it.
```

`id` is `<competency>-cNN`. The front is one question or requirement; the back is the answer in one to three lines (markdown). A card tests one fact or one decision that should take under 30 seconds: a default, the annotation for a need, the difference between two things that get confused. 8 to 10 cards per competency.

## Questions

```yaml
- id: data-tx-q01
  competency: data-tx
  difficulty: 2
  stem: |
    A service class has two public methods. `placeOrder()` has no transaction annotation and calls
    `this.saveOrder()`, which is annotated with `@Transactional`. A controller calls `placeOrder()`
    on the service bean. The application uses Spring's default proxy-based transaction support.

    What happens when `saveOrder()` runs?
  options:
    - text: It runs without a transaction, because the call does not go through the proxy.
      correct: true
      why: The proxy only sees calls that come from outside the object. A call through `this` reaches the target directly, so no transaction advice runs.
    - text: It runs in a new transaction, because `@Transactional` is on the method that is executed.
      why: The annotation alone does nothing. The transaction is started by the proxy, and this call never passes it.
    - text: It fails at startup, because a transactional method may not be called from a method without a transaction.
      why: Spring does not check who calls a method. The context starts and the call simply is not advised.
    - text: It joins a transaction that Spring opens for `placeOrder()`, because the class contains a transactional method.
      why: Only methods that are annotated themselves, or whose class is annotated, are transactional. `placeOrder()` is neither.
  explain: |
    Proxy-based advice applies only to calls that enter through the proxy. A method that calls another method of the same object bypasses it.
  docs:
    - label: Understanding the Spring Framework's declarative transaction implementation
      url: https://docs.spring.io/spring-framework/docs/5.3.x/reference/html/data-access.html#tx-decl-explained
```

- `id`: `<competency>-qNN` for practice questions, `xa-NN` in mock exam A.
- `difficulty`: 1 a fact, 2 a normal question, 3 a question where two options are close or code must be read with care. Most questions are 2.
- `stem`: markdown. Either a short situation (one to four sentences, or a snippet of at most 12 lines in a fenced `java` or `properties` block) followed by one question on its own line, or a direct question ("Which statement about X is true?", "Which two ..."). The exam uses both forms; use the direct form for no more than half of a file. Do not write "(Choose two.)": the app adds it from the number of correct options.
- `options`: exactly 4 with 1 correct (multiple choice), or 5 with 2 correct, or 6 with 3 correct (multiple response). About one question in four is multiple response, most of those with two correct options. Every option has `text` and `why`; the correct ones also have `correct: true`. `why` says why this option is right or wrong, in one or two sentences.
- Wrong options must be things a half-prepared candidate would pick: real annotations, real classes and real behaviour that belong to a neighbouring feature or to the wrong default. No joke options, no invented annotations or properties, no "all of the above".
- Put the correct option in a different position from question to question. Options have about the same length; the correct one must not stand out by being the longest.
- `explain`: one to three sentences with the rule to remember.
- `docs`: optional, one or two links to `https://docs.spring.io/`.
- One question tests one decision. Do not ask the same decision twice in a file with other names.
- Use inline code (backticks) for annotations, class names, methods and property names, also inside options.
- YAML: write `stem` and `explain` as block scalars (`|`). Put any `text` or `why` that contains `: `, ` #`, or starts with a quote, `[`, `{`, `*`, `&`, `!`, `%`, `@` or a backtick in double quotes (and then write a double quote inside it as `\"`).

10 practice questions per competency.

## Mock exam

`exams/exam-a.yaml`:

```yaml
id: exam-a
title: Mock exam A
minutes: 130
questions:
  - id: xa-01
    competency: data-tx
    ...
```

60 questions like the real exam, in mixed order, with the sections in this course's proportions: 18 `core`, 9 `data`, 6 `mvc`, 9 `test`, 6 `sec`, 12 `boot`. Every competency appears at least twice. No question repeats a decision that a practice question already asks with the same deciding detail.

## Style

Plain, direct English. Sentence-case headings. No em dashes. No filler. Write annotations and class names exactly as in the code (`@Transactional`, `JdbcTemplate`), in backticks. Spell out an abbreviation on first use (aspect-oriented programming (AOP)).

## Checks

```bash
npm run validate -- spring
```

```bash
npm run review -- spring
```
