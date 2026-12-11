# Impact of the evolution brief

Launch customer: Greenleaf Foods (SHP04)

## Decisions this rests on

- **Tenancy (hybrid):** raw and silver data are shared tables with a `shipper_id` column. Each shipper reads only its own gold views, in its own dataset, through row-level security. Shared tables keep onboarding and the benchmark simple; per-shipper gold datasets make access and the API easy to check.
- **Managed over self-run:** Kafka and GKE are removed. Pub/Sub, Cloud Run, BigQuery and Cloud Storage already run across several zones, so the platform survives a zone failure without anything I run myself.
- **Raw archive in a multi-region bucket**, with one prefix per shipper: `raw/shipper_id=SHP04/...`.

## Requirement by requirement

| Requirement | What it touches in today's platform | Keep, change, add or remove | Priority |
|---|---|---|---|
| 1. From one shipper to 25 | Every table; raw archive in GCS; IAM; Terraform | **Change:** add `shipper_id` everywhere; raw archive split by shipper prefix; per-shipper gold dataset and service account. **Add:** an onboarding module (one Terraform call per shipper) and a deletion job (drop the prefix, delete rows, drop the gold dataset). | Now |
| 2. Cost per shipper | Billing, budget from session 10 | **Add:** labels `shipper_id` on per-shipper resources; billing export to BigQuery; a cost-per-shipper view. **Keep:** the budget alert, raised to the redesign total of $1,250 a month ($50 per shipper on average, half the $100 launch budget). | Now |
| 3. Staying up (99.5%, zone loss) | GKE (one zone), Kafka, Dataflow | **Remove:** GKE and Kafka. **Change:** live path becomes Pub/Sub → BigQuery subscription and Cloud Run, all multi-zone. **Add:** raw archive in a multi-region bucket (meets "at most one hour of data lost"). Full standby in a second region is later. | Now (zone); later (region recovery) |
| 4. A bigger team | Terraform state in Cloud Shell, CI from session 10 | **Change:** state to a GCS backend; separate dev and prod projects. **Add:** `terraform plan` on pull requests and `apply` on merge (CD), signed in with Workload Identity Federation; a runbook link in every alert. **Keep:** CI. | Now |
| 5. An API for shippers | Nothing today | **Add:** Cloud Run API behind API Gateway; one key per shipper, mapped to its `shipper_id`; per-key quotas so one shipper can't slow the others; reads only that shipper's gold views. | Later: designed now, built after the benchmark |
| 6. A market benchmark | Gold reliability table | **Add:** a daily scheduled query that computes lane averages across shippers, shown only where a lane has **at least 3 shippers**; a shipper sees its own carriers against that average, never another shipper's rows. | Now; thin lanes: push back (hidden, not shown) |
| SHP04: temperature sensors (alert in 60 s, keep 1 year) | Nothing today | **Add:** topic `sensor-readings` → Cloud Run function checks the safe range on arrival and publishes an alert within seconds; a BigQuery subscription stores every reading in a table partitioned by day, expiring after 365 days. | Now |
| SHP04: tell the right warehouse when a vessel slips (> 12 h, in 5 min, only that team) | Ocean events, `live_status` | **Add:** a Cloud Run job every minute compares expected and planned arrival; above 12 h it sends one message to the destination warehouse's channel from a routing table (port → team), and records that it sent it, so nobody gets it twice. | Now |

Priority: **now** (in the redesign), **later** (planned, with a reason it can wait), or **push back** (you'd tell the company no, and why).

## Where the requirements pull against each other

- **Deletion within 30 days against a raw archive that never changes.** The archive is what lets me rebuild everything, so I keep it, but split by shipper prefix. Deleting a shipper drops its prefix and its rows; object versioning and backups keep deleted data for less than 30 days, so it is really gone in time.
- **Sensor readings kept a year for claims, against deletion when a shipper leaves.** Deletion wins: a departing shipper's readings go too. I would ask the company whether Greenleaf's contract should require it to export its readings before it leaves.
- **The benchmark against "no shipper learns about another".** A lane with one or two shippers gives them away, so I only show lanes with at least 3 shippers. On thin lanes, a shipper sees its own figures without the market average.
- **60-second alerts against the budget.** Real-time doesn't have to mean always on: Cloud Run and Pub/Sub cost per message and scale to zero, so I don't bring back Kafka or Dataflow.
- **Region recovery against cost.** A second-region standby would double what runs. For now the data is safe (multi-region archive); a full region failover is later.

## Assumptions (to check with the company)

- About 200 Greenleaf containers at sea at once, so about 290,000 sensor readings a day.
- The safe temperature range is set per container, and sent with the booking.
- Each destination warehouse has one team channel (email or chat) the company can send to.
- "At least 3 shippers on a lane" is enough for the benchmark; the company may want 5.
