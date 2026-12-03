# Session 7 notes

## Planned
- Recap of session 6: Pub/Sub and App Engine.
- Where today fits: Dataflow in the speed layer, reading ocean events from Kafka and air events from Pub/Sub.
- The ops question: where is my container now?
- What is Apache?
- What is Apache Beam?
- What is Dataflow?
- Today's pipeline, step by step.
- Two clocks: event time and processing time.
- Counting in windows.
- Beam and Spark: how they differ.
- Workshop: one pipeline for air and ocean, on Dataflow.

## What we covered

### The rest of the course
- This week finishes the theory: Pub/Sub and App Engine on Monday, Dataflow today, Spark on Dataproc and Databricks on Thursday and Friday. Next week is practical.
- Wednesday 9 December is production readiness (a CI pipeline, getting your platform into production) and the project lab. Thursday 10 December brings the evolution brief: your customer base and its needs grow, as they would after a funding round. Your current architecture has to be built; the redesign doesn't.
- Write down each decision you make, and why, as you go. It goes into your report.
- Don't put everything from the workshops into your architecture. A design with Kafka and Pub/Sub, Dataflow and Dataproc all at once is over-architected: a board will ask who has time to build it and who pays for it. Pick what your customer needs.
- No session on Monday 7 December.
- The report is at most 4 pages. What counts is your decisions and your architecture diagrams, not the grammar. If you use AI to write it, make it readable and make it yours.
- At the board, expect what-if questions, such as "your volume goes up ten times: what do you do?". Think it through out loud; if you don't know, say so. Your peers ask questions too, because challenging ideas is part of the job. The details are in [project/marking.md](../../project/marking.md).

### What a data pipeline looks like
Most pipelines follow the same pattern:

- **Collection.** Files and events arrive through APIs, email, SFTP or integrations. Kafka and Pub/Sub sit here.
- **Containment.** Everything lands first in a containment bucket, where a malware scan checks it. You can't trust everything that's sent to you. If a file fails, an alert goes to a security admin. Usually the cause is a corrupted file, not an attack.
- **Raw.** Files that pass go into the raw bucket. You never change or delete these originals.
- **Labelling.** Label what you know about the data before you open it: where it came from, which customer, which dataset. In object storage the path is the label, for example one prefix per company ID. That separation matters: under GDPR, and under many customer contracts, a customer can ask you to delete all their data, which is painful if it's mixed in one place.
- **Extraction and validation.** One pipeline per dataset or kind of source. A customer data pipeline might extract, then have a person check it, then validate automatically. An ocean pipeline with cleaner data might validate first and run anomaly detection against a reference database: a rate that looks fine inside its own file can be wrong against the market.
- **Import.** Into a database, then the warehouse, then to your customers.

Keep a person in the loop where judgement matters. It's good practice, and if an AI agent can do the whole job, so can your competitors.

### Validation and data contracts
- A data contract defines what the data looks like going in and coming out, so that whatever arrives ends up in your schema. It's hard to keep up to date. dbt, next week, helps with this.
- Do at least two kinds of check. **Data type checks** are quick: the right columns, the right types and date formats, and codes that match your company's standard lists (port codes, equipment types, container sizes). **Data checks** go from nothing to very extensive. That's where the money goes, because it's hard to know when you've done enough.
- Some data is black and white: a booking has happened. A market price is an estimate from the data you have, and you have to justify its accuracy. That makes it hard to argue for, say, two engineers spending a quarter on better anomaly detection.
- For checks in Python, look at Polars: like pandas, but faster and much lighter on memory.

### Recap: Pub/Sub and App Engine
- Pub/Sub on App Engine is the most common and cheapest way into a pipeline. Kafka costs too much for most companies unless they really stream. Shyam has only ever chosen Pub/Sub in production, because it was cheaper.
- Pub/Sub delivers first. Every subscriber gets its own copy, so you deduplicate. Define what a duplicate is once and use that definition everywhere, or different parts of the company count different things.

### Where today fits
- Dataflow is the middle of the speed layer: it reads ocean events from Kafka and air events from Pub/Sub, and writes the raw archive, `live_events` and `departures_by_port`.
- Keep the archive and the tables after the workshop. Scale down and drain, but don't delete: you need them tomorrow.
- The question running through today is the ops question, "where is my container now?", answered from one table across air and ocean.

### Apache, Beam and Dataflow
- Apache projects are open source and free to use, and every cloud provider runs them for you. Spark and Kafka are the best known, and Airflow is common too. Worth having on your CV.
- **Beam** is a recipe: you write the steps, then run them. Today you run it on your laptop first, then on Dataflow. It also runs on other runners, such as Spark.
- **Dataflow** takes your Beam pipeline, runs it as a job, starts the workers underneath and scales them as needed. It's serverless and cheap to start with. Beam keeps each step visible, which makes the pattern above easy to see before tools automate it for you.

### Today's pipeline
Read, keep a raw copy in the archive, parse (dropping bad and unwanted data), deduplicate, order by event time, and write. Beam writes it; Dataflow runs it.

Think before you throw data away. Most companies drop what they don't need. If you can keep it somewhere cheap and labelled, your data scientists can look for new datasets in it later. Shyam's own company keeps only about 30% of what it receives, and spent a whole workshop that day on how to keep more.

### Two clocks, and windows
- Event time is when something happened; processing time is when you heard about it. Your pipeline has to handle both.
- Late data is normal. A ship at sea may have no signal, so its events arrive later. One way to handle it, used at Shyam's company: predict when the ship will arrive from the schedule, show the prediction, and replace it with the actual time when the event comes in.
- You can also cover gaps in the UI. A customer cares about departure and arrival, not every event in between, and an expected time ("out for delivery") is often enough.
- Counting in 5-minute windows is the other half. Late events make it harder. Filling gaps in time series is the more common problem in industry.

### Beam and Spark
- Beam is a way of writing a pipeline; Spark is an engine that runs on a cluster. Spark is far more widely used, because most companies have batch work, and batch is enough for anything slower than about five minutes.
- DataFrames and SQL in Spark are the core ideas to learn, and you'll use both tomorrow.

### Workshop
Wake your cluster (it takes a few minutes), open Kafka to the VPC, set up the Beam environment, fix and test the pipeline on a file, then launch it on Dataflow and watch the tables fill. The workshop is long rather than hard, mostly waiting for things to start; the steps have timings so you know when to get a coffee. Drain the job and scale back to zero at the end, and keep the archive and the tables. The steps are in [workshop.md](workshop.md).

## Corrections to the recording
- **Apache is a foundation, not a framework.** The Apache Software Foundation is a non-profit that looks after hundreds of open-source projects. Beam, Spark, Kafka and Airflow are separate projects under it.
- **Airflow is a scheduler, and it's free.** Apache Airflow orchestrates workflows: it runs tasks in order, on a schedule, and retries the ones that fail. It doesn't pick your sources and destinations or define a data contract for you; tools like Fivetran or Airbyte do that, and Fivetran is the expensive one. Airflow itself is open source. Running it costs money: on Google Cloud it's Cloud Composer.
- **Beam is batch and stream, not mainly stream.** The name is Batch plus strEAM: the same pipeline reads a file or a live stream, as you do in the workshop. Spark is mainly batch, but it streams too (Structured Streaming).
- **Spark is tomorrow, not today.** Today's checks use Beam. Spark comes in session 8.
- **A streaming Dataflow job doesn't stop by itself.** A batch job stops when its input is done. A streaming job like today's keeps running, and you keep paying, until you drain or cancel it. That's why the teardown drains the job.
- **Pub/Sub is in the speed layer, not the slow layer.** As the session 6 notes say, Kafka (ocean) and Pub/Sub (air) both sit in the Lambda architecture's speed layer. The slow layer is the batch layer: files in Cloud Storage, processed by Dataproc into BigQuery.
- **Publish and subscribe is a pattern, and Pub/Sub is a product.** The pattern is old and works between any applications. Google Cloud Pub/Sub is Google's managed service for it. AWS has SNS and SQS, and Azure has Service Bus.
- **The board is 15 minutes each:** 10 minutes to present, then 5 minutes of questions.

## Questions from the room
- **When we validate data, do we follow ACID, or just cross-check?** It depends on how accurate the data has to be. At the very least, check data types against your schema and your standard lists, then add data checks as far as the data justifies. ACID is something else: it describes how a database keeps transactions safe (atomic, consistent, isolated, durable), not how you check incoming data.
- **Has Pub/Sub been around a long time?** The publish-and-subscribe pattern has: it's a general way of sending messages to a topic that subscribers read. Google's Pub/Sub is one service built on it, and every cloud has its own.
