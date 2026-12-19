# Project report: Greenleaf Foods freight platform

Erfan Moadeli · launch customer **SHP04 Greenleaf Foods** · Cloud Computing and Data Architectures, SRH Hamburg, winter 2026

Greenleaf ships packaged food with a short shelf life, by ocean only, on four lanes. Its targets: **freshness 60 seconds**, **reliability 65% on time on every lane**, **budget $100 a month**.

## 1. Architecture and why

```mermaid
flowchart LR
  subgraph speed["Live path (60 s freshness)"]
    carrier["Carrier system"] -->|HTTPS POST| webhook["Webhook<br/>App Engine"] --> pubsub["Pub/Sub"] --> bqlive["BigQuery live table<br/>BigQuery subscription"] --> ops["Ops view"]
  end
  subgraph batch["Daily path"]
    files["Rate, schedule and booking files"] --> gcs["Cloud Storage"] --> bq["BigQuery"] --> score["Carrier reliability<br/>scheduled SQL"] --> exec["Exec view"]
  end
  pubsub --> raw["Raw archive<br/>Cloud Storage"]
```

Full diagram: [docs/architecture/greenleaf-platform.md](../docs/architecture/greenleaf-platform.md).

Greenleaf needs two things at two speeds, so I built two paths (a lean Lambda design, [ADR 001](../docs/adr/001-processing-pattern.md)):

- **Live path, for the warehouse teams.** A carrier's system sends each event (departed, delayed, arrived) as JSON to a webhook on App Engine. The webhook checks it, rejects bad requests with a 400, and publishes it to Pub/Sub. A Pub/Sub **BigQuery subscription** writes each message straight into a live table, with no pipeline code. The ops view reads that table.
- **Daily path, for managers.** Rate, schedule and booking files land in Cloud Storage and are loaded into BigQuery. One SQL query ([docs/reliability.sql](../docs/reliability.sql)) builds on-time share per carrier and day, which the exec view shows.
- **Raw archive.** Every raw message is kept in Cloud Storage, so any table can be rebuilt after a bug.

I chose this shape because each path is as simple as its target allows. The warehouse needs seconds, and a BigQuery subscription delivers that with nothing to run. Reliability is about which carriers to book, which changes slowly, so a daily query is enough. Everything is in Terraform per session folder, CI checks every pull request, and Cloud Monitoring watches freshness and the budget ([README](../README.md)).

## 2. Service choices and trade-offs

**Pub/Sub, not Kafka.** In session 5 I ran a three-broker Kafka cluster on GKE and saw what it is good at: a killed broker didn't stop the producer, and I replayed the log by resetting a consumer group's offsets ([docs/kafka.md](../docs/kafka.md)). But Kafka needs an always-on GKE node (about $115 a month, more than Greenleaf's whole budget), and my cluster sat in one zone. Pub/Sub needs no brokers and is billed by use. What I gave up: Kafka kept 30 days of replay, Pub/Sub keeps 7, so older history comes from the raw archive ([ADR 001](../docs/adr/001-processing-pattern.md), [docs/pubsub.md](../docs/pubsub.md)).

**No Dataflow, even after the budget rose to $100.** In session 7 my Dataflow pipeline merged Kafka and Pub/Sub, archived every message, dropped bad ones and removed duplicates; the newest event was 30 seconds old ([docs/dataflow.md](../docs/dataflow.md)). When the budget went from $30 to $100, one always-on worker (about $65 to $120 a month) would have fitted. I still left it out, because I measured the simpler path at **3 seconds** (section 4), so Dataflow would spend most of the budget without making Greenleaf's data fresher. What I gave up: cleaning before storage. Duplicates (22 of 401 messages in session 6) and bad records are now handled afterwards in SQL views, like the silver layer in session 9. I'd add Dataflow if Greenleaf needed windows, such as "alert after five bad readings in ten minutes".

**A scheduled SQL query, not Spark on Dataproc.** In session 8 I built the reliability table twice: Spark on Dataproc over the archive (about 12 minutes, one node for about 25 minutes, about 110 lines of code) and a Kafka replay through Dataflow (about 7 minutes, about 390 lines) ([docs/lambda-vs-kappa.md](../docs/lambda-vs-kappa.md)). At Greenleaf's size (a few thousand events a week), one BigQuery query gives the same table with no cluster, so I'd run that. What I gave up: Spark's headroom for much larger data, which this customer doesn't have.

The design I didn't build, with Kafka and Dataflow (the workshop design), would cost about **$240 a month**, 2.4 times the budget ([docs/cost-estimate.md](../docs/cost-estimate.md)).

## 3. What I tried, what failed, what I changed

**Two tables matched but both were wrong (sessions 8 and 9).** When I compared my batch and replay tables, the 12 carrier-and-day rows were identical. But batch had one extra row with no carrier and no date, holding 3 arrivals. I counted the raw archive against the replay table: 5,057 ocean messages against 4,951, so 106 were missing (103 distinct). All of them were **schema_version 2** events from a new carrier feed that had renamed `event_time` to `occurred_at` and `carrier` to `carrier_code`. Batch kept them but read the old names; replay silently dropped them. The 3 arrivals belonged to HRZ (2) and ORS (1), so both tables undercounted those carriers. In session 9 I mapped the new names to the old ones in the silver layer (`COALESCE(event_time, occurred_at)`), and the gold table was the first of the three to be correct: HRZ 81 instead of 79, ORS 66 instead of 65, no empty row ([docs/week-3.md](../docs/week-3.md)). What I learned: matching rows don't mean right rows, and the raw archive is what lets you check.

**My freshness alert watched a part I don't run (sessions 10 and 11).** In session 10 I set an alert on the oldest unread message in `air-events-dataflow`, the subscription Dataflow reads. When I later published five test events to measure freshness, the alert fired: the age reached 144 seconds against a 60-second threshold. Nothing was broken; the events had reached BigQuery in 3 seconds. The alert fired because no Dataflow job reads that subscription in my design, so any event there waits for ever. I pointed the alert and the dashboard at `air-events-to-bigquery`, the subscription Greenleaf's data actually uses, and rewrote its runbook text ([main.tf](../sessions/10-production-readiness-and-project-lab/starter/main.tf)). What I learned: an alert has to watch the path you run, not the one from the workshop.

**Costs I'd left running.** The billing report for 16 November to 10 December showed €31.30 paid, almost all of it Compute Engine. When I checked what was running, the session 4 GKE cluster still had one e2-standard-4 node up (about $115 a month), although my design doesn't use Kafka. I scaled the node pool to zero. That left three 10 GB persistent disks from Kafka's brokers (about $3 a month), which survive a node being removed; I found them with `gcloud compute disks list`. Now I check disks and load balancers in every teardown, not only clusters and jobs.

## 4. Meeting the targets

| Target | Measured | How I measured it | Result |
|---|---|---|---|
| **Freshness: 60 s** | **3 s on average, 4 s at worst** | 11 December: published 5 test events to `air-events` and polled the BigQuery table once a second until each appeared ([docs/pubsub.md](../docs/pubsub.md)) | Met, about 15 times under the target |
| **Reliability: 65% on time on every lane** | **3 of 4 lanes miss.** CNYTN → USLAX 45.8%, CNSHA → NLRTM 54.8%, NLRTM → USHOU 56.7%, GBFXT → CNSHA 79.3% | On time = arrived no more than 24 h after schedule; one month of data, 114 shipments ([docs/metrics.md](../docs/metrics.md)) | Missed, by up to 19.2 points |
| **Budget: $100 a month** | **A few dollars a month** for this design; the full workshop build would be about $240 | Billing report (16 Nov to 10 Dec) plus usage-based prices ([docs/cost-estimate.md](../docs/cost-estimate.md)) | Met |

**Freshness** has two limits I'd state openly: five events at low volume is a small sample, and the times include each `bq query` call (1 to 2 s) but not the ops view's own query or the time before an event reaches Pub/Sub. Under load I'd rely on the freshness alert, which fires if the oldest unread message passes one minute.

**Reliability** is the carriers' performance, not the platform's, and the platform's job is to show it. Split by carrier, the misses come from which carriers Greenleaf books: **ATL (Atlas Ocean)** is below 65% on every lane it serves and was on time 0 of 5 times on Transpacific, while **HRZ (Horizon Container Line)** was 100% on three lanes. What I'd change is not the platform but the booking: show this table when Greenleaf books, so it can pay more for HRZ where being late is costly. Each carrier-lane cell has 3 to 9 shipments, so these are signals, not proof.

**Budget** has room left. I chose not to spend it (section 2), and the budget alert emails at 50% and 90%.

## 5. The redesign

The evolution brief turns the platform into a product for **25 shippers**, with a budget of **$50 per shipper on average** (half Greenleaf's launch budget), so **$1,250 a month** in total. Greenleaf adds two requirements: temperature alerts within 60 seconds, with readings kept a year, and a warning to the destination warehouse within 5 minutes when a vessel is more than 12 hours late. I ranked every requirement now, later or push back in the [impact table](../docs/redesign/impact.md).

```mermaid
flowchart LR
  ev["Events, all shippers<br/>ocean and air, with shipper_id"] --> wh["Webhook"] --> ps["Pub/Sub"] --> st["Shared tables<br/>row-level security"] --> gold["Gold dataset<br/>per shipper"] --> views["Ops and exec views"]
  sens["Greenleaf sensors<br/>1 reading a minute"] --> sps["Pub/Sub<br/>sensor-readings"]
  sps --> sbq["Sensor table<br/>kept 365 days"]
  sps -->|out of range only| cr["Cloud Run check"] --> wt["Warehouse team"]
  st --> slip["Vessel-slip job<br/>every minute"] --> route["Routing table<br/>port to team"] --> wt
  ps --> raw["Raw archive<br/>multi-region, folder per shipper"]
  st --> bench["Benchmark<br/>lanes with 3+ shippers"]
```

Full diagram: [docs/architecture/v2.md](../docs/architecture/v2.md).

**What I changed, and why:**
- **One shared platform, one private dataset per shipper** ([ADR 002](../docs/adr/002-multi-tenancy.md)). Events carry `shipper_id` into shared tables; shippers can only reach their own gold dataset, with row-level security behind it. I rejected fully shared tables (one missing filter leaks everyone) and a dataset per shipper (25 copies of everything).
- **Greenleaf's alerts on Pub/Sub and Cloud Run, not Dataflow** ([ADR 003](../docs/adr/003-realtime-alerts-cloud-run.md)). Each alert checks one message, so no window is needed. A filter wakes Cloud Run only for out-of-range readings.
- **Managed services only** ([ADR 004](../docs/adr/004-managed-services-instead-of-gke.md)). Pub/Sub, BigQuery, Cloud Storage and Cloud Run already survive the loss of a zone; a regional GKE cluster for Kafka would cost about $350 a month. Kafka, GKE, Dataflow and Dataproc are removed. A standby region is **later**; the data is already safe in a multi-region bucket.
- **Pushed back:** the benchmark is hidden on lanes with fewer than 3 shippers, because it would reveal who they are.

**Cost against the budget.** About **$20 a month for all 25 shippers**, under $1 per shipper against $50, because nothing runs all the time. A 26th shipper adds about $0.50, or about $2 with sensors like Greenleaf's. The biggest line is the vessel-slip job: about 43,000 queries a month at BigQuery's 10 MB minimum. These are rough prices, to be checked with the pricing calculator ([docs/cost-estimate.md](../docs/cost-estimate.md)).

**Migration** ([migration plan](../docs/redesign/migration-plan.md)). Six phases, each built next to the old part, run side by side and compared before switching. Nothing is lost because every phase compares old and new per day: events, distinct `event_id`s and arrivals per carrier, the same check that found the 3 missing arrivals in section 3. Running both for about two weeks costs about $130 once.

**The riskiest step, and its rollback.** Phase 3: moving ocean events from Kafka to Pub/Sub. For a week, producers publish to both and I compare counts per hour and carrier. If events are lost or doubled after the switch, I point the producers back at Kafka and replay the gap from its 30-day log. Kafka stays until this phase has run cleanly for 7 days.

**What I changed after the board.** Nobody asked questions at my board, so the changes came from Shyam's feedback before it and from preparing it:
- Shyam agreed with leaving out Kafka and Dataflow, but asked me to explain why and to show what the design would look like with them. I added that comparison (section 2, and a slide with the alternative design and its $240 cost) and said when I'd choose it: much higher volume, or alerts that need windows, with Dataflow before Kafka.
- Explaining the design end to end showed that my v2 diagram jumped from "events" straight to Pub/Sub. In v2 the session 6 webhook must also accept **ocean** events, because Kafka is gone; today it rejects them. I added the webhook to the diagram above. I'd also move it from App Engine to Cloud Run, so every small service runs on the same product.
