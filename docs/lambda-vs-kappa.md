# Lambda or Kappa: carrier reliability per day

Built on 3 December 2026, both ways, with the same query (docs/reliability.sql).

| | Lambda: batch job | Kappa: replay |
| --- | --- | --- |
| How long to rebuild the table? | About 12 minutes: about 4 to create the cluster, 7.5 for the Spark job | About 7 minutes from job creation until all rows were written, then seconds for the BigQuery query. The drain took longer; the job ended after 16 minutes |
| What does it cost to run? | One e2-standard-4 Dataproc node for about 25 minutes | One e2-standard-2 Dataflow worker for about 16 minutes, and Kafka on GKE has to keep the log |
| How much code to maintain? | About 110 lines (SQL, Spark job, submit script) | About 390 lines (streaming pipeline, SQL, scripts), but the pipeline is already needed for the live view |
| Do the tables match? | 12 carrier and day rows are identical. Batch has one extra row with no carrier and no date (3 arrivals) | The 12 rows only |

Cost is given as machine time, not euros: I did not read it from the billing report.

## Why they differ

A second carrier feed started today with schema_version 2. It renamed event_time to occurred_at and carrier to carrier_code.

- Batch keeps these events, but the query reads the old names, so its 3 arrivals have no carrier and no date.
- The replay drops them: parse_event requires event_time. Nothing reports this.
- Checked against the raw archive: 5,057 ocean messages, 4,951 in replay_events. The missing 106 (103 distinct) are all schema_version 2.

Neither table is correct. The 3 arrivals belong to HRZ (2) and ORS (1) and are missing from those carriers in both tables. So matching rows did not mean right rows.

## My choice for Greenleaf (SHP04)

I would keep the batch path for the reliability table.

- Greenleaf needs this analysis daily, not live.
- The raw archive keeps every message as it came, so the table can be rebuilt after a fix. The Kafka log here only keeps 30 days.
- The problem showed up as a visible empty row. In the replay it was silent.
- Computing the table needs only the archive. Here the live pipeline still writes that archive, so it is not free of streaming.

What I give up: the logic for reading events now exists twice (pipeline and batch), and this batch run was slower than the replay.

This fits ADR 001 (lean Lambda). That ADR uses a BigQuery scheduled query instead of Dataproc, which I would still prefer at this data size; I did not build or test that today.

## To fix next

- Map schema version 2 to the old field names in both paths, and rebuild.
- Count and report dropped messages instead of dropping them silently.
