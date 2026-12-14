# Migration plan

From today's platform to the redesign ([v2](../architecture/v2.md)), without losing data.

Today's platform is what I built in the workshops: ocean events through Kafka on GKE, air events through Pub/Sub, a Dataflow pipeline, a raw archive in Cloud Storage and tables in BigQuery, all for Greenleaf only. The redesign removes Kafka, GKE and Dataflow, adds `shipper_id` everywhere, and adds Greenleaf's sensor and vessel-slip alerts.

The rule for every phase: **build the new part next to the old one, run both, compare, then switch.** The raw archive is never deleted during the migration, so anything can be rebuilt from it.

## Phases

| Phase | What changes | What keeps running meanwhile | How you know it worked | How you'd undo it |
|---|---|---|---|---|
| 1. Foundations | Terraform state moves to a GCS bucket; separate dev and prod projects; CD applies on merge | Everything; no data moves | `terraform plan` in the pipeline shows no changes against prod | Copy the state file back and run Terraform from Cloud Shell |
| 2. Shared tables | New tables with `shipper_id`, rebuilt from the raw archive (Greenleaf = `SHP04`); Greenleaf's gold dataset of views | The old tables and dashboards | Daily counts per carrier match the old tables, as in session 9 (batch, replay and gold side by side) | Point the dashboards back at the old tables |
| 3. Ocean events onto Pub/Sub (**riskiest**) | Producers publish ocean events to both Kafka and the new Pub/Sub topic for a week; then Kafka, GKE and Dataflow are switched off | Kafka and Dataflow, unchanged, for that week | Events per hour and per carrier are equal on both paths for 7 days; the freshness alert stays quiet | Kafka still holds 30 days of events: switch the producers back, restart Dataflow, and replay the gap |
| 4. Raw archive | Copied to a multi-region bucket with one folder per shipper; writers switch to it | The old bucket, read-only, for 30 days | Object counts and bytes per day match old and new | Point the writers back at the old bucket |
| 5. Greenleaf's new alerts | Sensor topic, Cloud Run temperature check, sensor table; vessel-slip job and routing table | Everything above | Test readings out of range reach the warehouse within 60 s (as in the freshness test); a test slip over 12 h alerts only the destination team | Pause the scheduler and detach the subscription; nothing else depends on them |
| 6. More shippers | Shippers 2 to 25 onboarded with the Terraform module; the benchmark turns on for lanes with 3 or more shippers | Greenleaf, unchanged | Each shipper sees only its own gold dataset (tested with its service account); budget per shipper within $50 | Remove the shipper from the list: the module deletes its dataset and access |

Later, not in this plan: the shipper API, and a standby in a second region (see the [impact table](impact.md)).

## The data

- **What moves, and how:** historical events are **rebuilt from the raw archive** into the shared tables, with `shipper_id` added (phase 2). Live events are **sent twice for a week**, to Kafka and Pub/Sub, so there is no gap at the switch (phase 3). The archive itself is **copied**, not moved (phase 4).
- **How you check nothing was lost:** for each day, compare old and new: number of events, distinct `event_id`s, and arrivals per carrier. This is the same check as the three-way comparison in session 9, which is how I found the 3 missing HRZ and ORS arrivals. A phase only finishes when every day matches.
- **What you delete, and when:**
  - Kafka topics, the GKE cluster and the Dataflow job: after phase 3 has run cleanly for 7 days.
  - The old bucket: 30 days after phase 4.
  - A departing shipper: its archive folder, its rows in the shared tables and its gold dataset, within 30 days. BigQuery time travel (7 days) and bucket soft delete (7 days) keep copies for a week, which still fits inside 30 days.

## The riskiest step, and how I'd roll it back

**Phase 3: switching ocean events from Kafka to Pub/Sub.** If events are lost or doubled at the switch, Greenleaf's ops view and reliability figures are wrong. Running both paths for a week and comparing every hour catches it before Kafka is switched off. If something goes wrong after the switch, Kafka's 30-day log means I can replay the missing events. That is the last time Kafka's replay is useful, and the reason it stays until phase 3 is proven.

## Cost while you migrate

The old and new platforms run side by side for about **two weeks** (phase 3 plus a margin):

- Old: GKE node for Kafka (about $115 a month) and the Dataflow worker (about $120 a month), so about **$120 for two weeks**.
- New: v2 at about $20 a month, so about $10 for two weeks.
- **About $130 for the whole migration, once.** After that, about $20 a month. Both are well inside the $1,250 a month redesign budget.
