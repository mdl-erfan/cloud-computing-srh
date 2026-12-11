# Workshop: Evolution brief

**Time:** the whole session after a short introduction, on your own, mostly on paper and in your fork. Nothing needs to run on Google Cloud today: leave the cluster at zero nodes.

Your company has raised money, and your platform has to grow up. The [evolution brief](brief.md) has six changes for everyone and two for your launch customer. You don't build the new platform: you design it, cost it, and plan the move. Today you get the first version of each part; tomorrow's redesign lab finishes it.

Ask as you go. Arguing about a design with someone else with the same launch customer is a good use of the time, as long as you each write your own.

```bash
cd ~/cloud-computing-srh && git pull upstream main
mkdir -p docs/redesign
cp sessions/11-evolution-brief/starter/impact.md sessions/11-evolution-brief/starter/migration-plan.md docs/redesign/
```

## 1. Read the brief (15 min)

Read [brief.md](brief.md) twice: once to the end, then again with your own architecture diagram next to it. Mark every place a requirement touches something you've built.

Note anything you'd ask the company before you design it. Real briefs leave things out; say what you assumed, and put it in your report.

## 2. Impact (20 min)

Fill in `docs/redesign/impact.md`: one row per requirement.

- **What it touches:** the services and tables in today's platform.
- **Keep, change, add or remove.** Most of your platform should survive. Change what the requirement needs, and keep the rest.
- **Priority:** now, later or push back. The brief says you can't do all of it within budget, so some must wait, and you may refuse one, with a reason.

Then write down at least two places where requirements pull against each other, and what you decided. There's one in every brief: deletion within 30 days, against a raw archive you've never touched.

## 3. Your redesigned architecture (30 min)

Draw version 2 of your diagram, starting from your current one. Make what changed easy to see: a different colour, or a short list beside it.

Check it against your impact table: every "change" or "add" is on the diagram, and nothing on the diagram lacks a reason.

Save it next to your current diagram, as `docs/architecture/v2.png` or `v2.md` (the Mermaid version from [architecture/](../../architecture/)).

## 4. The biggest change, as an ADR (20 min)

Pick the change with the most consequences, often multi-tenancy or staying up, and write it as an ADR with the [template](../../project/adr-template.md), numbered after your last one in `docs/adr/`.

Name the options you rejected. "One dataset per shipper or one shared table with a `shipper_id` filter" is a real decision with a real cost; "use BigQuery" isn't.

## 5. Cost at 25 shippers (20 min)

Add a section to `docs/cost-estimate.md` from session 10:

| Part | Shared or per shipper | Per month, all 25 | Per shipper |
|---|---|---|---|
| | | | |
| **Total** | | | |

- **Shared** parts, such as a cluster or a pipeline, are split 25 ways. **Per-shipper** parts, such as storage and queries, grow with each one.
- Compare the per-shipper total with half your launch customer's budget: that's now the average per shipper.
- Then cost the 26th shipper: only what it adds.

## 6. A first migration plan (15 min)

Outline `docs/redesign/migration-plan.md`: the phases, what keeps running during each, how you check that nothing was lost, and how you'd undo a phase that goes wrong. Your raw archive is what makes this possible: you can rebuild almost anything from it.

Tomorrow you finish it.

## Checkpoint

Your fork contains a first version of:

- `docs/redesign/impact.md`, with every requirement and a priority
- your v2 diagram in `docs/architecture/`
- one new ADR in `docs/adr/`
- a cost at 25 shippers in `docs/cost-estimate.md`
- an outline of `docs/redesign/migration-plan.md`

```bash
cd ~/cloud-computing-srh
git add docs/
git commit -m "Session 11: first redesign"
git push origin main
```

## Stretch

- **Prove one piece.** Build the smallest version of one change, such as a raw-archive layout with one prefix per shipper and a script that deletes one shipper's data, or a benchmark query that hides lanes with too few shippers. If you build it, hand it in.
- **Draft section 5 of your report** from your impact table and your ADR.

## Teardown

Nothing runs today. If you started anything for a proof of concept, switch it off before you leave.

```bash
gcloud dataflow jobs list --region europe-west3 --status=active   # empty
gcloud dataproc clusters list --region europe-west3               # empty
```

## If something goes wrong

- **Part of your platform still doesn't work:** redesign from the design you intended, and say in your report what didn't work and what you'd have done. Getting it working is still worth doing tomorrow.
- **Two requirements contradict each other:** that's on purpose. Decide, write it in your impact table, and be ready to defend it at the board.
- **The brief doesn't say something you need:** make an assumption, write it down, and design for it. If it changes everything, ask Shyam.
- **Your cost comes out far over budget:** check which parts you counted as per shipper that are really shared. If it's still over, that's your answer: say what you'd cut, or what you'd tell the company.
