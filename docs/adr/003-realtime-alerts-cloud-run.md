# ADR 003: Greenleaf's real-time alerts on Pub/Sub and Cloud Run, not Dataflow

## Status
Accepted

Date: 2026-12-14

## Context
Shipper: Greenleaf Foods (SHP04), one of 25 shippers in the redesign. Budget: $50 per shipper on average, $1,250 a month in total.

The evolution brief adds two real-time requirements for Greenleaf:
- **Temperature sensors:** each container at sea sends one reading a minute. A reading outside the safe range must reach the warehouse **within 60 seconds**. Readings are kept for **1 year** for insurance claims. About 200 containers, so about 8.8 million readings a month.
- **Vessel slips:** when a vessel is expected **more than 12 hours late**, tell **only the destination warehouse's team, within 5 minutes**.

ADR 001 removed Dataflow for Greenleaf. Both new requirements are streaming, so the question is whether to bring it back.

## Options considered
1. **Dataflow streaming pipeline:** one pipeline reads sensor readings and events, with windows, deduplication and alerting. Powerful, but an always-on worker (about $80 to $120 a month) that is idle most of the time, and more code to run.
2. **Pub/Sub and Cloud Run:** sensor readings go to a BigQuery subscription for storage, and a filtered subscription pushes **only out-of-range readings** to a Cloud Run function that sends the alert. Vessel slips are found by a Cloud Run job every minute that queries the live tables. Billed per use, scales to zero.
3. **Kafka on GKE:** reuse the old log. Replayable, but GKE must be regional to survive a zone (ADR 004), which costs the most.

## Decision
We chose **Option 2, Pub/Sub and Cloud Run**, because both requirements are simple checks on single messages, not calculations over windows. Checking one reading against a range needs no pipeline, and the filter means Cloud Run runs only for the rare reading that is out of range. My freshness test (`docs/pubsub.md`) showed Pub/Sub delivering in 3 s, well inside 60 s.

Vessel slips allow 5 minutes, so a job every minute is enough, and simpler to test than a stream.

## Consequences
- **Cost:** about $1 to $2 a month (mostly inside the free tiers), against about $80 or more for a Dataflow worker. The vessel-slip job is the biggest query cost: about 43,000 queries a month at BigQuery's 10 MB minimum.
- **Freshness:** temperature alerts in seconds; vessel slips within about 1 to 2 minutes, against 5.
- **Complexity:** two small services and a routing table (port to warehouse team), instead of one pipeline. Each is easy to test with a fake reading or a fake slip.
- **What gets harder:** no windows or deduplication in the stream. A sensor that sends the same bad reading twice sends two alerts, unless the function remembers recent alerts. If Greenleaf later wants "alert only after 5 bad readings in 10 minutes", that is a window, and Dataflow would be worth its cost.
