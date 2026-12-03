# Marking

| Component | Weight |
|---|---|
| Attendance | 10% |
| Project: your platform (40%) and its redesign (15%) | 55% |
| Individual performance at the board: questions on your project | 35% |

Every component is individual. There is no written exam.

## Your platform (40%)

The platform you build in the workshops, in your own Google Cloud project, for your launch customer. It's marked on:

- your repo: the README, your code and your Terraform;
- sections 1 to 4 of your report;
- your presentation at the board;
- how well it meets your launch customer's targets for freshness, reliability and budget.

## The redesign (15%)

In session 11 you get the evolution brief. You design your platform's response to it properly, but you don't have to build it all. Hand in:

- an updated architecture diagram;
- an ADR for each major change, using the [ADR template](adr-template.md);
- a cost estimate against your launch customer's budget;
- a migration plan: how you get from today's platform to the new one without losing data;
- section 5 of your report.

You present the redesign at the board with your diagram, so you don't have to build any of it. If you do build one changed piece as a proof of concept, hand it in with the rest.

## The board (35%)

| Criterion | Weight | What a strong answer looks like |
|---|---|---|
| Your presentation | 5% | Your presentation is clear, covers your platform and your redesign, and finishes on time. |
| Explains your design | 10% | You say why you made each choice, and what you rejected and why. |
| Handles what-if questions | 10% | You reason out loud about load, cost and change, instead of guessing. |
| Defends your redesign | 10% | You link each change to the new requirement, and you know its cost and its risks. |

Each criterion is scored on four levels: missing, partial, solid and excellent.

### Your 15 minutes

| Part | Time | What you cover |
|---|---|---|
| Presentation | 10 min | Your platform: what you built for your launch customer, why, and how it meets their targets for freshness, reliability and budget. Then your redesign: your updated diagram and what changed. |
| Questions | 5 min | The six questions below, then follow-ups. |

Present in whatever format you like: slides, a document or your diagrams. A live demo is optional. If you include one, wake your cluster and start your producers before the board starts (a GKE node takes about 10 minutes to wake), and have screenshots ready in case the network fails.

### Who scores

Your board is the other students with your launch customer, plus me. I score all four criteria, and so does each of your peers, on the same four levels. Each peer also writes one line on why. Your board mark is 80% my score and 20% the average of your peers' scores. Peers score on their own, and nobody sees anyone else's scores.

### The questions

Each board covers these six questions. Your peers ask them; I add follow-ups. You don't get them in this order, and they're worded to fit your design.

**Explains your design**

1. Take one event from where it arrives to where your launch customer sees it. Which service touches it at each step, and why that one?
2. Pick one choice you made, such as Kafka or Pub/Sub, Lambda or Kappa, or a machine size. What did you reject, and why?

**Handles what-if questions**

3. Your launch customer's volume goes up ten times. What runs out first, and what do you change?
4. This month's bill comes in 30% over budget. What do you cut first, and what does your launch customer lose?

**Defends your redesign**

5. Which parts of your redesign answer the new requirement? What did you change, and what did you keep?
6. How do you get from today's platform to the new one without losing data, and what does it cost each month?

Follow-ups can be about anything you hand in, including your prompts: be ready to show one and say what you changed in the output.
