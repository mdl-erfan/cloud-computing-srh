# ADR 002: Hybrid multi-tenancy: shared tables, one gold dataset per shipper

## Status
Accepted

Date: 2026-12-11

## Context
Shipper: Greenleaf Foods (SHP04), now the first of 25 shippers on one platform. Budget: Greenleaf's launch budget is $100 per month; for the redesign, the average the platform may cost **per shipper is half that, $50**, so **$1,250 a month** for all 25 (shared parts counted once). Freshness (60 seconds) and reliability (65% on time on every lane) stay as they are.

The evolution brief asks for three things that pull in different directions:
- **Each shipper sees only its own data,** in every table, dashboard and API.
- **A departing shipper's data is deleted within 30 days,** including the raw archive, which so far has never changed.
- **A market benchmark** compares each shipper's carriers with the average of all shippers on the same lane, which needs every shipper's data in one query.

Onboarding must be routine: the 25th shipper must not need a redesign.

## Options considered
1. **One shared set of tables, `shipper_id` column, row-level security:** cheapest and simplest; one schema to change; the benchmark is one query. But every read relies on a filter being right, and one missing filter leaks every shipper's data.
2. **One dataset (or project) per shipper:** strongest isolation; deleting a shipper means dropping its dataset. But 25 copies of every table and pipeline, every schema change made 25 times, and the benchmark has to query across 25 datasets.
3. **Hybrid:** raw and silver data shared with `shipper_id`; each shipper's gold data in its own dataset, as views that already filter to that shipper. Shippers, dashboards and the API only ever get access to their own gold dataset.

## Decision
We chose **Option 3, hybrid**, because it puts the isolation where shippers touch the data. Pipelines and the benchmark work on shared tables, so there is one copy to build and change. Shippers never get access to the shared tables, only to their own gold dataset, so a missing filter in a dashboard can't show them anyone else's rows. Row-level security on the shared tables is a second line of defence.

The raw archive is split by shipper (`raw/shipper_id=SHP04/...`), so deleting a shipper means dropping one prefix, deleting its rows from the shared tables and dropping its gold dataset.

## Consequences
- **Cost:** shared tables cost the same as today; 25 gold datasets of views cost nothing to store. Queries are billed per shipper through labels, which also gives cost per shipper.
- **Freshness:** unchanged. Gold views read the live tables directly, so the 60-second target still holds.
- **Complexity:** one Terraform module per shipper (gold dataset, views, service account, access) and one deletion job. Onboarding is one pull request adding a shipper to a list.
- **What gets harder:** every new table must carry `shipper_id`, and every new gold view must filter on it; a test in CI checks both. Deleting from shared tables rewrites partitions, which is slower and costs more than dropping a dataset.
