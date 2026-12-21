# DevOps · Startup, run for real

This repository is the evidence that the **DevOps · Startup** example of [cyberpunk042/portfolio](https://github.com/cyberpunk042/portfolio) works end to end, on real infrastructure, by following its [tutorial](https://github.com/cyberpunk042/portfolio/blob/main/catalog/infrastructure/devops/startup/TUTORIAL.md) step by step.

It holds exactly what the tutorial's §2 copies: the [pipeline](https://github.com/cyberpunk042/portfolio/tree/main/catalog/pipelines/devops/startup) (`.github/workflows/ci-cd.yml`, `Dockerfile`, `scripts/`), the [Terraform stack](https://github.com/cyberpunk042/portfolio/tree/main/catalog/infrastructure/devops/startup) (`.github/workflows/terraform.yml`, `infra/`), and the starter service.

| | |
|---|---|
| Run on | 2026-12-21 |
| Cloud | Google Cloud, a new project (`devops-startup-demo-jfm`), region `northamerica-northeast1` |
| Identity used by hand | A separate Google account that owns only this project, signed in for the bootstrap (§4–§6) only |
| GitHub | This public repository, on GitHub Free |
| Afterwards | The Google Cloud project was deleted on 2026-12-21 and the sign-ins revoked (tutorial §11). The workflows' runs and logs above stay as the record; new runs fail, because the project no longer exists. |

---

## 1. What ran, and what it showed

| Tutorial step | Result | Evidence |
|---|---|---|
| §4 Enable the APIs | ✅ | — |
| §5 State bucket | ✅ `devops-startup-demo-jfm-tfstate`, versioned, uniform access, public access prevented | — |
| §6 Bootstrap, applied by hand | ✅ first try: the existing bucket imported, 24 resources created, 1 changed, 0 destroyed | Identity pool `github`, provider condition `assertion.repository_owner_id == '144610057' && assertion.repository_id == '1505616225'`, `tf-apply` limited by an IAM condition to granting `roles/run.developer` only |
| §7 GitHub settings | ✅ 7 variables, environments `infrastructure` and `production`, each limited to `main` | Set with `gh`, as the tutorial shows |
| §8 First push: `terraform` workflow | ✅ checks, then **Apply** through OIDC, no stored key: 10 resources added | [Run 50832724253](https://github.com/cyberpunk042/devops-startup-demo/actions/runs/50832724253) |
| §9 Second push: `ci-cd` workflow | ❌ then ✅ (see §2 below) | [Failed: run 50833564533](https://github.com/cyberpunk042/devops-startup-demo/actions/runs/50833564533) · [Passed: run 50835082218](https://github.com/cyberpunk042/devops-startup-demo/actions/runs/50835082218) |
| Pull request path: read-only plan with `tf-plan` | ✅ the identity works; the first plan found drift (see §2, finding 4) | [Plan, run 50836905303](https://github.com/cyberpunk042/devops-startup-demo/actions/runs/50836905303): `service_account: tf-plan@…`, `Plan: 0 to add, 1 to change, 0 to destroy` |
| After the label fix: apply, then deploy | ✅ the label stays `managed-by: terraform` after a deploy | [Apply, run 50837422195](https://github.com/cyberpunk042/devops-startup-demo/actions/runs/50837422195) · [Deploy, run 50837668581](https://github.com/cyberpunk042/devops-startup-demo/actions/runs/50837668581) |
| Pull request path, again | ✅ `No changes. Your infrastructure matches the configuration.` | [Plan, run 50838162894](https://github.com/cyberpunk042/devops-startup-demo/actions/runs/50838162894) |

### §8, the `terraform` workflow's apply (log extract)

```text
Plan: 10 to add, 0 to change, 0 to destroy.
google_artifact_registry_repository.apps: Creation complete after 11s
google_service_account.deployer: Creation complete after 12s
google_service_account.runtime: Creation complete after 15s
google_service_account_iam_member.deployer_wif: Creation complete after 4s [… principalSet://iam.googleapis.com/projects/122866021657/locations/global/workloadIdentityPools/github/attribute.repository_ref/1505616225@refs/heads/main]
google_cloud_run_v2_service.app: Creation complete after 12s
Apply complete! Resources: 10 added, 0 changed, 0 destroyed.
```

The deployer identity trusts exactly this repository's `main`, by numeric ID (`1505616225@refs/heads/main`), not by name.

### §9, the `ci-cd` workflow's deploy, after the fix (log extract)

```text
image: northamerica-northeast1-docker.pkg.dev/devops-startup-demo-jfm/apps/web@sha256:08095d654dc5a9f51f3a0b229bbd165975ce0105dd5bd306f354cf780c550bd0
no_traffic: true
CANDIDATE_URL: https://candidate---web-4apd2rnywq-nn.a.run.app
ok   /health → 200 (attempt 1)
ok   / → 200 (attempt 1)
Smoke test passed for https://candidate---web-4apd2rnywq-nn.a.run.app
REVISION: web-00003-yah
Routing traffic...................................done
Traffic:
  100% web-00003-yah
```

The image is deployed by digest, never by tag. The new revision gets no traffic until the smoke test passes on its own tagged URL; then it gets all of it.

---

## 2. What the real run found, and how it was fixed

Static checks (lint, `terraform validate`, unit tests, Trivy, TFLint) had all passed. The real run still found four problems. Each one was fixed in the portfolio, in [cyberpunk042/portfolio#46](https://github.com/cyberpunk042/portfolio/pull/46).

1. **Cloud Run reserves `/healthz`.** The first deploy failed with `/healthz never matched ^200$ (last: 404)`. The candidate revision was Ready, but no request reached the container: Google's front end answered the 404 itself. Google documents this under [Known issues → Reserved URL paths](https://cloud.google.com/run/docs/known-issues#ah): "we recommend avoiding all paths that end in z". Traffic stayed on the previous revision, so nothing broke. The health route is now `/health`, in commit `cfe638a` here and in every Google Cloud example of the portfolio. A test there now refuses `/healthz`, `/readyz` and `/livez`.
2. **GitHub plan.** The tutorial created a *private* repository. On GitHub Free, environments and deployment branch rules work only in public repositories, so this repository was made public. Each tutorial now says which plan its settings need.
3. **One approval, one person.** The ruleset in §9 asked for 1 approval, which a person working alone cannot give: GitHub does not let a pull request's author approve it. The tutorial now says to use 0 in that case.
4. **Every deploy undid a Terraform label.** The first pull request's plan wanted to change the service right after a deploy: `~ "managed-by" = "github-actions" -> "terraform"`. The deploy action adds `managed-by: github-actions` unless `skip_default_labels` is true, while Terraform's provider labels the same service `managed-by: terraform`. Every plan would have shown a change, and every apply would have undone the deploy's label. The deploy now skips the default labels and sets only `commit-sha` (commit `79c131c`). After one apply, the next deploy left the label alone:

   ```text
   --update-labels ^,^commit-sha=79c131c3ea7b3de7f787e257a73a74a32eca92bf
   labels: commit-sha=79c131c…;goog-terraform-provisioned=true;managed-by=terraform;stack=app
   ok   /health → 200 (attempt 1)
   100% web-00005-gah
   ```

---

## 3. Reproduce it

Follow the [tutorial](https://github.com/cyberpunk042/portfolio/blob/main/catalog/infrastructure/devops/startup/TUTORIAL.md). Its §1 states the time and cost; its §11 deletes everything.
