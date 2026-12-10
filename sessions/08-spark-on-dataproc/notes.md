# Session 8 notes

## Planned
- Before we start: today's traffic (workshop step 0).
- Recap of session 7: Dataflow.
- Where today fits: the batch layer, and its rival.
- The exec question: which carriers were on time this month?
- Spark: split, work, combine.
- Spark plans first, and the shuffle is the cost.
- What is Dataproc?
- Dataproc or Dataflow?
- Workshop: one table, two ways.

## What we covered

### Recap: Dataflow
- A pipeline is a recipe: you define the steps, clean the data, remove duplicates, and write it out.
- Always count by when something happened, not when it arrived. Windows are one way to count a stream; most teams use event time on a time series.
- Yesterday was the ops side: data at most about 5 minutes old.

### The exec question
- Today is the other side: monthly and business reports for the people at the top. "Which carriers were on time this month?"
- That answer can be hours old. It has to be complete and right, and aggregated.
- At the end of the workshop you compare two ways of building it, and decide which you'd use for your launch customer, and why.

### Spark: driver and executors
- The driver plans the work and hands out partitions of the data to executors, which each work on their own part. You control the size of the partitions and of the machines; Dataproc takes care of much of the rest.
- That's how Spark scales out across machines: more executors, more data processed at once.
- Starting a cluster and planning a job takes time, but Spark gets the job done. Companies trust it: good logging, and plenty of open-source tools to monitor it. Like a Volkswagen Golf: not the fastest, but it works.
- Spark plans first and is lazy: nothing runs until you ask for a result. You'll see the plan in the workshop.
- Spark's DataFrame API is close to pandas, and you can run pandas code on Spark too.

### What is Dataproc?
- Dataproc runs Spark clusters for you. You size the cluster, run the job, and stop it. Stop it today: a cluster costs money every minute it's up.
- On AWS the same thing is EMR (Elastic MapReduce).
- It's for heavy processing: big batch jobs, complicated mappings, or running models over a lot of data.
- Most shipping companies can manage with Beam, or a Python script with pandas. Dataproc is for when you need much more.

### Dataproc or Dataflow?
- **Dataproc:** big batch jobs, and Spark code. Spark is very widely used, so code written in Spark moves easily to another cloud or platform. You look after the cluster: how big it is, and when it stops. There's no formula for the size: test with your data, watch the monitoring, and adjust.
- **Dataflow:** easier to run. There's no cluster to look after; it's serverless.

### Streaming and batch, side by side
Shyam drew both on the whiteboard, using bookings: a container's gate in at Hamburg, the voyage, and gate out at Oslo.

- **Streaming (ops report).** Each event is small, about 10 KB. Files land in object storage, Pub/Sub passes them on, and a Dataflow pipeline labels and validates them and writes them to the database.
- **Batch (exec report), option 1: from the raw files.** Every event for every container and carrier, kept for months (January to November, say), is a lot of data. No Pub/Sub is needed, because it's all there already. A Spark job on Dataproc still labels and validates, then aggregates, and writes to the database. The driver might hand each month to its own executor.
- **Batch, option 2: from the ops data.** If the streaming side has already labelled, validated and deduplicated, a scheduled job only needs to aggregate what's there. Shyam's company keeps data to the minute and aggregates it every 4 hours for its exec reports.
- **Most companies combine the two.** Option 2 for the regular reports, and the raw files for anything the ops data doesn't keep. For example, if someone later wants which ship carried each shipment, go back to the raw files. Data scientists can then work out how to bring it into the pipeline for good.
- In general it's a fast pipeline and a slow one. Databricks and Snowflake can now do both in one platform (tomorrow), but only the most technical companies run that. Most, especially in shipping, have a streaming pipeline, a batch pipeline, or both.
- Make sure your validation scales along with your aggregation. If it doesn't, the numbers in your reports won't match. You'll see this in the workshop.

### Workshop
Start today's traffic before the lecture (step 0). Then stop the feeds, drain the live job, create the cluster, read what Spark found in the archive, write the reliability query, and build the table twice: a Spark batch job over the raw archive (Lambda) and a replay of the Kafka log (Kappa). Compare the two tables and write up which you'd keep. Most of the workshop is waiting for things to start and stop. Delete the cluster before you leave. The steps are in [workshop.md](workshop.md).

## Corrections to the recording
- **Dataflow scales out too.** It adds and removes workers as the work needs, and handles data far beyond 1,000 files or 50 MB a day: it's built for very large batch and stream jobs. Choose between Dataflow and Dataproc on how you want to write the code (Beam or Spark) and whether you want to look after a cluster, not on size.
- **Spark isn't slow, and Beam isn't the only fast option.** The time goes on starting a cluster and planning the job. Spark also streams (Structured Streaming), and Dataflow needs a few minutes to start its workers too.
- **A Dataproc cluster is the size you choose.** It isn't always massive: today's is one machine.
- **The checkpoint is `docs/lambda-vs-kappa.md`.** Fill in the comparison table, choose a path and say why. You can also record the decision as an ADR.
- **Hadoop is mostly replaced, but parts of it are still underneath.** MapReduce, Hadoop's original engine, has been replaced by Spark. HDFS, its file system on the cluster's own disks, has been replaced by object storage (Cloud Storage, S3), with table formats such as Delta Lake on top: that's the lakehouse, tomorrow. Older companies still run Hadoop clusters, but new platforms rarely start on one. Parts of Hadoop still run inside the tools: Dataproc runs Spark on YARN, Hadoop's scheduler, and Spark reads `gs://` paths through Hadoop's file system connector.

## Questions from the room
- **Can you show Dataproc and Dataflow in a simple architecture?** See "Streaming and batch, side by side" above: streaming events through Pub/Sub and Dataflow for the ops report, and a Spark job on Dataproc over the raw files, or over the ops data, for the exec report.
- **Do companies use both Dataflow and Dataproc?** Not always those two products, but nearly always both kinds of pipeline: a fast streaming one and a slower batch one. Dataflow and Dataproc are Google's versions.
- **Could the aggregation reuse what the Dataflow pipeline already produced, instead of a separate pipeline?** Yes. That's option 2: a scheduled job aggregates the ops data. Most companies do exactly that, and go back to the raw files only for what the ops data doesn't keep.
- **Is Hadoop outdated?** Mostly, yes: see the correction above.
