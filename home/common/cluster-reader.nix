# Read-only access to the homelab Kubernetes cluster for the headless NixOS
# hosts: kubectl and talosctl with a shared reader identity, never the admin
# one. Linux only (imported from home/nixos.nix); the Mac keeps its own
# credentials. The identity is created on the homelab side (homelab#711,
# RUNBOOK-0037 there) and lives in 1Password, vault `homelab`, which both
# hosts read with their service account (hosts/common/headless.nix).
#
# Nothing about the cluster is in this repository: the API server address and
# CA come from the vault too, so a change there needs no commit.
#
#   ~/.kube/config   one context, reader@shart. No token in it: kubectl runs
#                    the plugin below on every call, which reads the token
#                    from 1Password (about 0.4 s). A revoked or rotated token
#                    therefore takes effect on the next call.
#   ~/.talos/config  the reader talosconfig, written from the vault. talosctl
#                    has no credential plugin, so this one is a file (0600).
#                    Its certificate expires (2027-07-02 at the time of
#                    writing, see the item's `expires` field) and nothing
#                    alerts on that. After a renewal: `cluster-reader-render`.
#
# Both files are written by `cluster-reader-render`, on every switch and by
# hand. It never replaces a file that holds any other identity: move that
# file away first, then run it.
{
  lib,
  pkgs,
  ...
}:

let
  kubeItem = "op://homelab/fartlab-remote-reader-kubernetes";
  talosItem = "op://homelab/fartlab-remote-reader-talos";
  kubeContext = "reader@shart";
  kubeUser = "remote-reader";
  talosContext = "reader@fartlab";

  # Shell and agent sessions that are not interactive do not have
  # OP_SERVICE_ACCOUNT_TOKEN (home/common/shell.nix sets it for interactive
  # ones), and kubectl runs the plugin in whatever environment it is in.
  opEnv = ''
    PATH="/run/wrappers/bin:/run/current-system/sw/bin:$PATH"
    if [ -z "''${OP_SERVICE_ACCOUNT_TOKEN:-}" ] && [ -r "$HOME/.config/op/service-account-token" ]; then
      OP_SERVICE_ACCOUNT_TOKEN="$(<"$HOME/.config/op/service-account-token")"
      export OP_SERVICE_ACCOUNT_TOKEN
    fi
  '';

  # kubectl exec credential plugin: prints the reader token as an
  # ExecCredential. No secret in the script, so it can live in the store.
  tokenPlugin = pkgs.writeShellApplication {
    name = "kube-reader-token";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      ${opEnv}
      token="$(op read '${kubeItem}/password')"
      jq -n --arg token "$token" '{
        apiVersion: "client.authentication.k8s.io/v1",
        kind: "ExecCredential",
        status: { token: $token }
      }'
    '';
  };

  render = pkgs.writeShellApplication {
    name = "cluster-reader-render";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.yq-go
    ];
    text = ''
      ${opEnv}
      umask 077
      kube="$HOME/.kube/config"
      talos="$HOME/.talos/config"
      failed=0

      render_kube() {
        local server ca namespace tmp
        if [ -e "$kube" ] && ! yq -e '(.users | length) == 1 and .users[0].name == "${kubeUser}"' "$kube" >/dev/null 2>&1; then
          echo "cluster-reader: $kube holds other identities; left as it is. Move it away, then run cluster-reader-render." >&2
          return 1
        fi
        server="$(op read '${kubeItem}/server')" || return 1
        ca="$(op read '${kubeItem}/ca-crt-b64')" || return 1
        if ! printf '%s' "$ca" | base64 -d 2>/dev/null | grep -q 'BEGIN CERTIFICATE'; then
          echo "cluster-reader: the CA in ${kubeItem} is not a base64 certificate; $kube left as it is." >&2
          return 1
        fi
        # Keep the namespace chosen with kubens across a re-render.
        namespace=""
        if [ -e "$kube" ]; then
          namespace="$(yq -r '.contexts[0].context.namespace // ""' "$kube")"
        fi
        mkdir -p "$(dirname "$kube")"
        tmp="$(mktemp "$kube.XXXXXX")"
        # JSON is valid YAML: kubectl reads it as is.
        jq -n --arg server "$server" --arg ca "$ca" --arg namespace "$namespace" \
          --arg plugin '${lib.getExe tokenPlugin}' '{
            apiVersion: "v1",
            kind: "Config",
            "current-context": "${kubeContext}",
            clusters: [ { name: "shart", cluster: { server: $server, "certificate-authority-data": $ca } } ],
            users: [ { name: "${kubeUser}", user: { exec: {
              apiVersion: "client.authentication.k8s.io/v1",
              interactiveMode: "Never",
              command: $plugin
            } } } ],
            contexts: [ { name: "${kubeContext}", context: (
              { cluster: "shart", user: "${kubeUser}" }
              + (if $namespace == "" then {} else { namespace: $namespace } end)
            ) } ]
          }' > "$tmp"
        mv "$tmp" "$kube"
      }

      render_talos() {
        local tmp
        if [ -e "$talos" ] && ! yq -e '(.contexts | keys | length) == 1 and (.contexts | has("${talosContext}"))' "$talos" >/dev/null 2>&1; then
          echo "cluster-reader: $talos holds other identities; left as it is. Move it away, then run cluster-reader-render." >&2
          return 1
        fi
        mkdir -p "$(dirname "$talos")"
        tmp="$(mktemp "$talos.XXXXXX")"
        if ! { op read '${talosItem}/password' | base64 -d > "$tmp"; } \
          || ! yq -e '.contexts["${talosContext}"].crt' "$tmp" >/dev/null 2>&1; then
          rm -f "$tmp"
          echo "cluster-reader: could not read a talosconfig from ${talosItem}; $talos left as it is." >&2
          return 1
        fi
        # The stored file has endpoints but no default node, so every call
        # would need -n. Default to the first endpoint.
        # shellcheck disable=SC2016 # $c is a yq variable, not a shell one
        yq -i '.context as $c | with(.contexts[$c]; select((.nodes // []) | length == 0) | .nodes = [.endpoints[0]])' "$tmp"
        mv "$tmp" "$talos"
      }

      render_kube || failed=1
      render_talos || failed=1
      exit "$failed"
    '';
  };
in
{
  home.packages = [ render ];

  # Re-rendered on every switch: the kubeconfig names the plugin by its store
  # path, which changes when the plugin does. A failure (no network, the
  # vault unreachable, a foreign file in the way) leaves the files alone and
  # does not fail the switch.
  home.activation.clusterReader = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${lib.getExe render} \
      || echo "cluster-reader: not everything was rendered; fix the above, then run: cluster-reader-render"
  '';
}
