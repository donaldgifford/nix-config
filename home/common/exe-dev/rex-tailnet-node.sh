#!/bin/bash
# rex-tailnet-node NAME — runs ON an exe.dev VM, piped over ssh by exe-vm-up.
#
# Puts the VM's personal Rex server on the tailnet as its own device called
# NAME, using the Tailscale built into Rex (no tailscaled, and no route from
# the VM into the tailnet). The node is signed in by a person in a browser,
# so only that person can connect to it.
#
# Talks to exe-vm-up through lines on stdout:
#   AUTH <url>    sign-in page to open on the Mac (sent once)
#   READY <url>   the node is up; <url> is its https address
#   anything else is progress text to show as it is
set -euo pipefail

name="$1"
rex="$HOME/.local/bin/rex"
conf="$HOME/.config/systemd/user/rex.service.d/tailscale.conf"

# Start flags live in a drop-in, as the unit's own comments ask: `rex server
# install` may rewrite rex.service. Without this the node is off again after
# the next server restart. No restart here, which would end open sessions;
# `tailscale on` below covers the running server.
want="[Service]
ExecStart=
ExecStart=$rex server run --log-format text --tailscale --tailscale-hostname $name"
if [ ! -f "$conf" ] || [ "$(cat "$conf")" != "$want" ]; then
  mkdir -p "$(dirname "$conf")"
  printf '%s\n' "$want" >"$conf"
  systemctl --user daemon-reload
  echo "wrote $conf"
fi

"$rex" server tailscale on --hostname "$name" >/dev/null

sent_auth=0
told_approval=0
state=unknown
for _ in $(seq 1 120); do
  ts="$("$rex" server status --json | jq -c '.tailscale')"
  state="$(jq -r '.state' <<<"$ts")"
  if [ "$state" = running ] && [ "$(jq -r '.https.state // ""' <<<"$ts")" = available ]; then
    echo "READY $(jq -r '.https.url' <<<"$ts")"
    exit 0
  fi
  if [ "$state" = needs_login ] && [ "$sent_auth" = 0 ]; then
    url="$(jq -r '.auth_url // ""' <<<"$ts")"
    if [ -n "$url" ]; then
      echo "AUTH $url"
      sent_auth=1
    else
      # Tailscale takes a few seconds to produce the link; ask again.
      "$rex" server tailscale login >/dev/null 2>&1 || true
    fi
  fi
  if [ "$state" = needs_machine_approval ] && [ "$told_approval" = 0 ]; then
    echo "waiting: approve the device $name in the Tailscale admin console"
    told_approval=1
  fi
  sleep 3
done

echo "gave up after 6 minutes; the node is in state $state"
exit 1
