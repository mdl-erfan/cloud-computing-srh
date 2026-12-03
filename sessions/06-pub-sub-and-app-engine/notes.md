# Session 6 notes

## Planned
- The rest of the course: the new schedule for weeks 3 to 5.
- How you're marked: attendance, your project (platform and redesign), and the board.
- Recap of session 5: Kafka.
- Where today fits: air events through a webhook and Pub/Sub, into BigQuery.
- Publish and subscribe: the idea, and how it differs from Kafka.
- Air is a different kind of freight.
- What's a webhook?
- Serverless compute, App Engine, and App Engine or Cloud Run.
- Pub/Sub: topics and subscriptions, and three ways to read.
- Acks, redelivery and dead letters.
- Duplicates: count on the event ID.
- Ordering keys and seek.
- Kafka or Pub/Sub?
- In industry: managed by default.
- Workshop: air events through Pub/Sub.

## What we covered

### The rest of the course
- This week is heavy on theory: four sessions, on Pub/Sub and App Engine, Dataflow, Spark on Dataproc, and Databricks. By Friday all the theory is done. Dataflow, Dataproc and Databricks are three different things you can change in your architecture; it's rare to have all three.
- There's no session on Monday 7 December. Use the time to catch up on this week.
- Next week is practical. Wednesday covers production readiness: pipelines, and making your platform ready for production. The rest of Wednesday is the project lab, open time to finish building your platform. Break things and rebuild them: each workshop can be spun up and destroyed on its own.
- Thursday 10 December is the evolution brief, released at the start of the session. It describes a change for your customers that should make you change your architecture. Thursday and Friday are for working out your redesign, talking it through with each other and with Shyam, and writing your report.
- Hand in your fork by the end of Sunday 13 December: code, report and any prompts you used. That gives Shyam time to review before the board.
- The board is Monday 14 and Wednesday 16 December. Friday 18 December is a recap, and a session on AI and what it changes about everything in the course.
- Every session from now on is recorded.

### How you're marked
- 10% attendance, 55% your project, 35% the board. The details are in [project/marking.md](../../project/marking.md).
- Your platform (40%) is the one you build workshop by workshop for your launch customer. The redesign (15%) is how you change it after the evolution brief: what you decide, and what you assume.
- As you go through the workshops, write down each decision you make and why. It makes the report much easier.
- The report is at most 4 pages. Quality over quantity: grammar isn't marked. What counts is the decisions you made, why you made them, and your architecture. Write it like your ADRs, with a section on the redesign.
- At the board, what matters most is that you can tell the story of what you chose and why, for your customer, and answer questions such as "why Kafka rather than Pub/Sub for this data?". An architecture board mainly cares about cost to build and run, how well it solves the problem, and security.
- At the board you each get 15 minutes: a 10-minute presentation of your platform and your redesign, then 5 minutes of questions. Present however you like: slides, a document or your diagrams. A demo is optional; boards in industry usually see a presentation or a document to read beforehand, not a demo.
- With 15 minutes each, the board doesn't fit in two sessions. After class it was split as shippers 1 to 3 on Monday 14, 4 to 6 on Wednesday 16, and 7 at the start of Friday 18 December.
- The board's 35%: 5% your presentation, 10% explaining your design, 10% handling the what-if questions (from Shyam and from the other students), 10% defending your redesign.

### Recap: Kafka
- Kafka is one big log. Events are added in order, and each consumer reads from its own position.
- Keys and partitions spread the data across brokers. With three brokers holding copies, losing one doesn't lose your data.
- It's resilient, powerful and expensive. Use it when consumers need data within seconds.

### Publish and subscribe
- The old way is request and response: service A asks service B for data. B must always be up and must know about A, and adding a service C changes both. It doesn't scale.
- With publish and subscribe, a source publishes to a topic, and every subscriber gets the events. This is event-driven design, and most companies now build applications this way too, not just data platforms.
- Each part only knows its neighbour. The source just publishes; subscribers ask the team that owns the topic for a subscription. Teams don't wait on each other.
- Two philosophies. Kafka stores the data first and lets each consumer read it when it wants: a library, where the book stays on the shelf and each reader keeps a bookmark. Pub/Sub delivers first: a post office, where each subscriber gets its own copy and has to sign for it.
- The trade-off: Pub/Sub is cheaper and lighter, but you build more of the logic yourself, mainly around acknowledgements.
- A common pattern is to publish only metadata, such as "event at 12:00, 5 files", and keep the raw data in storage. The subscriber checks the 5 files are there. If they aren't, it doesn't ack, and you raise an alert.

### Air and ocean
- Ocean freight sits at sea for about five weeks; air freight moves in hours. They need different time scales.
- In this course ocean events go to Kafka and air events to Pub/Sub. It could be the other way round; it depends on what you need. There's usually much more ocean data than air data.

### Webhooks and integrations
- Data providers already have their own ways to send you data: Excel spreadsheets (common in shipping), APIs, database pushes or SFTP drops.
- A webhook is a URL you publish. The airline calls it with each event, and your service replies to say it got it.

### Serverless: App Engine and Cloud Run
- Serverless compute: you upload your code, and Google runs it. It starts instances when requests arrive and stops them when traffic stops, so you pay only while it runs.
- It takes a moment to start, so it isn't ideal for things that need an instant response, such as a user interface. For ingestion it's fine.
- It's the cheapest way to run a data architecture. Many companies start here and move to containers or Kubernetes when it isn't enough.
- If you build your own application, consider starting on serverless: cheap, scalable, and fine at low traffic.
- Cloud Run grew out of App Engine and is where Google is putting its effort. Cloud Run also has jobs for larger batch work. Either works for today; in your own architecture, Cloud Run is usually the better choice.

### Topics, subscriptions and reading
- The webhook publishes air events to a topic. Each subscription gets its own copy of every message.
- Add a debug or ops subscription of your own. You rarely control the sources, so your own checks are how you see each part of the pipeline working.
- Lots can go wrong in ingestion: bad data, the webhook can't reach your service, the service runs out of memory or runs the wrong Python version, it can't publish, or BigQuery can't be written to. Shyam runs an automated test through every stage of his pipelines: it defines what should happen at each step, not how. It can be as simple as "an event sent to the webhook every hour shows up in BigQuery within 5 minutes". Monitoring is next week; think now about what your customer would want monitored.
- Three ways to read: pull, push, or a BigQuery subscription.
- Push is usually better: data moves through as soon as it arrives, and you don't run a scheduler for polling (and monitor that scheduler). You'll still meet scheduled pulls, especially in older companies. Pull also makes sense when a source limits how often you can call it, say 10 times a day.

### Acks, duplicates and replay
- A subscriber acknowledges each message. If it doesn't ack before the ack deadline, Pub/Sub sends the message again. A subscriber that never acks gets the same messages over and over, which wastes compute.
- With a BigQuery subscription, Pub/Sub writes to the table and handles the acks for you. With your own code, you ack yourself.
- Pub/Sub can deliver a message more than once, so deduplicate. Ask every source to send a unique ID, and give each event your own ID when it lands, so you have two ways to spot duplicates. Count on the event ID, not on the data inside the event.
- Deduplicating means reducing repeated copies of an event to one. Raw data often has duplicates; one of the first steps after the raw layer is to remove them, then build aggregations. If you don't do it consistently across your architecture, your numbers come out wrong.
- Seek rewinds a subscription, so you can replay data through your pipeline. Handling corrupt data, and events that must stay in order, comes on Wednesday.

### Kafka or Pub/Sub?
- Kafka on GKE is more to run, but gives you more control. Kafka is cloud-agnostic; Pub/Sub ties you to Google. Most clouds have their own equivalent.
- Tip (not examined): keep your subscriber code independent of where it reads from. Split it into modules, for example read, deduplicate and write, so moving cloud or adding a database means changing one module. AI coding tools often choose the module boundaries badly.
- Most companies start with Pub/Sub because it's cheaper, and move to Kafka only if they need to. Nothing in shipping moves fast enough to need Kafka; even ship and plane positions can be handled with Pub/Sub. Shyam's own company ingests a lot of data this way.

### Workshop
Create the topic, subscriptions and table with Terraform, deploy the webhook on App Engine, send air events, and see them in BigQuery. Then pull from the debug subscription, count duplicates on `event_id`, and replay with seek. If you haven't done the Kafka workshop yet, do that first. The steps are in [workshop.md](workshop.md).

## Corrections to the recording
- **Dataflow isn't a semantic layer.** It's Google's service for running stream and batch pipelines (Apache Beam). A semantic layer is one shared definition of your metrics on top of your data.
- **Kafka and Pub/Sub are both the fast path.** Today isn't the "publish and subscribe part" of the Kafka architecture: both sit in the speed layer, side by side. Ocean events go through Kafka, air events through Pub/Sub.
- **Pub/Sub is fast too.** It delivers in well under a second and handles very high volumes, so it isn't only for data that arrives hourly. The differences from Kafka are cost, how much you run yourself, replay (7 days on your topic, against 30 on your Kafka topic), and ordering. Pub/Sub itself is fully managed; the serverless part is what sits around it, such as your webhook on App Engine.
- **Acks are about delivery, not order.** An ack tells Pub/Sub a message has been handled. Order comes from ordering keys: the webhook uses the shipment ID, so each shipment's events arrive in order.
- **Ack deadlines apply to pull too.** On a pull subscription you ack explicitly (`--auto-ack` in the workshop), and the deadline is 20 seconds. On a push subscription, a success response from your endpoint is the ack.
- **Kafka doesn't guarantee each event once by default.** Consumers can see the same event again, for example after a restart, so you deduplicate on the event ID with Kafka too. Exactly-once in Kafka needs idempotent producers and transactions. Pub/Sub also has an exactly-once option for pull subscriptions.
- **App Engine isn't being withdrawn.** It's still supported, but new features go into Cloud Run. It also doesn't scale without limits: there are quotas, and you can cap the number of instances.
- **A webhook is a URL the provider calls when something happens.** You don't keep a connection open: each event is a separate HTTP request from the airline to your service.

## Questions from the room
None.
