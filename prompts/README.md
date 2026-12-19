# AI Assistant Usage

This document records the key prompts used with an AI assistant during the project, together with how each output was reviewed, verified or corrected. Routine requests (status checks, git operations) are omitted.

## 1. Checkpoint verification

> Compare my fork with the session 8 checkpoint in the course repository and confirm that every required deliverable is present and correct.

**Review:** Each step was executed manually in Cloud Shell and Databricks. When `export.sh` failed with `gs://-raw not found`, the cause was traced to an unset project variable and corrected.

## 2. Silver layer: schema_version 2 handling

> Implement the silver transformation so that schema_version 2 events are retained rather than dropped. These events rename `event_time` to `occurred_at` and `carrier` to `carrier_code`. Deduplicate by `event_id`, and provide a method to verify that no valid events are lost between bronze and silver.

**Review:** The transformation was executed and the counts verified independently: 5,357 bronze events reduced to 5,354 silver events, matching the number of distinct events. The gold table was confirmed to restore the three missing HRZ and ORS arrivals identified in session 8.

## 3. Validating the freshness claim

> The claim is that Pub/Sub alone meets a 60-second freshness target. What is this based on? Provide a method to measure end-to-end latency from Pub/Sub to BigQuery on this platform.

**Review:** The claim was not accepted from documentation alone. A test with 5 events measured **3 s on average and 4 s at worst**. This measured result replaced the assumption in the ADR and the report.

## 4. Budget requirement update

> The launch-customer budget in the course repository has changed from $30 to $100 per month. Identify every document in my fork that relies on the previous figure, and update each statement whose conclusion changes, not only the number.

**Review:** The change was identified independently in `project/shippers.md`, as the assistant was still working from the old $30 figure. The lecturer's rule was then applied: the redesign budget is half the launch budget per shipper ($50, or $1,250 in total). This corrected the assistant's first result of $100 per shipper.

## 5. Multi-tenancy design

> For 25 shippers on a single BigQuery platform, compare shared tables with row-level security, one dataset per shipper, and a hybrid approach. Assess each option on isolation, deletion within 30 days, the cross-shipper benchmark and operating cost.

**Review:** The assistant recommended shared tables. A hybrid approach was chosen instead: shared tables as the base, with one gold dataset per shipper. The rationale is documented in [ADR 002](../docs/adr/002-multi-tenancy.md).

## 6. Terraform cost assumption

> Does Terraform itself incur cost, or only the resources it provisions? Correct the cost model if Terraform is counted as a shared running cost.

**Review:** The tool itself is free. The only cost is the state file stored in a bucket (under $0.01 per month), so the cost estimate now lists Terraform and CI/CD at approximately $0.

## 7. Rejected alternative architecture

> The lecturer agreed with excluding Kafka and Dataflow but asked for the rationale and an illustration of the design that includes them. Describe this alternative architecture, its monthly cost, the capabilities it would add, and the conditions under which it would be preferable.

**Review:** The alternative was added as a slide and as a paragraph in the report. The adoption order was set independently: Dataflow before Kafka, and only for windowed alerts or substantially higher volume.
