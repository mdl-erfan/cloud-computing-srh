# Session 7: speed layer on Dataflow

## What the pipeline does

1. **Read:** ocean events from Kafka and air events from Pub/Sub, joined into one stream.
2. **Archive:** every message exactly as it arrived, good or bad, in files per 5 minutes in the raw bucket.
3. **Parse:** drop messages that are broken JSON, miss a required field or have an unknown event type.
4. **Deduplicate:** keep the first event per `event_id`, remembered for 10 minutes.
5. **Event time:** stamp each event with its own `event_time`, not the time it was processed.
6. **Live table:** append every good event to `freight.live_events`.
7. **Departures:** count departures per port per 5-minute window into `freight.departures_by_port`.

## Freshness

Greenleaf's target is 60 seconds. I measured `seconds_behind` = 30 shortly after launch (1,484 rows, 1,484 distinct event IDs, 252 of them air). This is a single reading of the age of the newest event, not a guarantee for every event.

## One change for Greenleaf

Add an output for `DELAYED` events of shipper `SHP04`, because its warehouse teams re-plan when a vessel slips; departure counts per port do not tell them that.

Note: ADR 001 rejects an always-on Dataflow job on cost. This workshop job is run for the session and drained afterwards.
