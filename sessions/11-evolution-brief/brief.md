# Evolution brief

Your company has closed its first funding round. The investors backed one promise: the platform you built for your launch customer becomes the product, sold to many shippers. The sales team has already signed more.

You don't have to build the new platform. You design it properly, cost it, and plan how to get there from what you have today, without losing data. Then you defend it at the board.

## What changes for everyone

### 1. From one shipper to 25

Over the next six months the company onboards 24 more shippers, so the platform serves 25. Expect about four times today's events, and more shippers on every lane.

- **Each shipper sees only its own data.** No shipper may ever see another's shipments, rates or results, including in a shared table or dashboard.
- **Any shipper can leave.** When a shipper ends its contract and asks, delete all of its data within 30 days, wherever it is. Today that includes your raw archive, which so far you've never changed or deleted.
- **Onboarding a shipper is routine.** Adding the 25th shipper must not need a redesign: say what you'd run or change, and how long it takes.

### 2. Cost per shipper

The company now prices the platform per shipper, so it needs to know what each one costs to serve.

- **Your budget changes meaning.** One platform serving many shippers should make each one cheaper to serve. So the average the platform may cost **per shipper**, across all 25, is **half your launch customer's budget**. Shared parts are split between them.
- **Show the cost of one more shipper:** what the 26th adds to the monthly bill.

### 3. Staying up

Shippers now pay for a service, and the contracts promise it. **The ops view is available 99.5% of every month.** That's under four hours of downtime a month, in total.

- **One zone going down must not take the platform down.** Today your cluster runs in one zone.
- **Losing a whole region costs at most one hour of data,** and you can say how long it takes to come back.

### 4. A bigger team

The money hires five engineers, and they'll all work on your platform.

- **Separate environments.** Nobody tries a change on the platform shippers use: there's somewhere to test first.
- **Nothing in production changes by hand.** Every change goes through a pull request and a pipeline, including Terraform. That means your Terraform state can't stay in files in one person's Cloud Shell.
- **Anyone can be on call.** When an alert fires at 3 a.m., whoever gets it knows what to check, without asking you.

### 5. An API for shippers

Larger shippers want your data in their own systems, not only on a screen.

- **Each shipper can pull its own shipment status and carrier reliability** through an API, authenticated, and only ever its own.
- **One shipper's heavy use must not slow down the others.**

### 6. A market benchmark

This is what the investors are paying for. **Every shipper can see how its carriers perform against the average across all shippers on the same lanes.**

- **No shipper may learn anything about another.** A lane with only one or two shippers on it can give them away: decide when a benchmark is safe to show.
- The benchmark is refreshed daily.

Your launch customer's freshness and reliability targets stay as they are, unless its own requirement below changes them.

**You can't do all of it equally well within budget.** Decide what comes first, what comes later, and what you'd push back on. Say so in your ADRs: that's part of the design.

## What changes for your launch customer

Two requirements each.

### SHP01 · Alpine Outdoor

Alpine is moving to quarterly contracts and wants a cheaper service. **Budget down to $15 per shipper per month. In return, freshness relaxes to 1 hour.** Decide what you'd stop running, and what Alpine loses.

**Also: Alpine starts shipping by rail from China to Europe.** Two new rail lanes, CNCKG → DEDUI and CNWUH → DEHAM. The rail operators don't stream anything: each sends a CSV file of the week's movements by SFTP every Monday.

### SHP02 · Nordic Home

Nordic Home plans its store openings around arrivals and wants to see delays coming. **Every morning, a predicted arrival date for each open container, with how accurate last month's predictions were.** Its planners will act on these predictions, so they must know when to trust them.

**Also: a quarterly carrier scorecard.** On-time performance per carrier per lane, sent to Nordic Home's buyers each quarter. Once a scorecard is sent it never changes, even if late events arrive afterwards, and any scorecard from the past can be produced again exactly as it was sent.

### SHP03 · Brightwave Electronics

Product launches bring bursts. **For 48 hours around each launch, Brightwave's air traffic is 20 times normal, and a delay on a launch lane must reach its team within 2 minutes.** Outside launches, nothing changes, and neither does the budget.

**Also: launch shipments are secret until launch day.** Only five named people at Brightwave may see them, and nobody at your company may see them either, except whoever is on call when something goes wrong.

### SHP04 · Greenleaf Foods

Greenleaf is fitting its refrigerated containers with sensors. **Each container sends a temperature reading every minute while it's at sea, and a reading outside the safe range must reach the warehouse team within 60 seconds.** Keep the readings for a year, for claims.

**Also: tell the right warehouse when a vessel slips.** When a vessel carrying Greenleaf's containers is expected more than 12 hours late, a message goes to the team at the destination warehouse within 5 minutes, and only to that team.

### SHP05 · Vertex Auto Parts

Vertex's factories want to act before a production line stops. **Every day, a list of ocean shipments at risk of arriving late, each with the air lanes that could replace it.** The list has to combine ocean and air data, which today live in separate parts of your platform.

**Also: feed Vertex's own system.** Every night, a file of every open shipment's status, in the format Vertex's ERP expects, delivered to Vertex's SFTP server. If Vertex changes the format, it gives you a month's notice.

### SHP06 · Coastline Fashion

Coastline wants its 40 merchandisers to answer their own questions. **Self-service dashboards on spend and reliability, refreshed hourly, without raising the budget.** Every refresh costs something; decide how much each one may cost.

**Also: three years of history.** Coastline's merchandisers want trends across three seasons, so keep three years of events and spend, still within the same budget. Most of it will hardly ever be read.

### SHP07 · Helix Pharma

Helix is audited under pharmaceutical rules (GDP). **Keep every event, and every change to every figure you report, for 7 years, and be able to show an auditor where any number came from.** Nothing reported may be changed without a record of who changed it and why.

**Also: a person must answer.** When a temperature-controlled shipment is delayed, a named person on call must acknowledge it within 10 minutes, day or night. If nobody does, it goes to the next person on the list.

## What you hand in

As in [project/marking.md](../../project/marking.md), in your fork, by Sunday 20 December:

- an updated architecture diagram;
- an ADR for each major change;
- a cost estimate: per shipper at 25 shippers, and what one more shipper adds;
- a migration plan: how you get from today's platform to the new one without losing data;
- section 5 of your report.

You present the redesign at the board with your diagram. You don't have to build it. If you build one changed piece as a proof of concept, hand it in with the rest.
