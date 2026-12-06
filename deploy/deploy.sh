#!/usr/bin/env bash
# Put the pages live on kids.rynodev.com by hand. (A push to main does this by itself: .github/workflows/deploy.yml.)
#   deploy/deploy.sh
# Sends the pages to /usr/local/bin/kids-receive on the server, which checks them and swaps them in.
# The server's address isn't kept in this public repo: set KIDS_HOST, or put it in deploy/host.local (git-ignored).
# First time on a new server: deploy/setup-server.sh.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOST="${KIDS_HOST:-ubuntu@$(cat "$ROOT/deploy/host.local")}"
KEY="${KIDS_SSH_KEY:-$HOME/.ssh/oracle_noalgo}"

node "$ROOT/deploy/check.mjs"
tar -C "$ROOT" -czf - index.html paint.html stickers.html icecream.html shop.html |
  ssh -i "$KEY" -o ConnectTimeout=15 "$HOST" 'sudo -u kidsdeploy /usr/local/bin/kids-receive'
echo "✓ deployed to https://kids.rynodev.com"
