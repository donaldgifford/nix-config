# secrets/claude.json: the parts of Claude Code's settings that can't sit in
# a public repo (autoMode rules, OTLP auth header), decrypted whole to
# /run/secrets/claude-settings for the login user. Used by all three hosts,
# NixOS and nix-darwin alike; home/common/claude.nix reads it. See INV-0010.
{ user }:
{
  sops.secrets.claude-settings = {
    sopsFile = ../../secrets/claude.json;
    format = "json";
    key = ""; # the whole file
    owner = user;
    mode = "0400";
  };
}
