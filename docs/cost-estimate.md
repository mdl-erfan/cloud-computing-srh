# Cost estimate

Launch customer: Greenleaf Foods, SHP04 (budget $100 per month; raised from $30 on 11 December)

## What you've spent so far

From **Billing → Reports**: project `srhuni`, 16 November to 10 December 2026, grouped by **Service**, with **Credits** unticked. The billing account is in euros. Free-tier offsets ("other savings") are shown separately, because they won't always apply.

| Service | Usage cost | Paid after free tier | What it was |
|---|---|---|---|
| Compute Engine | €31.09 | €31.09 | VMs: the GKE node (europe-west3) and `my-vm`, a personal VM that is not part of the platform (us-central1). Platform share not split out; most is the GKE node |
| Kubernetes Engine | €36.35 | €0.00 | GKE cluster management fee, covered by the free tier (one zonal cluster per billing account) |
| Networking | €5.09 | €0.00 | Load balancing and egress, covered |
| Dataflow | €0.14 | €0.14 | The streaming job, run only during sessions 7 and 8 |
| Dataproc | | | Not listed separately; the one-node batch cluster ran about 25 minutes |
| Cloud Monitoring | €0.04 | €0.04 | Metrics, alert and dashboard |
| Cloud Storage | €0.03 | €0.03 | Raw bucket and archive |
| BigQuery | €0.00 | €0.00 | Inside the free tier |
| Pub/Sub | €0.00 | €0.00 | Inside the free tier |
| VM Manager | €0.41 | €0.00 | Covered |
| **Total** | **€72.15** | **€31.30** | |

Most of what was paid is VM time, not data services. BigQuery, Pub/Sub and Cloud Storage cost almost nothing at this volume.

## What it would cost for a month in production

The platform as built in the workshops, running all 730 hours. Rough on-demand prices for europe-west3; to be checked with the pricing calculator.

| Part of your platform | What runs | Per month |
|---|---|---|
| GKE node for Kafka and the generator | 1 × e2-standard-4, always on | about $115 |
| GKE cluster fee | 1 zonal cluster | $0 (free tier; about $73 without it) |
| Dataflow streaming pipeline | 1 × e2-standard-2 worker, always on | about $120 |
| Dataproc batch job | 1 node, about 15 minutes a day | about $3 |
| Pub/Sub, BigQuery, Cloud Storage, Monitoring | Small volumes | about $3 |
| App Engine webhook | Scales to zero | about $0 |
| **Total** | | **about $240** |

## Against the budget

- **Over by about $140 a month, roughly 2.4 times Greenleaf's $100.** The always-on GKE node alone (about $115) is over the budget. One always-on Dataflow worker (about $65 to $120, depending on size) would now fit, but not together with Kafka on GKE.
- **The most expensive parts are the two always-on machines:** the GKE node that runs Kafka, and the Dataflow worker. They give Greenleaf a live view within 60 seconds and a log it can replay.
- **What I'd change first** (as in ADR 001, lean Lambda): Greenleaf is ocean-only and its carrier scorecard only needs daily data. Send live events Pub/Sub → BigQuery subscription (no Kafka, no Dataflow), and build the scorecard with a BigQuery scheduled query instead of Dataproc. That costs a few dollars a month. **What Greenleaf loses:** in-stream cleaning and windowing (cleaning moves into SQL views, such as the schema_version 2 mapping from session 9), and Kafka's 30-day replay (the raw archive in Cloud Storage becomes the only way to rebuild).

## Redesign: cost at 25 shippers

Budget for the redesign: **$50 per shipper on average, $1,250 a month for all 25** (half Greenleaf's $100 launch budget, as set in the evolution brief). Design: [v2](architecture/v2.md).

### Assumptions
- The other 24 shippers each send about as many events as Greenleaf, so about **4 times today's events** in total (the brief's figure): roughly 100,000 events a month, about 0.1 GB.
- Only Greenleaf has temperature sensors: about **200 containers at sea**, one reading a minute, so about **8.8 million readings a month** (about 1.3 GB in BigQuery, about 16 GB after a year).
- Dashboards query partitioned, clustered tables, so each query reads one shipper's recent days, not the whole table.
- Rough on-demand prices for europe-west3, including the free tiers (BigQuery: 10 GB storage and 1 TB queries a month; Pub/Sub: 10 GB a month; Cloud Run: 180,000 vCPU-seconds a month). To be checked with the pricing calculator.

### Monthly cost

| Part of v2 | Shared, per shipper or Greenleaf only | Per month |
|---|---|---|
| Pub/Sub: `shipment-events` and `sensor-readings`, BigQuery subscriptions | Shared | about $1 (mostly inside the free tier) |
| BigQuery storage: shared tables, gold views, sensor table | Shared | about $1 |
| BigQuery queries: 25 shippers' dashboards, benchmark, vessel-slip job | Shared | about $5 (up to 2 TB; the first 1 TB is free) |
| Raw archive: multi-region bucket, about 5 GB | Shared | under $1 |
| Cloud Run: temperature check (out-of-range readings only), vessel-slip job every minute | Shared / Greenleaf only | about $1 (inside the free tier, plus Cloud Scheduler) |
| Monitoring, logging, alerts | Shared | about $2 |
| Dev environment: small sample data, torn down after use | Shared | about $5 |
| Terraform state bucket, CI/CD (GitHub Actions) | Shared | about $0 |
| Gold dataset, service account, access rules | Per shipper | $0 (datasets of views cost nothing) |
| **Total for 25 shippers** | | **about $20** |
| **Average per shipper** | | **under $1**, against $50 |

The vessel-slip job runs a query every minute: about 43,000 queries a month. BigQuery bills at least 10 MB per query, so that is about 430 GB a month on its own. It is the biggest query cost, and the first thing to watch if the bill grows.

### What a 26th shipper adds
Only its own storage and queries, because the shared parts already exist: **about $0.50 a month**. A shipper with sensors like Greenleaf's adds about **$2**. Onboarding is one Terraform module (gold dataset, service account, access), which costs nothing to run.

### Against the budget
- **Well inside: about $20 against $1,250**, because nothing in v2 runs all the time. Every part is billed by use, and at this volume most of it stays in the free tiers.
- **Even if these estimates are three times too low** (about $60), it is still under 5% of the budget.
- **What the room could buy, if it's worth it:** one always-on Dataflow worker (about $80) to clean and window sensor readings before they are stored; or a standby in a second region (later in the impact table). Neither is needed for a target today, so I'd keep the money and add them only when a requirement needs them.
- **What would break the budget:** a mistake that makes dashboards scan whole tables. One unpartitioned query over a year of sensor readings reads about 16 GB; thousands a day would cost hundreds of dollars. Partitioning, clustering and per-query limits (maximum bytes billed) guard against it.
