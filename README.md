# Greenleaf Foods freight platform

Erfan Moadeli · Cloud Computing and Data Architectures, SRH Hamburg, winter 2026 · launch customer **SHP04 Greenleaf Foods**

The course material this fork started from is in the [course repo](https://github.com/sham100768/cloud-computing-srh) and in [`sessions/`](sessions/).

## What it does for Greenleaf

Greenleaf imports and exports packaged food with a short shelf life, by ocean only, on four lanes. Its warehouse teams re-plan the moment a vessel slips, so the platform gives them two things:

- **An ops view:** where every shipment is now, within 60 seconds of the event.
- **An exec view:** each carrier's reliability per lane, updated daily, so Greenleaf books carriers that arrive on time.

## Architecture

![Greenleaf platform](docs/architecture/greenleaf-platform.md)

[Today's platform](docs/architecture/greenleaf-platform.md) · [Redesign for 25 shippers (v2)](docs/architecture/v2.md)

- **Live path (speed layer):** shipment events → Pub/Sub → BigQuery subscription → live table → ops view. No Kafka or Dataflow ([ADR 001](docs/adr/001-processing-pattern.md)).
- **Daily path (batch layer):** rate, schedule and booking files → Cloud Storage → BigQuery → carrier reliability query ([reliability.sql](docs/reliability.sql)) → exec view.
- **Raw archive:** every raw message is kept in Cloud Storage, so any table can be rebuilt.

## Against Greenleaf's targets

| Target | Result | Evidence |
|---|---|---|
| Freshness: 60 seconds | **Met: 3 s on average, 4 s at worst**, Pub/Sub to BigQuery | [Measured on 11 December](docs/pubsub.md) |
| Reliability: 65% on time on every lane | **The platform measures it:** 3 of 4 lanes miss (Transpacific 45.8%), mostly because of carrier ATL | [Delay per lane](docs/metrics.md) |
| Budget: $100 a month | **Met: a few dollars a month** for this design. The full workshop build (Kafka on GKE and Dataflow) would cost about $240, which is why I don't run it | [Cost estimate](docs/cost-estimate.md) |

Reliability is the carriers' performance, not the platform's: the platform's job is to show which carriers miss, so Greenleaf can book better ones.

## Deploy it from scratch

Everything runs in Cloud Shell, in your own Google Cloud project, region `europe-west3`. In each folder, copy `terraform.tfvars.example` to `terraform.tfvars`, set `project_id`, then run `terraform init && terraform apply`.

| Order | Folder | What it creates |
|---|---|---|
| 1 | [`sessions/01-.../starter`](sessions/01-cloud-architecture-and-gcp-fundamentals/starter) | The raw bucket |
| 2 | [`sessions/02-.../starter`](sessions/02-storing-data-in-the-cloud/starter) | BigQuery dataset `freight` and the batch tables; then `./load.sh` loads the files |
| 3 | [`sessions/06-.../starter`](sessions/06-pub-sub-and-app-engine/starter) | Pub/Sub topics, the BigQuery subscription and the live table; then `gcloud app deploy --quiet` in `app/` for the webhook |
| 4 | [`sessions/10-.../starter`](sessions/10-production-readiness-and-project-lab/starter) | Freshness alert, dashboard and the $100 budget |

Then run the reliability query in [docs/reliability.sql](docs/reliability.sql).

**Built in the workshops but not part of Greenleaf's design:** GKE and Kafka (sessions 4, 5), Dataflow (7) and Dataproc (8). Their Terraform is in those folders; I measured and compared them ([Kafka](docs/kafka.md), [Dataflow](docs/dataflow.md), [Lambda vs Kappa](docs/lambda-vs-kappa.md)), then left them out because the simpler path meets every target for a fraction of the cost.

**Not in Terraform:** the App Engine webhook is deployed with `gcloud app deploy` (App Engine apps can't be deleted, only disabled), and the Kubernetes and Kafka manifests are applied with `kubectl`. Both are in the session folders.

## Switch it off

```bash
# In each folder you applied, newest first:
terraform destroy
# The App Engine webhook can't be deleted, only stopped:
gcloud app versions stop $(gcloud app versions list --format='value(id)')
```

Nothing in this design bills by the hour, so leaving it up costs almost nothing. If you built the workshop extras, check these are all empty:

```bash
gcloud container clusters list
gcloud dataflow jobs list --region europe-west3 --status=active
gcloud dataproc clusters list --region europe-west3
```

## Monitoring: how I hear the platform has stopped being fresh

A Cloud Monitoring alert emails me when the oldest unread message on `air-events-to-bigquery` (the subscription that writes to BigQuery) is older than **1 minute**. Greenleaf's target is 60 seconds, and 1 minute is the shortest Pub/Sub reports. A **$100 monthly budget** emails at 50%, 90% and when spend is forecast to pass it. Both are in [`sessions/10-.../starter/main.tf`](sessions/10-production-readiness-and-project-lab/starter/main.tf). CI checks every push and pull request ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)).

## Documents

| Topic | File |
|---|---|
| Decisions | [ADR 001: Lambda or Kappa](docs/adr/001-processing-pattern.md) |
| What I measured | [Kafka](docs/kafka.md) · [Pub/Sub and freshness](docs/pubsub.md) · [Dataflow](docs/dataflow.md) · [Lambda vs Kappa](docs/lambda-vs-kappa.md) · [Week 3 and the lakehouse](docs/week-3.md) · [Delay per lane](docs/metrics.md) |
| Cost | [Cost estimate, today and at 25 shippers](docs/cost-estimate.md) |
| Redesign | [Impact table](docs/redesign/impact.md) · [v2 diagram](docs/architecture/v2.md) · [ADR 002: multi-tenancy](docs/adr/002-multi-tenancy.md) · [ADR 003: real-time alerts](docs/adr/003-realtime-alerts-cloud-run.md) · [ADR 004: managed services only](docs/adr/004-managed-services-instead-of-gke.md) · [Migration plan](docs/redesign/migration-plan.md) |
| Report and prompts | [Report](project/report.md) · [Prompts](prompts/) |
