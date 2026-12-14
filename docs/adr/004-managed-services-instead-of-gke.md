# ADR 004: Remove Kafka, GKE and Dataflow; run only managed services

## Status
Accepted

Date: 2026-12-14

## Context
Shipper: Greenleaf Foods (SHP04), one of 25 shippers in the redesign. Budget: $50 per shipper on average, $1,250 a month in total.

The evolution brief requires the ops view to be **available 99.5% of the time** (under about 4 hours down a month), to **survive the loss of one zone**, and to **lose at most one hour of data** if a whole region fails.

Today's platform runs Kafka and the event generator on a **single-zone** GKE cluster with one node, and Dataflow with one worker. If that zone fails, ocean events stop.

## Options considered
1. **Regional GKE cluster:** keep Kafka, with three brokers spread over three zones. Meets the requirement, but three nodes always on (about $350 a month or more), plus the work of running Kafka.
2. **Managed services only:** Pub/Sub, BigQuery, Cloud Storage and Cloud Run already run across several zones in a region, with no servers of mine. Remove Kafka, GKE and Dataflow. The raw archive moves to a multi-region bucket.
3. **Keep the single-zone cluster:** cheapest change, but it fails the zone requirement.

## Decision
We chose **Option 2, managed services only**, because it meets the zone requirement without anything I have to make highly available myself, and it costs a fraction of a regional cluster. ADR 001 already showed Greenleaf doesn't need Kafka or Dataflow to meet 60 seconds, and my measurement (3 s through Pub/Sub) confirmed it.

For a whole region failing, the raw archive in a **multi-region bucket** keeps the data: at most the last hour is lost. A full standby in a second region is later (impact table), because it would double what runs.

## Consequences
- **Cost:** removes the two biggest costs (GKE node about $115, Dataflow worker about $120 a month). v2 is about $20 a month for 25 shippers.
- **Freshness:** unchanged: 3 s measured, against 60 s.
- **Complexity:** much lower: no cluster, brokers or pipeline to patch, scale or wake up.
- **What gets harder:**
  - **Replay:** Kafka kept 30 days; Pub/Sub keeps 7. Older history is rebuilt from the raw archive, which becomes the only long-term source.
  - **Cleaning:** no stream processing before storage. Duplicates and the schema_version 2 events are handled afterwards in SQL, as in silver in session 9.
  - **Region recovery** is about the data, not the service: if a region fails, the ops view is down until it is rebuilt in another region.
