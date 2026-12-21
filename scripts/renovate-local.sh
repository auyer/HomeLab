#!/usr/bin/env bash
# Run Renovate against the working tree locally and print the available updates.
#
# Uses Renovate's "local" platform in a container, so it reports what would be
# updated without touching GitHub or opening any PRs. Handy for checking a new
# "# renovate:" annotation or chart bump before committing.
#
# Requires: docker (reaching a daemon), git, jq.
# Usage:    scripts/renovate-local.sh
set -euo pipefail

# renovate: datasource=docker depName=renovate/renovate
RENOVATE_IMAGE="${RENOVATE_IMAGE:-renovate/renovate:45.46.0}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Copy the git-tracked working tree (plus new, not-yet-committed files) into a
# throwaway dir with its own git repo. Renovate's local platform lists files
# with git and reads the config from the repo root. A bind mount is avoided
# because the daemon here does not share this filesystem.
snap="$(mktemp -d)"
log="$(mktemp)"
trap 'rm -rf "$snap" "$log"' EXIT

( cd "$ROOT" && git ls-files --cached --others --exclude-standard ) \
  | while IFS= read -r f; do
      [ -f "$ROOT/$f" ] || continue
      mkdir -p "$snap/$(dirname "$f")"
      cp "$ROOT/$f" "$snap/$f"
    done

( cd "$snap" \
    && git init -q \
    && git -c user.email=renovate@local -c user.name=renovate add -A \
    && git -c user.email=renovate@local -c user.name=renovate commit -qm snapshot )

cid="$(docker create -e LOG_LEVEL=debug -e LOG_FORMAT=json -w /tmp/repo \
  "$RENOVATE_IMAGE" renovate --platform=local --dry-run=lookup)"
docker cp "$snap/." "$cid:/tmp/repo" >/dev/null
docker start -a "$cid" >"$log" 2>&1 || true
docker rm -f "$cid" >/dev/null 2>&1

echo "Dependencies with updates available:"
jq -rc '
  select(.msg=="packageFiles with updates")
  | .config | to_entries[] | .value[] | .deps[]
  | select(.updates and (.updates | length > 0))
  | "  \(.depName) \(.currentValue // .currentDigest) -> " +
    ([.updates[].newValue // .updates[].newDigest] | join(", "))
' "$log" | sort -u

if ! grep -q 'packageFiles with updates' "$log"; then
  echo
  echo "No result returned. If you see Docker Hub 'Too Many Requests' errors," >&2
  echo "the anonymous rate limit was hit; retry shortly. Full log: $log" >&2
  cp "$log" /tmp/renovate-local.log
  echo "(log copied to /tmp/renovate-local.log)" >&2
  exit 1
fi
