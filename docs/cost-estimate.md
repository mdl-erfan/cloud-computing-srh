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
