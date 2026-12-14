# Session 6: air events through Pub/Sub

## Webhook

URL: https://srhuni.ey.r.appspot.com

Response to an `OCEAN` event sent to `POST /events`:

```
HTTP/2 400
{"error":"mode must be AIR, got 'OCEAN': send ocean events to Kafka"}
```

## Duplicates (step 6)

Run over the last 60 minutes, so it covers both generator runs and one test event.

| messages | pubsub_message_ids | distinct_events |
|---|---|---|
| 401 | 401 | 379 |

22 messages were duplicates. Each got its own Pub/Sub message ID, so only `event_id` can identify them.

## Pub/Sub or Kafka for air events?

Greenleaf Foods (SHP04) ships by ocean only, so this applies if it starts shipping by air. I would keep Pub/Sub.
Cost and effort: there are no brokers or cluster to run, and charges follow the small volume, which suits a $100 monthly budget (ADR 001).
Ordering: an ordering key per shipment keeps each shipment's events in order, which is all the ops view needs.
Replay: seek works only within retention that was set up beforehand (7 days here), so older history has to come from stored copies, not from Pub/Sub.

## Freshness: measured

11 December 2026: I published 5 test events to `air-events` and polled `freight.air_events_raw` once a second until each appeared, through the Pub/Sub BigQuery subscription (no Dataflow, no Kafka).

| Test | Seconds until visible in BigQuery |
|---|---|
| 1 | 4 |
| 2 | 3 |
| 3 | 2 |
| 4 | 3 |
| 5 | 3 |

**Average 3 s, worst 4 s, against Greenleaf's 60-second target.** The times include each `bq query` call (1 to 2 s), so the real delay is a little lower. Not included: the ops view's own query (1 to 3 s) and the time before an event reaches Pub/Sub, which is outside the platform. Five events at low volume is a small sample; under load I'd rely on the freshness alert from session 10.

The test also fired that alert: it was watching `air-events-dataflow`, which nothing reads because Greenleaf's design has no Dataflow. I pointed the alert at `air-events-to-bigquery`, the path Greenleaf actually uses.
