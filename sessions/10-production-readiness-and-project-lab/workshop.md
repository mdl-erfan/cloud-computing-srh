# Workshop: Production readiness and project lab

**Time:** about 45 minutes for part 1, then the rest of the evening for your project. On your own, in Cloud Shell and on GitHub. Nothing needs to run for part 1: leave the cluster at zero nodes.

So far you've built a platform that works when you're watching it. Production means it keeps working when you aren't. Today you add the three things a team expects before it calls something production:

- **A CI pipeline.** Every change is checked by a machine before it reaches `main`.
- **An alert.** If the platform stops being fresh, someone hears about it before your launch customer does.
- **A budget.** You know what the platform costs, and you hear when it's heading over.

Then you use the rest of the evening to get your project ready for Thursday's evolution brief.

## Part 1: production readiness

### 1. Get today's files (2 min)

```bash
cd ~/cloud-computing-srh && git pull upstream main
cd sessions/10-production-readiness-and-project-lab/starter
ls
```

`ci.yml` is the pipeline, the `.tf` files are the alert, dashboard and budget, and `cost-estimate.md` is a template for your report.

### 2. A CI pipeline for your fork (20 min)

CI (continuous integration) means a machine checks every change you push. Yours runs on GitHub Actions and does two jobs on a fresh machine each time:

- **terraform:** is every `.tf` file formatted, and does every Terraform folder in your repo validate?
- **python:** do the generator's tests and your session 7 pipeline tests pass?

This is CI only. **CD** (continuous delivery) would go one step further and deploy every green merge: run `terraform apply`, push the image, relaunch the job. Yours can't yet, for two reasons. Your Terraform state lives in files in Cloud Shell, where GitHub can't see it, so it first has to move to a Cloud Storage bucket that both can reach. And CI needs a way into your project without a key in GitHub (the last stretch task). Until then you still deploy by hand, from a green `main`.

**Give your token one more permission.** GitHub won't accept a workflow file from a token that isn't allowed to change workflows. On GitHub go to **Settings → Developer settings → Personal access tokens → Fine-grained tokens**, open the token you made in session 3, and under **Repository permissions** set **Workflows** to **Read and write**. Save. The token itself doesn't change, so you paste the same one as before.

**Add the pipeline:**

```bash
cd ~/cloud-computing-srh
mkdir -p .github/workflows
cp sessions/10-production-readiness-and-project-lab/starter/ci.yml .github/workflows/ci.yml
git add .github
git commit -m "Session 10: CI"
git push origin main
```

**Switch Actions on.** GitHub turns Actions off in a fork until you say otherwise. Open your fork on GitHub, click the **Actions** tab, and click **I understand my workflows, go ahead and enable them**. Then push once more so it runs:

```bash
git commit --allow-empty -m "Run CI" && git push origin main
```

Open **Actions** and watch the run. It takes about a minute. Both jobs should go green.

If **python** is red, read the failing test's name. Most often it's a session 7 TODO you didn't finish, or finished but never committed. That's CI doing its job: fix it, then check it in Cloud Shell before you commit and push:

```bash
source ~/beam/bin/activate              # pytest is in the environment from session 7
cd ~/cloud-computing-srh/sessions/07-dataflow/starter/pipeline
python -m pytest tests -q
```

**Now break it on purpose,** the way changes reach `main` in a real team: on a branch, through a pull request.

```bash
git checkout -b try-ci
sed -i 's/^  dataset_id = var.dataset_id/dataset_id = var.dataset_id/' sessions/08-spark-on-dataproc/starter/main.tf
git commit -m "A badly formatted change" sessions/08-spark-on-dataproc/starter/main.tf
git push origin try-ci
```

Naming the file commits only that file. Earlier workshops left other files changed in your copy, such as the project ID session 8 wrote into `producers.yaml`, and they don't belong in this change.

On GitHub, open a pull request from `try-ci`. **Check the base:** GitHub suggests the course repo first. Change **base repository** to your own fork, base `main`. After a minute the pull request shows a red cross on **terraform**. Open it: the diff in the log shows the line Terraform wanted indented.

Fix it the way you would at work, and push again to the same branch:

```bash
terraform fmt -recursive
git status --short                              # what fmt changed
git commit -m "terraform fmt" sessions/08-spark-on-dataproc/starter/main.tf
git push origin try-ci
```

The pull request goes green. Merge it on GitHub, then bring your copy up to date:

```bash
git checkout main && git pull origin main
```

### 3. An alert and a dashboard (15 min)

Your launch customer has a freshness target. The first sign it's about to break is in Pub/Sub: if nothing reads the air events, they wait in `air-events-dataflow`, and the oldest one gets older every minute. The alert watches exactly that.

Fill in your settings:

```bash
cd ~/cloud-computing-srh/sessions/10-production-readiness-and-project-lab/starter
cp terraform.tfvars.example terraform.tfvars
gcloud billing projects describe $(gcloud config get-value project) --format='value(billingAccountName)'
```

The last command prints `billingAccounts/` and then your billing account ID. Edit `terraform.tfvars`:

- `project_id`, `alert_email` and `billing_account` (the ID only, without `billingAccounts/`).
- `alert_after_minutes`: **TODO.** Look up your launch customer's freshness target in [project/shippers.md](../../project/shippers.md) and set the alert below it, so you hear before you break it. The shortest that works is 1: Pub/Sub reports once a minute.
- `monthly_budget`: your launch customer's budget, in dollars (step 4).

`terraform.tfvars` is in `.gitignore`, so your email stays out of your repo.

```bash
terraform init
terraform apply
```

It creates six things: two APIs switched on, an email channel, the alert, a dashboard and the budget. Open the dashboard link it prints.

**Fire the alert.** Nothing is reading the subscription today, so one test event is enough. First clear anything left over, then publish, and shorten the alert to 3 minutes so you don't wait long:

```bash
gcloud pubsub subscriptions seek air-events-dataflow --time=$(date -u +%Y-%m-%dT%H:%M:%SZ)
gcloud pubsub topics publish air-events --message='{"test": "alert drill"}'
terraform apply -var alert_after_minutes=3
```

Watch the right-hand chart on the dashboard climb towards the alert line. The metric reaches Cloud Monitoring a few minutes late, so the chart shows nothing at first: that's normal. About 10 minutes after you publish, an email arrives and **Monitoring → Alerting** shows an open incident. Read the email: it says what to check first, because the alert's `documentation` block says so. Do step 4 while you wait.

Then clear it, and put your own threshold back:

```bash
gcloud pubsub subscriptions seek air-events-dataflow --time=$(date -u +%Y-%m-%dT%H:%M:%SZ)
terraform apply
```

The incident closes by itself within a few minutes. The seek also means your pipeline never sees the test event.

### 4. A budget and a cost estimate (10 min)

The budget was created in step 3. Find it in **Billing → Budgets & alerts**. It emails you at 50% and 90% of your launch customer's budget, and when you're on track to go over it by the end of the month. A budget doesn't stop anything; it only tells you.

It leaves out your free-trial credits on purpose: with them counted, your spend looks like zero. If your billing account is in euros, the budget is in euros too. Use the dollar figure anyway; it's close enough.

**Expect an email soon, probably today.** Google checks budgets a few times a day. If your spend so far this month, without credits, puts you on track to pass the budget by the end of the month, you get "100% of budget expected to be reached". You haven't been charged anything extra and your credits still pay the bill; the budget is doing its job. Read it as the first answer for your cost estimate: at this rate, your platform costs more than your launch customer pays.

Now find out what your platform has really cost. In **Billing → Reports**, pick your project, set the dates from 16 November to today, group by **Service**, and untick **Credits** under **Savings**. Copy the template and fill in the first table:

```bash
cd ~/cloud-computing-srh
cp sessions/10-production-readiness-and-project-lab/starter/cost-estimate.md docs/
```

The second table is the one that matters for your launch customer: the workshops switch everything off at the end, but a production platform runs every hour of the month. You finish it in the project lab.

## Part 2: project lab (the rest of the evening)

On Thursday you get the evolution brief, and from then on you work on the redesign. Get your platform into shape before then. Work down this list, and ask when you're stuck:

- [ ] **It runs.** Every part your launch customer needs works end to end in your project. If a part is broken, fix it today.
- [ ] **CI is green on `main`.**
- [ ] **Everything is in code.** List anything you created by hand in the console. Put it in Terraform, or write down in your README why not.
- [ ] **Your README** says what the platform does for your launch customer, shows your architecture diagram, and lists how to deploy it from scratch: which Terraform folders and scripts, in what order. Then how to switch it off.
- [ ] **Your ADRs** in `docs/adr/` cover each big decision you made: Kafka or Pub/Sub, Lambda or Kappa, BigQuery or Databricks, and anything else you chose.
- [ ] **`docs/metrics.md`** has your latest reliability results against your launch customer's targets.
- [ ] **`docs/cost-estimate.md`** is filled in: a month in production against the budget.
- [ ] **Your report**: sections 1 to 4 drafted, from the [report template](../../project/report-template.md).

## Checkpoint

Your fork contains:

- `.github/workflows/ci.yml`, with a green run on `main` and one merged pull request that went red, then green
- `docs/cost-estimate.md`, with at least the spend so far filled in
- A line in your README on how you'd hear that your platform has stopped being fresh, and at what threshold

```bash
cd ~/cloud-computing-srh
git add docs/ README.md
git commit -m "Session 10: production readiness"
git push origin main
```

## Stretch

- **Protect `main`.** In your fork's **Settings → Branches**, add a rule for `main` that requires the **terraform** and **python** checks to pass before a pull request can merge.
- **A second alert.** Add a condition on `dataflow.googleapis.com/job/system_lag`, so you also hear when the pipeline is running but falling behind.
- **Towards CD: `terraform plan` in CI.** Try it on this session's folder only. Plan needs two things CI doesn't have. Your state: move it to a Cloud Storage bucket with a `backend "gcs"` block and `terraform init -migrate-state`. And a way into Google Cloud: don't put a service account key in GitHub; look up **Workload Identity Federation**, which lets GitHub Actions sign in to your project without one. Once plan works on pull requests, running apply on merges to `main` is CD.

## Teardown

Nothing billable started today. The alert, the dashboard and the budget cost nothing: keep them.

```bash
gcloud dataflow jobs list --region europe-west3 --status=active   # empty
gcloud dataproc clusters list --region europe-west3               # empty
```

If you started anything in the project lab, switch it off before you leave, as in that session's teardown.

## If something goes wrong

- **`git push` says `refusing to allow a Personal Access Token to create or update workflow`:** your token doesn't have **Workflows: Read and write** yet. Add it (step 2) and push again.
- **Nothing happens in the Actions tab after a push:** Actions is still off in your fork. Click the enable button, then push again.
- **Your pull request appears on the course repo:** you left the base on `sham100768/cloud-computing-srh`. Close it, and open it again with your fork as the base.
- **terraform is red on a folder you didn't touch:** look for an `Error:` line under that folder's group in the log. `terraform validate` in that folder in Cloud Shell shows the same.
- **`terraform apply` fails on the budget with `billing.budgets.create` denied:** you're not an administrator on that billing account. Check the ID, or ask Shyam.
- **The alert never fires:** give it 10 minutes, then check that the right-hand dashboard chart climbs. If it stays at zero, your pipeline is still running and reading the events: drain it first.
- **The alert fires as soon as you apply:** old events were already waiting in the subscription. Run the `seek` command, and the incident closes in a few minutes.
- **No email:** look in your spam folder, and check `alert_email` in `terraform.tfvars`.
- **"100% of budget expected to be reached" straight after you apply:** that's the forecast warning from step 4, not a charge. Your spend this month is on track to pass your launch customer's budget. Put that in your cost estimate.
