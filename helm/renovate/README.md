# renovate

Self-hosted [Renovate](https://docs.renovatebot.com/) for this repo. One
`CronJob` per entry in `values.yaml`'s `targets` list. The default `github`
target runs against `auyer/HomeLab` on the schedule set in `values.yaml` and
authenticates with a GitHub personal access token (PAT).

## How a run works

The CronJob loads `RENOVATE_TOKEN` from the target's secret (`envFrom`), and
`config.js` from the target's ConfigMap. Renovate then scans the repo per the
root `renovate.json5` and opens or refreshes PRs. Every target works the same
way, so a Forgejo/GitLab mirror only needs its own token.

## First-time setup

### 1. Create the token

PRs and commits are authored by the token's owner. To keep them apart from your
own activity, create the token on a dedicated bot account and give that
account write access to the repo.

GitHub → Settings → Developer settings → Personal access tokens →
Fine-grained tokens → Generate new token:

- Repository access: only `auyer/HomeLab`.
- Repository permissions:
  Commit statuses (read/write), Contents (read/write),
  Dependabot alerts (read), Issues (read/write), Pull requests (read/write),
  Workflows (read/write). Metadata (read) is added automatically.
- Set an expiry and note the date. Rotate by repeating step 2 before it lapses.

A classic token with the `repo` and `workflow` scopes also works.

### 2. Seal the token

```bash
make secrets/create     # prompts for the token (input hidden)
```

This writes `templates/sealed-renovate-github.yaml`, a SealedSecret named
`renovate-github` with the key `RENOVATE_TOKEN`. Commit it.

### 3. Deploy

The root `renovate.json5` must already be on the default branch (Renovate runs
with `requireConfig: required`). Then:

```bash
make upgrade      # helm upgrade --install into the renovate namespace
make run-now      # trigger a one-off run instead of waiting for the schedule
make logs         # follow the run
```

### 4. Commit identity (optional)

Renovate detects the username and git author from the token. To override them,
set `username` and `gitAuthor` on the target in `values.yaml` and run
`make upgrade` again.

## Adding a mirror target

1. Uncomment the `forgejo` block in `values.yaml` and set its endpoint.
2. Create a PAT on the mirror and seal it with
   `make secrets/create TARGET=forgejo` (creates secret `renovate-forgejo`).
3. Keep `githubComTokenSecret: renovate-github` so changelog and release
   lookups on github.com use the GitHub token instead of hitting anonymous
   rate limits.
4. `make upgrade` renders a second CronJob.

## Testing

- Chart: `make lint` (runs `helm lint` + `helm template`).
- Available updates against the working tree: `../../scripts/renovate-local.sh`
  from the repo root.
