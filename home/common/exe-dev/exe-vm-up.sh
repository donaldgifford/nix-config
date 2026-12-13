# exe-vm-up — create an exe.dev VM and add it to Rex as a host.
#
#   exe-vm-up NAME [exe new flags...]     e.g. exe-vm-up scratch --cpu=4
#
# 1. `exe new --name=NAME` unless `exe ls` already shows NAME.
# 2. `rex server install ssh://NAME.exe.xyz --yes --label NAME --channel C`,
#    which installs the Rex server on the VM over SSH and saves the host as
#    NAME. C is the release channel of the Rex on this Mac.
#    https://blog.exe.dev/rex
# 3. Turn on the VM's Rex tailnet node (rex-tailnet-node.sh, run on the VM)
#    and open its Tailscale sign-in page here. Signing in as yourself makes
#    the node owner-only. The one step that needs a person.
# 4. Put the tailnet address first on the Rex host NAME, ssh:// second, and
#    check it.
#
# Safe to run again: an existing VM is kept, Rex's install is repeatable, and
# a node that is already signed in is left as it is. Expect 1Password
# approvals for the API token and for SSH to the VM. Run it from a Rex
# terminal so `rex` is the CLI of the running server.

set -euo pipefail

if [ $# -eq 0 ] || [ "${1#-}" != "$1" ]; then
  echo "usage: exe-vm-up NAME [exe new flags...]" >&2
  exit 2
fi
name="$1"
shift

if ! command -v rex >/dev/null; then
  echo "exe-vm-up: rex is not on PATH; run this from a Rex terminal" >&2
  exit 1
fi

host="$name.exe.xyz"

if exe ls | jq -e --arg n "$name" '.vms | any(.vm_name == $n)' >/dev/null; then
  echo "==> VM $name already exists"
else
  echo "==> creating VM $name"
  exe new "--name=$name" "$@" | jq .
fi

# Install from the release channel this Mac's Rex is on, so the VM's server
# speaks the same API revision as the Mac and iOS apps. Left alone, the
# install takes stable, which lags a preview client.
case "$(rex version | head -n 1)" in
  *-preview*) channel=preview ;;
  *-snapshot*) channel=snapshot ;;
  *) channel=stable ;;
esac

echo "==> installing the Rex server ($channel) on $host"
rex server install "ssh://$host" --yes --label "$name" --channel "$channel"

# The install replaces the binary but leaves a running server on the old
# one. Stop it when nothing is using it; the next connection starts the new
# version. (ssh starts in the home directory, hence the relative path.)
installed="$(ssh "$host" .local/bin/rex version | head -n 1 | cut -d ' ' -f 2)"
running="$(rex -S "$name" whoami --json | jq -r .rex_version)"
if [ "$installed" != "$running" ]; then
  echo "==> restarting the Rex server on $host ($running -> $installed)"
  if ! ssh "$host" .local/bin/rex server stop --if-idle; then
    echo "exe-vm-up: the server on $host is in use and still runs $running." >&2
    echo "  Close its sessions, then: ssh $host .local/bin/rex server stop" >&2
  fi
fi

# Put the VM's Rex server on the tailnet, so the phone can reach it. The
# script runs on the VM and reports back one line at a time.
echo "==> putting the Rex server on the tailnet as $name"
tailnet_url=""
while IFS= read -r line; do
  case "$line" in
    "AUTH https://login.tailscale.com/"*)
      # Opened, not printed: the link signs a device in to the tailnet.
      open "${line#AUTH }"
      echo "    sign in to Tailscale in the browser window that just opened"
      ;;
    "AUTH "*) echo "    unexpected sign-in link, not opened" >&2 ;;
    "READY "*) tailnet_url="${line#READY }" ;;
    *) echo "    $line" ;;
  esac
done < <(ssh "$host" bash -s -- "$name" <"$TAILNET_NODE_SCRIPT")

if [ -z "$tailnet_url" ]; then
  echo "exe-vm-up: the tailnet node did not come up; $name stays on ssh:// only." >&2
  echo "  Run exe-vm-up $name again to retry." >&2
  exit 1
fi

# Tailnet first, ssh as the fallback for when the tailnet is not there.
rex hosts edit "$name" --endpoint "$tailnet_url" --endpoint "ssh://$host"

echo "==> checking the Rex host"
rex hosts check "$name"
rex -S "$name" whoami --json | jq -r '"connected as \(.principal.display) over \(.principal.transport)"'

echo "done: rex -S $name ls"
echo "phone: in the Rex iOS app, open $name ($tailnet_url)"
echo "note: deleting the VM later does not remove $name from the tailnet;"
echo "      delete the device in the Tailscale admin console too."
