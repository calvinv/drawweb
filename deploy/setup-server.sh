#!/usr/bin/env bash
# One-time (and re-runnable) server setup for kids.rynodev.com, on the shared Oracle server.
#   deploy/setup-server.sh [deploy-key.pub]
# Creates:
#   kids         the user the web server runs as (no shell, can't change the pages)
#   kidsdeploy   owns /opt/kids/site; its SSH key can only run /usr/local/bin/kids-receive (replace the pages)
# and installs the kids service. Give the public half of the GitHub Actions deploy key to authorise it.
# The server's address isn't kept in this public repo: set KIDS_HOST, or put it in deploy/host.local (git-ignored).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOST="${KIDS_HOST:-ubuntu@$(cat "$ROOT/deploy/host.local")}"
KEY="${KIDS_SSH_KEY:-$HOME/.ssh/oracle_noalgo}"
PUB="${1:-}"
ssh_() { ssh -i "$KEY" -o ConnectTimeout=15 "$HOST" "$@"; }

tar -C "$ROOT/deploy" -czf - kids-receive systemd/kids.service | ssh_ 'rm -rf /tmp/kids-setup && mkdir /tmp/kids-setup && tar -xzf - -C /tmp/kids-setup'
ssh_ "sudo bash -s -- '$( [ -n "$PUB" ] && cat "$PUB" )'" <<'REMOTE'
set -euo pipefail
PUBKEY="$1"
id kids >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin kids
id kidsdeploy >/dev/null 2>&1 || useradd --system --create-home --home-dir /var/lib/kidsdeploy --shell /bin/sh kidsdeploy
install -d -o root -g root -m 755 /opt/kids
install -d -o kidsdeploy -g kidsdeploy -m 755 /opt/kids/site
# pages from the first, by-hand deploy (owned by root) become kidsdeploy's
chown kidsdeploy:kidsdeploy /opt/kids/site/* 2>/dev/null || true
rm -rf /opt/kids/site.old
install -o root -g root -m 644 /dev/null /opt/kids/httpd.conf
install -o root -g root -m 755 /tmp/kids-setup/kids-receive /usr/local/bin/kids-receive
install -o root -g root -m 644 /tmp/kids-setup/systemd/kids.service /etc/systemd/system/kids.service
if [ -n "$PUBKEY" ]; then
  install -d -o kidsdeploy -g kidsdeploy -m 700 /var/lib/kidsdeploy/.ssh
  # restrict = no shell, no forwarding, no terminal; command = the only thing it can ever run
  printf 'restrict,command="/usr/local/bin/kids-receive" %s\n' "$PUBKEY" > /var/lib/kidsdeploy/.ssh/authorized_keys
  chown kidsdeploy:kidsdeploy /var/lib/kidsdeploy/.ssh/authorized_keys; chmod 600 /var/lib/kidsdeploy/.ssh/authorized_keys
fi
rm -rf /tmp/kids-setup
systemctl daemon-reload
systemctl enable --quiet kids
systemctl restart kids
for i in $(seq 10); do curl -fs -o /dev/null localhost:8090/ && break; sleep 1; done
curl -fs -o /dev/null localhost:8090/ && echo " site up" || { journalctl -u kids -n 30 --no-pager; exit 1; }
REMOTE
