---
id: ml-services
title: "AWS managed AI services: Comprehend, Transcribe, Translate, Lex, Polly, Rekognition, Textract, Personalize"
domain: ml
competency: ml-services
order: 3
minutes: 16
---

## The idea

A managed AI service is a pre-trained model behind an API. You send data, you get a result, and you pay per use. No ML expertise, no training data, no servers. When the scenario says "no ML experience" or "LEAST development effort" and a service already does the task, that service is the answer.

Pick the service by what goes in and what must come out:

| Input | Output | Service |
|---|---|---|
| Text | Entities, key phrases, sentiment, PII, language, your own categories | Amazon Comprehend |
| Text in one language | The same text in another language | Amazon Translate |
| Audio with speech | Text (a transcript) | Amazon Transcribe |
| Text | Lifelike speech (audio) | Amazon Polly |
| A user's spoken or typed messages | A conversation that completes a task | Amazon Lex |
| Images or video | Objects, faces, unsafe content, text in a scene | Amazon Rekognition |
| Scanned documents, PDFs, forms | Text, form fields, tables, invoice and ID fields | Amazon Textract |
| User interactions with items | Personalized recommendations | Amazon Personalize |

Services chain well: Transcribe a call, Comprehend for sentiment, Translate the transcript, Polly to read a reply aloud.

## Language services

**Comprehend** is natural language processing (NLP) on text:

- Pre-trained insights: **entities** (people, places, organizations), **key phrases**, **sentiment** (positive, negative, neutral or mixed), **targeted sentiment** (sentiment toward each entity), dominant **language**, **syntax**.
- **PII detection**: finds personal data such as addresses and bank account numbers in English or Spanish text. Locating PII works in real time; **redacting** it needs an asynchronous batch job.
- **Custom classification** sorts documents into your own categories, and **custom entity recognition** finds your own terms. Comprehend trains these from your data with AutoML, so no ML skills are needed.
- Topic modeling, event detection and prompt safety classification are **no longer available to new customers**.
- Amazon Comprehend Medical is a separate service for clinical text (medical conditions, medications, protected health information).

**Translate** translates text in real time or as batch jobs on documents in Amazon S3. To control the result:

| Need | Feature |
|---|---|
| Brand or product names translated your way, or not at all | **Custom terminology** |
| Output that follows the style and word choices of your own example translations | **Parallel data** (Active Custom Translation) |
| Formal or informal tone | Formality setting |
| Hide profane words | Profanity masking |

## Speech and conversation

**Transcribe** turns speech into text, from files in S3 (batch) or live streams. Features the exam names: **speaker diarization** (who spoke when), **custom vocabulary** for product names and jargon, custom language models, automatic language identification, **PII redaction** in transcripts, and subtitles. **Transcribe Call Analytics** is built for contact centers: speaker sentiment, call categories, issue detection and post-call summaries. Amazon Transcribe Medical handles clinical speech in US English.

**Polly** is the opposite: text to lifelike speech. Voices come as generative, long-form, neural and standard. **SSML** (Speech Synthesis Markup Language) tags control pronunciation, volume and speaking rate; **lexicons** define how specific words are pronounced. You can cache and replay generated audio at no extra charge.

**Lex** builds chatbots and voice bots, combining automatic speech recognition with natural language understanding. A bot has **intents** (what the user wants, such as BookHotel), **sample utterances** (ways to say it), **slots** (details to collect, such as the date), and fulfillment, usually an AWS Lambda function. Lex now uses Amazon Bedrock models for generative features: assisted language understanding, generated sample utterances, and `AMAZON.QnAIntent`, which answers questions from an Amazon Bedrock knowledge base.

## Vision and documents

**Rekognition** analyzes images and video (stored or streaming): objects and scenes (labels), face detection, comparison and search in a face collection, **Face Liveness** to stop spoofing during identity checks, celebrity recognition, **unsafe content moderation**, personal protective equipment detection, and text in images. **Custom Labels** trains a model for your own objects, such as your logo or a machine part, typically from a few hundred images. People pathing was discontinued on October 31, 2025.

**Textract** extracts content from documents: printed and handwritten text, **forms** (key-value pairs), **tables**, layout, and **Queries** (ask "What is the policy number?"). Specialized APIs handle **invoices and receipts**, **identity documents** and mortgage loan packages. The newer Textract Insights adds generative AI (splitting document packets, extracting fields to your schema, redacting PII) and is available only in US East (N. Virginia) and US West (Oregon).

Three services read text; the exam tests which one:

| Need | Service |
|---|---|
| Text and structure from a scanned form, invoice or PDF | Textract |
| A few words in a photo or video frame: street signs, license plates, captions (up to 100 words per image) | Rekognition text detection |
| Meaning of text you already have: sentiment, entities, PII | Comprehend |

## Recommendations, search, and when nothing fits

**Personalize** generates recommendations from user interaction data (clicks, purchases), in real time or in batch: "recommended for you", "frequently bought together", personalized re-ranking, and user segments for marketing. It needs no ML expertise.

**Amazon Kendra** (intelligent enterprise search) is no longer open to new customers; AWS points to Amazon Bedrock Knowledge Bases instead.

When no managed service matches, because the task is specific to your business or your data, train a **custom model in Amazon SageMaker AI** (or with SageMaker Canvas, without code). For generating content, use foundation models in Amazon Bedrock.

## Exam traps

- **Polly for transcription, Transcribe for speech output.** Transcribe: speech to text. Polly: text to speech.
- **Comprehend on a scanned PDF.** Comprehend needs text. Run Textract first, then Comprehend.
- **Rekognition for invoices or forms.** It detects short text in scenes; it does not return form fields or tables.
- **Translate for sentiment, Comprehend for translation.** Each does one job.
- **Lex to answer from documents on its own.** Lex manages the conversation; answers from documents come from a connected knowledge base.
- **SageMaker AI when a managed service already fits.** Building a model costs more time and skill than calling an API.
- **Custom vocabulary vs custom terminology.** Custom vocabulary helps Transcribe recognize words; custom terminology controls how Translate translates them.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "customer reviews, positive or negative", "extract names and places" | Comprehend |
| "find and redact PII in text documents" | Comprehend PII redaction (batch job) |
| "subtitles", "call recordings to text", "who said what" | Transcribe |
| "read articles aloud", "lifelike voice" | Polly |
| "chatbot that books appointments", "intents and slots" | Lex |
| "detect inappropriate images", "verify a user's face" | Rekognition |
| "extract fields and tables from scanned forms or invoices" | Textract |
| "product recommendations from clickstream" | Personalize |
| "brand names must stay untranslated" | Translate custom terminology |
| "a model for our own proprietary prediction" | SageMaker AI |

## Read more

- [What is Amazon Comprehend?](https://docs.aws.amazon.com/comprehend/latest/dg/what-is.html)
- [Amazon Transcribe features](https://docs.aws.amazon.com/transcribe/latest/dg/feature-matrix.html)
- [Amazon Lex V2 core concepts](https://docs.aws.amazon.com/lexv2/latest/dg/how-it-works.html)
- [What is Amazon Rekognition?](https://docs.aws.amazon.com/rekognition/latest/dg/what-is.html)
- [What is Amazon Textract?](https://docs.aws.amazon.com/textract/latest/dg/what-is.html)
- [What is Amazon Personalize?](https://docs.aws.amazon.com/personalize/latest/dg/what-is-personalize.html)
