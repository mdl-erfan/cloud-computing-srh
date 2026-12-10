# Session 9 notes

## Planned
- Recap of session 8: Spark on Dataproc.
- Where today fits: a copy of the same data in a lakehouse.
- What is Databricks?
- Warehouse, lake, lakehouse.
- Delta: files plus a log.
- Bronze, silver, gold, and the other staging patterns: zones, dbt layers and marts, Data Vault, Kimball.
- Will this shipment be delayed? A first model, against a baseline.
- BigQuery or Databricks?
- End of week 3: what you should have.
- Workshop: your freight data in a lakehouse.

## What we covered

### Next week, and the board
- Today is the last theory session. Wednesday 9 December covers the operational side: CI/CD pipelines, monitoring and cost. In most companies that's already set up and you plug into it, but you need to know how it's used. There's no session on Monday 7 December.
- Next week is practical: work on your architecture and your report in class, and debate your choices with Shyam and with each other. Come with questions. If there's time, a 20 to 30 minute look at dbt.
- Reports are due on Sunday 13 December, so Shyam can read them before the board. The board is on Monday 14 or Wednesday 16 December, depending on your group.
- At the board, keep the slides few. Shyam's favourite is three: the assumptions you made, your architecture diagram, and the pros and cons of your choice. Then your redesign. Show where you started, what you decided because of the brief, and why.
- Have hands-on examples ready. Employers care about what you've actually built.

### Recap: Spark on Dataproc
- The driver splits the work across executors, and Spark scales by adding more of them. It's stable and good for big batch jobs.
- Grouping and joining move data between machines (the shuffle), and that's where the cost goes. The less efficient the query, the more it costs.
- By now you should have decided between the two paths, Dataproc or Dataflow. If you haven't, do it this weekend.

### What is Databricks?
- There are two big data platforms: Databricks and Snowflake. Almost everything today applies to Snowflake too. Most companies are on one of them, or run their own database.
- Databricks was founded by the people who created Spark. It's one place for notebooks, Spark, SQL and machine learning, on any of the big clouds. It has ready-made models, and you can train your own. Machine learning used to need specialist engineers and expensive compute; now a data scientist can run a notebook and the platform handles the rest.
- **It's expensive.** Use it when data is what sets your company apart. An oil company sells oil, not data, so it doesn't need Databricks or Snowflake. Besides the cloud itself, a platform like this is often a company's biggest IT cost.

### Warehouse, lake, lakehouse
- **Warehouse:** BigQuery. SQL and compute in one place, and you pay per query.
- **Lake:** cheap storage for your raw data. It still needs setting up: partition it well, so your data scientists can find their way around it later.
- **Lakehouse:** light table rules on top of the files in your lake. It's cheap, and it gives you tables without a warehouse.
- In practice it isn't free to run. Someone has to manage the partitioning, and many companies end up with just a warehouse because it's easier.

### Delta: files plus a log
- A Delta table is Parquet files plus a log that records every version. The log is what makes time travel possible.
- Back up the log. If it's corrupted, you no longer know which files make up the table, or which version or columns you have.

### Bronze, silver, gold
- Raw data as it arrived, never touched. Bronze: the raw data in a form you can explore, for example one folder per dataset, which is good for research. Silver: type checks and deduplication, the clean data used for machine learning. Gold: reports.
- The better these layers are built, the more easily the business gets its own reports. Every business needs reporting to know whether its bets are moving revenue. With a good grasp of the layers and help from AI, one person can now do work that used to need a team.

### Other staging patterns
- **Zones:** landing, raw, curated. The same idea under older names. It suits companies whose analysts build their own reports in BI tools such as Power BI or Tableau, straight from the curated (silver) layer.
- **dbt layers:** staging, intermediate, marts. dbt is quickly becoming a standard for building data pipelines in SQL, and few people know it well, so it's worth learning. It does for data pipelines what Terraform did for infrastructure.
- **Marts:** tables shaped for one team or one application, which is narrower than gold. Gold serves executive reports that many people read.
- **Data Vault:** keep everything, with its full history. You'll see it where the law requires it: in Germany and across Europe, companies keep many records for about seven years. Shyam's advice holds for any pattern: storage is cheap, so store every piece of data and partition it later.
- **Kimball:** one fact table at a fixed grain, with the dimensions around it. It solves a real problem: in a silver layer, each team aggregates and deduplicates the same shipment in its own way, until they hold different versions of the same row. Kimball is hard to build and to keep up as the business changes. Shyam has seen a move from medallion to Kimball cost about $500,000 and get nowhere, because the business units couldn't agree on what they needed.
- Most companies use medallion, Kimball, or a mix of the two. Databricks and Snowflake support all of them.
- **In your architecture, choose one of these patterns and say why.** The choice comes down to flexibility more than cost. Medallion lets a young company grow and change. Kimball pays off once the business is stable and its teams agree on what they need.
- If you get the chance to work on a data migration from one pattern to another, take it: few people get that experience.

### BigQuery or Databricks?
- BigQuery is hands-off and suits analysts. Databricks suits engineers and data scientists. You can run both, but it's expensive. Shyam's company runs Snowflake and BigQuery, and he recommends picking one.
- BigQuery charges for the data each query scans. Databricks charges for compute, on top of a platform fee.
- **Expect this question at the board:** what would you do if your company needed to start researching its data, and does your architecture allow for it? Choosing BigQuery is fine; don't add Databricks unless you need it. But a company that wants to grow fast needs data scientists to find new datasets in its own data, because you can't always buy them.

### End of week 3
By tonight you should have both versions running, Lambda and Kappa, with the comparison written up, and the lakehouse version from today. If you're ahead, retire the one you won't keep.

### Workshop
Export your data from Cloud Shell, upload it to Databricks, build bronze and then silver, compare gold with this week's tables, and train a first model against the baseline. The steps are in [workshop.md](workshop.md).

## Corrections to the recording
- **Spark isn't slow,** as in the session 8 notes. The time goes on starting the cluster and on the shuffle.
- **Delta Lake isn't based on Apache Iceberg.** They're two separate open table formats that do the same job: Delta comes from Databricks, Iceberg from Netflix and now Apache. AWS supports Iceberg, and Databricks and Snowflake read both.
- **Delta's log is called the transaction log** (`_delta_log`). Manifests are Iceberg's term.
- **Kimball came first.** Ralph Kimball's dimensional modelling dates from the 1990s; medallion is Databricks' name from around 2020. They aren't rivals: many teams build a Kimball star schema as their gold layer.
- **dbt isn't new, and it isn't Dataflow.** dbt Labs started it in 2016, and dbt Core is open source. It doesn't move or stream data: it runs SQL inside your warehouse, in the right order, and tests the results. It works with BigQuery, Snowflake and Databricks alike.
- **Databricks charges in DBUs** (Databricks Units) for its platform, on top of the cloud machines it runs on. Credits are Snowflake's unit.
- **The evolution brief comes on Thursday 10 December,** in session 11, not Wednesday. Wednesday is production readiness and the project lab.

## Questions from the room
- **What happens at the exam, and do we practise in class?** The report and your architecture work happen in class next week. The presentation is only at the board, on Monday 14 or Wednesday 16 December depending on your group. If you come to the sessions next week, you'll be well prepared.
- **Do we have to redesign on the spot?** No. You get the evolution brief in class on Thursday 10 December, then have time to design your response and write it up in your report.
- **Does Databricks come with ready-made models?** Both: there are ready-made models, and you can train your own on whatever compute you choose.
- **Do companies choose a staging pattern on cost?** Cost and flexibility, and flexibility matters more.
- **What does the Strimzi cluster do, if Kafka already has its own tools?** Strimzi is an operator: it runs Kafka on Kubernetes for you. You describe the cluster and its topics in YAML (`kafka-cluster.yaml`, `topic-ocean-events.yaml` in session 5), and Strimzi creates the brokers, storage and topics, then keeps them running through restarts and upgrades. Kafka itself doesn't know about Kubernetes; without Strimzi you'd write and maintain all of that yourself.
