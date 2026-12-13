# exe — run one exe.dev command over the HTTPS API, token from 1Password.
#
#   exe whoami
#   exe ls
#   exe new --name=NAME        create a VM, reachable at NAME.exe.xyz
#   exe new --help             flags of any command, as JSON
#
# The arguments are joined with spaces and sent as the body of
# POST https://exe.dev/exec, the same text `ssh exe.dev <command>` takes.
# The response body (JSON) goes to stdout. HTTP 400 and up prints the body to
# stderr and exits 1: 403 means the token does not allow the command, 422
# means the command ran and failed. https://exe.dev/docs/https-api
#
# The token is read from 1Password on every call, so each call can raise a
# 1Password approval. It reaches curl through a config on stdin, never argv,
# so it does not show in `ps`. EXE_TOKEN_REF picks another item.

set -euo pipefail

TOKEN_REF="${EXE_TOKEN_REF:-op://Private/exe.dev API Key/credential}"
API_URL="https://exe.dev/exec"

if [ $# -eq 0 ]; then
  echo "usage: exe <command...>   (try: exe help)" >&2
  exit 2
fi

token="$(op read --no-newline "$TOKEN_REF")"
if [ -z "$token" ]; then
  echo "exe: 1Password returned an empty token for $TOKEN_REF" >&2
  exit 1
fi

body="$(mktemp)"
trap 'rm -f "$body"' EXIT

# printf is a shell builtin, so the token stays out of the process list.
# No --max-time: `new` may take up to 9 minutes and `ssh` has no limit.
status="$(
  printf 'header = "Authorization: Bearer %s"\n' "$token" |
    curl --config - \
      --silent --show-error \
      --connect-timeout 15 \
      --request POST \
      --data-raw "$*" \
      --output "$body" \
      --write-out '%{http_code}' \
      "$API_URL"
)"
unset token

if [ "$status" -ge 400 ]; then
  echo "exe: HTTP $status" >&2
  cat "$body" >&2
  echo >&2
  exit 1
fi

cat "$body"
