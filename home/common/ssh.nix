{
  config,
  pkgs,
  lib,
  ...
}:

let
  # 1Password SSH agent socket differs between platforms
  agentSocket =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "\"~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock\""
    else
      "~/.1password/agent.sock";
in
{
  # Public half of the 1Password item "Github-RSA" (RSA 4096). ssh uses it to
  # pick that key out of the 1Password agent; the private half never leaves
  # 1Password. RSA is the interim type until 1Password and GitHub accept
  # ssh-mldsa44-ed25519. See INV-0006.
  home.file.".ssh/github-rsa.pub".text = ''
    ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDhrrr+3SOUeZ99giiuZGsu2zNvfTEjWPzMhnbz+AtUKloseiBxQXnnXyGRibcBwzV78obO+umnB6grWBs+r21SJUr5tFWeKLvl1Qb4ZXcbekeAC7hXFa8SDULG5G3Ow+uB9xGB2en6bZ7PGLQ0ulAF6AII8igiouxin3zYKxLFfUkxgqs4lj4HGSYUFbu5vQoqx4yRYJzGMW/fz9Y/ROjyn8hCAazDQZnCp+8oIZPqZDUqemqMbWaPkbiYbYLXHOeWBmfyQJsc6gdLdC6zTkU10d4gBJQnk3EsP7mvJk9bolKAC4ad5QKoZfrhKqyJZjsrcmX5LcZ5h4T7EdgowKMFZXaUJWkVBEphGZlZuhKIFX7E2DvhAGAr/iWcinCcElQ2JZ47dlNAoCy8I+GWCCmC+D+KtbE8AXhXwjp0e/aaZIiMmMkC6FwvkAXjgLUeUkW0RdblKOFIrfVZIJ60OGwp51gs3DpIw0h2BRnUIPs8KDJfU2MKLj+bTCj99VBy6/zSjIeSqPxwzcPPNvU1NOL68wwW/CUcALENk+y7vH2xtSIlMmP4jOOGKPOWLF4DVXiR1jKDQpRzg2XU6TUxmNQ0xwYLSXEshA2F19nvK3AH6J3RlVCOk/ROtEigZJ4ujww0i27jMu5Ikum6YZ5/8sY3ziCs+eM7sBNQcb7EH29B1w== Github-RSA
  '';

  programs.ssh = {
    enable = true;
    # nixpkgs OpenSSH instead of the copy macOS ships (10.5 as of macOS 27.2):
    # 10.6 is the first release with the final ssh-mldsa44-ed25519 key type,
    # and Apple's only moves with an OS update. See INV-0006.
    package = pkgs.openssh;
    enableDefaultConfig = false;
    # 1Password SSH Bookmarks auto-generated config — must come first so
    # per-host key mappings take precedence over our own blocks.
    includes = [ "~/.ssh/1Password/config" ];
    # `settings` (replaces the deprecated matchBlocks) uses upstream OpenSSH
    # directive names. NOTE: home/linux/ssh.nix must stay on matchBlocks —
    # the workstation's home-manager-stable (25.11) has no `settings` option.
    settings = {
      "*" = {
        IdentityAgent = agentSocket;
        # Without this, ssh tries every key in the 1P agent per connection
        # and servers kick us out with "Too many authentication failures"
        # before hitting the right one.
        IdentitiesOnly = "yes";
        # Post-quantum hybrids only. macOS's /etc/ssh/crypto/apple.conf sets
        # `KexAlgorithms ^ecdh-sha2-nistp256`, which puts classical P-256
        # ahead of OpenSSH's default mlkem768x25519 for every host (nixpkgs
        # ssh reads that file too). The user config is read first, so this
        # wins. A server without a hybrid will refuse to connect: give it
        # its own block rather than loosening this one. See INV-0006.
        KexAlgorithms = "mlkem768x25519-sha256,sntrup761x25519-sha512,sntrup761x25519-sha512@openssh.com";
      };

      # ── Proxmox Servers ────────────────────────────────────────────────────

      # ── Proxmox VMs ────────────────────────────────────────────────────────

      # ── UCG Fiber ───────────────────────────────────────────────────────────
      "ucg" = {
        Hostname = "10.10.10.1";
        User = "root";
        IdentityFile = "~/.ssh/root_home.pub";
      };

      # ── Intel NUC ─────────────────────────────────────────────────────────
      # NOTE: Old ns2, migrated away from using as nameserver.
      "nuc" = {
        Hostname = "10.10.11.187";
        User = "root";
        IdentityFile = "~/.ssh/root_home.pub";
      };

      # ── DNS Servers ─────────────────────────────────────────────────────────

      "dns03" = {
        # NOTE: needs removal of physical device first.
        Hostname = "10.10.10.195";
        User = "rpi";
        IdentityFile = "~/.ssh/root_home.pub";
      };

      "dns03-wifi" = {
        # NOTE: needs removal of physical device first.
        Hostname = "10.10.10.194";
        User = "rpi";
        IdentityFile = "~/.ssh/root_home.pub";
      };

      "dns04" = {
        # NOTE: needs removal of physical device first.
        Hostname = "10.10.10.200";
        User = "rpi";
        IdentityFile = "~/.ssh/root_home.pub";
      };

      "dns04-fix" = {
        # NOTE: needs removal of physical device first.
        Hostname = "192.168.0.200";
        User = "rpi";
        IdentityFile = "~/.ssh/root_home.pub";
      };

      "ns1 10.10.10.190" = {
        Hostname = "10.10.10.190";
        User = "root";
        IdentityFile = "~/.ssh/root_home.pub";
      };

      "ns2 10.10.10.191" = {
        Hostname = "10.10.10.191";
        User = "root";
        IdentityFile = "~/.ssh/root_home.pub";
      };

      "ns1-servers 10.10.11.190" = {
        Hostname = "10.10.11.190";
        User = "root";
        IdentityFile = "~/.ssh/root_home.pub";
      };

      "ns2-servers 10.10.11.191" = {
        Hostname = "10.10.11.191";
        User = "root";
        IdentityFile = "~/.ssh/root_home.pub";
      };

      # ── NixOS Workstation ───────────────────────────────────────────────────
      "nixos" = {
        Hostname = "10.10.10.14";
        User = "donald";
        IdentityFile = "~/.ssh/donald.pub";
      };

      # ── GitHub ──────────────────────────────────────────────────────────────
      "github.com" = {
        User = "git";
        IdentityFile = "~/.ssh/github-rsa.pub";
      };

      # ── r740a (fartlab) ───────────────────────────────────────────────────
      "r740a 10.10.11.20" = {
        Hostname = "10.10.11.20";
        User = "root";
        IdentityFile = "~/.ssh/root_home.pub";
      };

      # ── r640 (fartlab) ───────────────────────────────────────────────────
      "r640a 10.10.11.21" = {
        Hostname = "10.10.11.21";
        User = "root";
        IdentityFile = "~/.ssh/root_home.pub";
      };

      # ── srv01 (fartlab) ───────────────────────────────────────────────────
      "srv01 10.10.11.40" = {
        Hostname = "10.10.11.40";
        User = "root";
        IdentityFile = "~/.ssh/root_home.pub";
      };
    };
  };
}
