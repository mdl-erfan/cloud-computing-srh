# Week 3: one table, three platforms

Launch customer: Greenleaf Foods (SHP04). Targets: freshness 60 seconds, 65% on time on every lane, $100 a month (raised from $30 on 11 December).

## Both versions work

| | Lambda | Kappa |
| --- | --- | --- |
| Live path | Kafka on GKE (ocean) and Pub/Sub (air) into one Beam pipeline on Dataflow, writing `live_events`, `live_status` and the raw archive in Cloud Storage | The same Dataflow pipeline |
| Carrier reliability table | A Spark batch job on Dataproc reads the raw archive and writes `carrier_reliability_batch` | Replay the Kafka log (30 days) through the same streaming code, then the same SQL writes `carrier_reliability_stream` |
| Shared logic | `docs/reliability.sql` | `docs/reliability.sql` |

Both built the table on 3 December (details in `docs/lambda-vs-kappa.md`).

## What the comparison showed

The 12 carrier and day rows matched, but neither table was correct. A second carrier feed sends schema_version 2 events, which rename `event_time` to `occurred_at` and `carrier` to `carrier_code`. Batch kept them but read the old names, so it had one empty row (3 arrivals, no carrier, no date). The replay dropped all 106 of them without reporting it. Matching rows did not mean right rows.

## What today's gold table adds

In Databricks the raw archive became Delta tables in three stages:

- **Bronze:** 5,357 messages, unchanged.
- **Silver:** 5,354 rows, one per `event_id`. It maps `occurred_at` to `event_time` and `carrier_code` to `carrier`, so the version 2 events are kept. Only 3 rows were removed.
- **Gold:** the same reliability query a third time. There is no empty row, and the 3 lost arrivals are back with their carriers: HRZ on 3 December is 81 instead of 79, and ORS is 66 instead of 65. Every other row matches. **Gold is the first of the three tables that is correct**, and the one I would show Greenleaf's exec.

Time travel: I overwrote silver with ATL's events only (825 rows), then read version 0 back and restored it (5,354 rows). The Delta log makes the mistake cheap to undo.

A first model (565 arrived ocean shipments, 44% delayed), trained on what is known at booking:

| Run | Accuracy | Balanced accuracy | Always "on time" |
| --- | --- | --- | --- |
| Lane only | 0.606 | 0.590 | 0.559 |
| Lane + carrier | 0.735 | 0.725 | 0.559 |

Lane alone barely beats the baseline. Adding the carrier lifts accuracy by 13 points. This matches `docs/metrics.md`, where carrier choice (ATL, NWL) drives most misses. The model is useful for a shipper choosing a carrier before booking, not for ops, who already see delays on shipments at sea.

## Lakehouse or BigQuery for Greenleaf?

**Where a lakehouse fits:** keeping the raw archive as open-format tables with a history, refining it in stages, undoing mistakes with time travel, and training models next to the data. The bronze/silver/gold split is also where the schema_version 2 fix belongs: once, in silver, rather than in each path.

**Where it doesn't:** Greenleaf is small (a few thousand events a week) with a $100 budget. BigQuery is already the serving layer for both paths, needs no cluster, and the ops view and carrier scorecard are plain SQL. A second platform means a second bill, a second place to manage access and a copy of the data to keep in sync.

**My choice:** stay on BigQuery for Greenleaf, as in ADR 001, but adopt the lakehouse ideas there: a raw table that is never changed, a cleaned silver view that handles both schema versions and duplicates, and gold tables built from it. Revisit Databricks if Greenleaf wants machine learning as a product, such as delay predictions at booking.
