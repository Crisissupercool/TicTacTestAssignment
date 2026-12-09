#!/usr/bin/env bash
# Uebertraegt die OpenTofu-Outputs einer Umgebung als Environment Variables nach GitHub.
# Nach jedem tofu apply ausfuehren, damit kein Wert vergessen oder im falschen Environment gesetzt wird.
# Aufruf (Git Bash, angemeldet mit gh auth login):  infra/update-github-env.sh staging
set -euo pipefail

env="${1:-}"
[[ "$env" == staging || "$env" == prod ]] || { echo "Aufruf: $0 staging|prod" >&2; exit 1; }

cd "$(dirname "$0")/envs/$env"
gh api --silent --method PUT "repos/{owner}/{repo}/environments/$env"

# GitHub-Variable = OpenTofu-Output, in beiden Environments dieselben Namen
for pair in INSTANCE_ID:instance_id S3_BUCKET:bucket_name VERSION_URL:version_url \
            PLAY_URL:play_url CONSOLE_URL:console_url; do
  gh variable set "${pair%%:*}" --env "$env" --body "$(tofu output -raw "${pair#*:}")"
done

gh variable list --env "$env"
