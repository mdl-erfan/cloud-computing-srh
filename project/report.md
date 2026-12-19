# Project report: Greenleaf Foods freight platform

Erfan Moadeli · launch customer **SHP04 Greenleaf Foods** · Cloud Computing and Data Architectures, SRH Hamburg, winter 2026

Greenleaf ships packaged food with a short shelf life, by sea only, on four lanes. Its targets are **freshness within 60 seconds**, **65% on time on every lane** and a **budget of $100 a month**.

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

Greenleaf wants two quite different things at two quite different speeds, so I built two paths: a lean Lambda design, set out in [ADR 001](../docs/adr/001-processing-pattern.md).

- **The live path, for the warehouse teams.** A carrier's system posts each event (departed, delayed, arrived) as JSON to a webhook on App Engine. The webhook checks it, turns away anything malformed with a 400, and publishes the rest to Pub/Sub. A Pub/Sub **BigQuery subscription** then writes each message straight into a live table, with no pipeline code of my own. The ops view reads from that table.
- **The daily path, for management.** Rate, schedule and booking files land in Cloud Storage and are loaded into BigQuery. A single SQL query ([docs/reliability.sql](../docs/reliability.sql)) works out each carrier's on-time share per day, and the exec view shows the result.
- **The raw archive.** Every message is kept, untouched, in Cloud Storage, so any table can be rebuilt once a bug has been found.

I settled on this shape because each path is only as complicated as its target demands. The warehouse needs seconds, and a BigQuery subscription manages that with nothing for me to run. Reliability comes down to which carriers Greenleaf books, which doesn't change by the minute, so a daily query is quite enough. Everything sits in Terraform, one folder per session; CI checks every pull request; and Cloud Monitoring keeps an eye on freshness and the bill ([README](../README.md)).

## 2. Service choices and trade-offs

**Pub/Sub rather than Kafka.** In session 5 I ran a three-broker Kafka cluster on GKE and saw what it does well: killing a broker didn't trouble the producer at all, and I could replay the log by resetting a consumer group's offsets ([docs/kafka.md](../docs/kafka.md)). The catch is that Kafka needs a GKE node running around the clock, at roughly $115 a month, which is more than Greenleaf's entire budget, and mine sat in a single zone. Pub/Sub has no brokers to look after and is charged by use. The price I paid: Kafka held 30 days of history, Pub/Sub holds 7, so anything older has to come from the raw archive ([ADR 001](../docs/adr/001-processing-pattern.md), [docs/pubsub.md](../docs/pubsub.md)).

**No Dataflow, even once the budget went up to $100.** In session 7 my Dataflow pipeline merged Kafka and Pub/Sub, archived every message, threw out bad ones and removed duplicates; the newest event was 30 seconds old ([docs/dataflow.md](../docs/dataflow.md)). When the budget rose from $30 to $100, a single always-on worker (somewhere between $65 and $120 a month) would have fitted. I still left it out. I'd measured the simpler path at **3 seconds** (section 4), so Dataflow would have eaten most of the budget without making Greenleaf's data a jot fresher. What I gave up was cleaning before storage: duplicates (22 out of 401 messages in session 6) and bad records are now dealt with afterwards in SQL views, much like the silver layer in session 9. I'd bring Dataflow in if Greenleaf ever needed windows, say "alert after five bad readings in ten minutes".

**A scheduled SQL query rather than Spark on Dataproc.** In session 8 I built the reliability table twice: with Spark on Dataproc over the archive (about 12 minutes, one node for roughly 25 minutes, around 110 lines of code), and by replaying Kafka through Dataflow (about 7 minutes, around 390 lines) ([docs/lambda-vs-kappa.md](../docs/lambda-vs-kappa.md)). At Greenleaf's volume, a few thousand events a week, one BigQuery query produces the same table with no cluster at all, so that's what I'd run. I gave up Spark's headroom for far larger data, which this customer simply doesn't have.

For comparison, the design I didn't choose, the workshop version with Kafka and Dataflow, would come to about **$240 a month**: two and a half times the budget ([docs/cost-estimate.md](../docs/cost-estimate.md)).

## 3. What I tried, what failed, what I changed

**Two tables that agreed, and were both wrong (sessions 8 and 9).** When I compared my batch and replay tables, the 12 carrier-and-day rows matched exactly. Batch, however, had one extra row with no carrier and no date, holding 3 arrivals. I counted the raw archive against the replay table: 5,057 ocean messages against 4,951, so 106 had gone missing (103 distinct). Every one of them was a **schema_version 2** event from a new carrier feed, which had quietly renamed `event_time` to `occurred_at` and `carrier` to `carrier_code`. Batch kept them but read the old names; replay dropped them without a word. The 3 arrivals belonged to HRZ (2) and ORS (1), so both tables had been short-changing those carriers. In session 9 I mapped the new names onto the old ones in the silver layer (`COALESCE(event_time, occurred_at)`), and the gold table became the first of the three to be right: HRZ 81 rather than 79, ORS 66 rather than 65, and no empty row ([docs/week-3.md](../docs/week-3.md)). The lesson: rows that match aren't necessarily rows that are right, and it's the raw archive that lets you check.

**An alert watching something I don't run (sessions 10 and 11).** In session 10 I set an alert on the oldest unread message in `air-events-dataflow`, the subscription Dataflow reads from. When I later published five test events to measure freshness, the alert went off: the age had reached 144 seconds against a 60-second threshold. Nothing was actually wrong; the events had reached BigQuery in 3 seconds. It fired because, in my design, nothing ever reads that subscription, so anything sent there waits indefinitely. I pointed the alert and the dashboard at `air-events-to-bigquery`, the subscription Greenleaf's data really goes through, and rewrote the runbook text to match ([main.tf](../sessions/10-production-readiness-and-project-lab/starter/main.tf)). The lesson: an alert has to watch the path you actually run, not the one from the workshop.

**Costs I'd left running.** The billing report for 16 November to 10 December showed €31.30 spent, nearly all of it on Compute Engine. When I looked at what was still up, the session 4 GKE cluster had an e2-standard-4 node running (about $115 a month), even though my design doesn't use Kafka. I scaled the node pool down to zero. That still left three 10 GB persistent disks from Kafka's brokers (about $3 a month), which outlive the node; I only found them with `gcloud compute disks list`. These days I check disks and load balancers in every teardown, not just clusters and jobs.

## 4. Meeting the targets

| Target | Measured | How I measured it | Result |
|---|---|---|---|
| **Freshness: 60 s** | **3 s on average, 4 s at worst** | 11 December: published 5 test events to `air-events` and polled the BigQuery table once a second until each appeared ([docs/pubsub.md](../docs/pubsub.md)) | Met, roughly 15 times under the target |
| **Reliability: 65% on time on every lane** | **3 of 4 lanes miss.** CNYTN → USLAX 45.8%, CNSHA → NLRTM 54.8%, NLRTM → USHOU 56.7%, GBFXT → CNSHA 79.3% | On time means arriving no more than 24 hours after schedule; one month of data, 114 shipments ([docs/metrics.md](../docs/metrics.md)) | Missed, by up to 19.2 points |
| **Budget: $100 a month** | **A few dollars a month** for this design; the full workshop build would be about $240 | Billing report (16 Nov to 10 Dec) plus usage-based prices ([docs/cost-estimate.md](../docs/cost-estimate.md)) | Met |

**Freshness** comes with two caveats I'd rather be upfront about. Five events at low volume is a small sample, and the times include each `bq query` call (1 to 2 seconds) but not the ops view's own query, nor the time before an event reaches Pub/Sub. Under real load I'd lean on the freshness alert, which fires once the oldest unread message passes a minute.

**Reliability** is the carriers' performance rather than the platform's; the platform's job is to show it. Broken down by carrier, the misses come down to which carriers Greenleaf books. **ATL (Atlas Ocean)** falls below 65% on every lane it serves and managed 0 out of 5 on Transpacific, whereas **HRZ (Horizon Container Line)** was spot on, 100%, on three lanes. What I'd change isn't the platform but the booking: put this table in front of Greenleaf when it books, so it can pay a little more for HRZ on the lanes where a late ship costs the most. Each carrier-lane cell holds only 3 to 9 shipments, so I'd treat these as signals rather than proof.

**Budget** has plenty of room left. I chose not to spend it (section 2), and the budget alert emails me at 50% and 90%.

## 5. The redesign

The evolution brief turns the platform into a product for **25 shippers**, at **$50 per shipper on average** (half Greenleaf's launch budget), so **$1,250 a month** in all. Greenleaf adds two requirements of its own: temperature alerts within 60 seconds, with readings kept for a year, and a warning to the destination warehouse within 5 minutes whenever a vessel is running more than 12 hours late. I sorted every requirement into now, later or push back in the [impact table](../docs/redesign/impact.md).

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
- **One shared platform, with a private dataset for each shipper** ([ADR 002](../docs/adr/002-multi-tenancy.md)). Events carry a `shipper_id` into shared tables, but shippers can only ever reach their own gold dataset, with row-level security behind that as a second line of defence. I ruled out fully shared tables (one forgotten filter and everyone's data leaks) and a separate dataset per shipper (25 copies of everything to maintain).
- **Greenleaf's alerts on Pub/Sub and Cloud Run, not Dataflow** ([ADR 003](../docs/adr/003-realtime-alerts-cloud-run.md)). Each alert looks at a single message, so no window is needed. A filter means Cloud Run only wakes up for out-of-range readings.
- **Managed services only** ([ADR 004](../docs/adr/004-managed-services-instead-of-gke.md)). Pub/Sub, BigQuery, Cloud Storage and Cloud Run already cope with losing a zone, whereas a regional GKE cluster for Kafka would cost about $350 a month. Kafka, GKE, Dataflow and Dataproc are all gone. A standby region can wait; the data is already safe in a multi-region bucket.
- **Pushed back:** the benchmark stays hidden on lanes with fewer than three shippers, since it would otherwise give away who they are.

**Cost against the budget.** Roughly **$20 a month for all 25 shippers**: under a dollar per shipper against a budget of $50, because nothing runs all the time. A 26th shipper adds about 50 cents, or about $2 with sensors like Greenleaf's. The single biggest line is the vessel-slip job: around 43,000 queries a month at BigQuery's 10 MB minimum charge. These are rough prices and want checking against the pricing calculator ([docs/cost-estimate.md](../docs/cost-estimate.md)).

**Migration** ([migration plan](../docs/redesign/migration-plan.md)). Six phases, each one built alongside the old part, run side by side and compared before anything is switched over. Nothing goes missing because every phase compares old and new day by day: events, distinct `event_id`s and arrivals per carrier, which is the very check that caught the 3 missing arrivals in section 3. Running both for about a fortnight costs around $130, once.

**The riskiest step, and how I'd roll it back.** Phase 3: moving ocean events from Kafka to Pub/Sub. For a week the producers publish to both, and I compare the counts hour by hour and carrier by carrier. If events turn out to be lost or doubled after the switch, I point the producers back at Kafka and replay the gap from its 30-day log. Kafka stays put until this phase has run cleanly for seven days.

**What I changed after the board.** Nobody asked questions at my board, so the changes came from Shyam's feedback beforehand and from preparing for it:
- Shyam was happy with leaving out Kafka and Dataflow, but asked me to explain why, and to show what the design would have looked like with them. I added that comparison (section 2, and a slide showing the alternative and its $240 price tag) along with when I would choose it: far higher volume, or alerts that need windows, bringing in Dataflow before Kafka.
- Talking the design through end to end showed that my v2 diagram jumped from "events" straight to Pub/Sub. With Kafka gone, the session 6 webhook has to accept **ocean** events as well, and at the moment it turns them away. I've added the webhook to the diagram above. I'd also move it from App Engine to Cloud Run, so that every small service runs on the same product.
