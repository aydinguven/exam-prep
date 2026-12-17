---
id: how-to-study
title: How to study
---

The Spring Professional Develop exam (2V0-72.22) is 60 questions in 130 minutes. It is not hands-on: you write no code. Most questions ask what Spring does. Which annotation or interface is for what, what a default is, what a short piece of configuration results in, which statement about a feature is true. This course is built around that.

## The loop for every topic

1. **Read the lesson.** It explains the mechanism in plain words, shows the code you must be able to read, and lists the traps and the phrases the exam uses.
2. **Answer the topic's practice questions.** After each answer the app shows why every option is right or wrong. Read the reasons for the wrong options too, also when you were right: many questions are decided by knowing why three plausible statements are false.
3. **Review the speed cards** that are due. They hold what has to be instant: a default, the annotation for a need, the difference between two things that get confused.
4. **Come back to what you got wrong.** A new practice set starts with the questions you have not seen and the ones you missed. Readiness counts a question only when your latest answer to it was right.

The study plan lays these steps out day by day once you set an exam date in Settings.

## Which Spring versions

The exam guide names the documentation its questions are written from: **Spring Framework 5.3, Spring Boot 2.5 and Spring Data 2021.0**. Spring Boot 2.5 brings Spring Security 5.5. The lessons and questions here follow those versions, so you will see `javax.*` packages, `WebSecurityConfigurerAdapter` and `@EnableGlobalMethodSecurity`.

You may work with Spring Framework 6 and Spring Boot 3 every day. Where they changed something, a lesson says so in a line that starts with **Newer versions:**. Read those lines as a warning about your habits, not as exam material. Check the current [exam guide](https://docs.broadcom.com/doc/vmw-spring-professional-develop-exam-guide) before you book: if its list of references has moved on, the newer documentation is right and this course is behind.

## What readiness means

The readiness figure on the dashboard is the share of practice questions you answered right at the last try, plus a small part for lessons read, weighted per section: 30% Spring Core, 15% data management, 10% Spring MVC, 15% testing, 10% security, 20% Spring Boot. The exam guide gives no weights. These are this app's own, set from the number of objectives in each section, so treat them as a rough guide to where the questions are. Readiness tells you where practice is still open. It is not a predicted exam score.

Sit the mock exam once, near the end, in one piece and without notes. A second sitting mostly measures how well you remember those 60 questions.

## Do not memorise answers

The questions here are written for this course from the Spring documentation. They are not exam questions, and collections that claim to be real exam questions break the exam's rules and are often wrong. What carries over to the exam is the mechanism: once you know that Spring adds behaviour with a proxy, you can answer a dozen different questions about transactions, security and aspects.

When you get a question wrong, write down the rule in one line ("a call through `this` skips the proxy"; "a checked exception commits unless `rollbackFor` names it"; "`@MockBean` replaces the bean in the context"). Those lines are your revision sheet for the last two days.

## Run the code

Reading is not enough for this exam, although the exam itself is reading. Keep a small Spring Boot project open while you study, and try what a lesson claims: remove an annotation and see what fails, start the application with `--debug` and read the conditions report, call a `@Transactional` method from inside its own class and look for the transaction. Ten minutes of that fixes a fact better than rereading it. [start.spring.io](https://start.spring.io/) creates a project in a minute; choose a current version and keep the version notes above in mind.

## What the course covers and what it does not

The competencies follow the exam guide's six sections and 19 objectives, split into 17 topics. The guide is two pages of objectives; read it once at the start and once before the exam, and tick off what you can explain to someone else.

The course teaches what the objectives name. It does not cover Spring Cloud, reactive programming with WebFlux, Spring Batch, messaging or Kotlin, which the objectives do not mention.

The content has had no second review. When a lesson and the Spring documentation disagree, the documentation is right.
