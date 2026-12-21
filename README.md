# home-lab

I've been running my Homelab manually configuring thing for years.
Recently, I finally decided to start moving things to IaC.
I started with my Prosody setup, with Ansible.
Infrastructure-as-Code for my homelab — Proxmox LXCs, Kubernetes, and application deployment.

Main IaC tools:

- **OpenTofu** (Terraform). Declarative setup,for provisioning in API driven providers (like my Proxmox server).
- **Ansible** . Glorified & repeatable configuration and maintence scripts.
- **Helm**. Apps deployed to the Kubernetes server

## What's in here

| Directory | Purpose |
|---|---|
| [`ansible/`](ansible/) | Custom Ansible roles and playbooks for deploying services. Uses Docker/Podman Compose via a generic [`compose`](ansible/roles/compose/) role, plus native service roles for Prosody, Coturn, Angie, Navidrome, and others. |
| [`appdata/`](appdata/) | Application configs and Compose templates consumed by the `compose` Ansible role. Includes Traefik, Grafana, Loki, Uptime Kuma, NetBird, Forgejo/GitLab runners, NUT, and more. |
| [`k3s/`](k3s/) | Ansible playbooks for deploying a K3s cluster (3 nodes), using the upstream [`k3s-io/k3s-ansible`](https://github.com/k3s-io/k3s-ansible) as a git submodule. |
| [`helm/`](helm/) | Helm charts and raw Kubernetes manifests for the K3s cluster (cert-manager, Rancher, NFS provisioner, Uptime Kuma, metrics-server, Traefik config). Each subdirectory has a `Makefile` with `upgrade`/`apply` targets, orchestrated by the root `Makefile`. |
| [`tofu/`](tofu/) | OpenTofu configurations provisioning LXC containers on Proxmox for each service host. |

## Quick start

```bash
# Provision LXCs on Proxmox
cd tofu && tofu init && tofu apply

# Deploy services via Ansible
cd ansible && ansible-playbook site.yml

# Bootstrap the K3s cluster
cd k3s && ansible-playbook site.yml

# Deploy Helm charts
cd helm && make
```

## Dependency updates (Renovate)

A self-hosted [Renovate](https://docs.renovatebot.com/) bot runs in the K3s
cluster and opens grouped PRs against this repo when updates are available. It
is deployed by the [`helm/renovate`](helm/renovate/) chart as a
`CronJob` and authenticates to GitHub with a personal access token.

What it tracks:

- **Helm chart dependencies** — `dependencies[].version` in each
  `helm/*/Chart.yaml` (built-in `helmv3` manager).
- **Container images and tool versions** — anywhere a `# renovate:` comment
  marks them (a custom regex manager). The comment names the datasource and
  image/repo; the line below it carries the version.
- **The `k3s-ansible` git submodule.**

The repo config lives in [`renovate.json5`](renovate.json5). The built-in
image/compose managers are intentionally off, so **only** chart dependencies
and `# renovate:`-annotated versions are tracked.

### Annotating a new version

Put a comment on the line above the version:

```yaml
# renovate: datasource=docker depName=ns/app
tag: x.y.z
```

```makefile
# renovate: datasource=github-releases depName=bitnami-labs/sealed-secrets extractVersion=^v(?<version>\d+\.\d+\.\d+)$
KUBESEAL_VERSION=0.41.2
```

Images that use a floating tag (`latest`, `stable`, no tag) are **not**
trackable; pin them to a concrete version first. CI runners, `watchtower`, and
`futo-notes` (no versioned image tags) are deliberately left floating.

### Checking updates locally

`scripts/renovate-local.sh` runs Renovate against the working tree and prints
the available updates, without touching GitHub or opening PRs. Use it to check
a new `# renovate:` annotation or chart bump before committing. It needs
`docker` (reaching a daemon), `git` and `jq`.

```bash
scripts/renovate-local.sh
```

### Adding a mirror platform

`helm/renovate/values.yaml` holds a list of `targets`; each becomes its own
`CronJob` and reads `RENOVATE_TOKEN` from its own sealed secret. To add a
Forgejo/GitLab mirror, uncomment the example `forgejo` target and seal its
token with `make secrets/create TARGET=forgejo`. See
[`helm/renovate/README.md`](helm/renovate/README.md).
