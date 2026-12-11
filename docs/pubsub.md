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
