{
  config,
  pkgs,
  lib,
  ...
}:

let
  # 1Password SSH agent, Mac only. The Linux hosts use key files such as
  # ~/.ssh/github, so nothing waits on a 1Password approval.
  agentSocket = "\"~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock\"";

  # Keys offered to the homelab hosts, new one first. "Home-RSA" (RSA 4096)
  # replaces "root_home" (Ed25519); both are offered until every host has
  # the new key in authorized_keys, then root_home goes. See INV-0006.
  homelabKeys = [
    "~/.ssh/home-rsa.pub"
    "~/.ssh/root_home.pub"
  ];
in
{
  # Public half of the 1Password item "Github-RSA" (RSA 4096). ssh uses it to
  # pick that key out of the 1Password agent; the private half never leaves
  # 1Password. RSA is the interim type until 1Password and GitHub accept
  # ssh-mldsa44-ed25519. See INV-0006.
  home.file.".ssh/github-rsa.pub".text = ''
    ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDhrrr+3SOUeZ99giiuZGsu2zNvfTEjWPzMhnbz+AtUKloseiBxQXnnXyGRibcBwzV78obO+umnB6grWBs+r21SJUr5tFWeKLvl1Qb4ZXcbekeAC7hXFa8SDULG5G3Ow+uB9xGB2en6bZ7PGLQ0ulAF6AII8igiouxin3zYKxLFfUkxgqs4lj4HGSYUFbu5vQoqx4yRYJzGMW/fz9Y/ROjyn8hCAazDQZnCp+8oIZPqZDUqemqMbWaPkbiYbYLXHOeWBmfyQJsc6gdLdC6zTkU10d4gBJQnk3EsP7mvJk9bolKAC4ad5QKoZfrhKqyJZjsrcmX5LcZ5h4T7EdgowKMFZXaUJWkVBEphGZlZuhKIFX7E2DvhAGAr/iWcinCcElQ2JZ47dlNAoCy8I+GWCCmC+D+KtbE8AXhXwjp0e/aaZIiMmMkC6FwvkAXjgLUeUkW0RdblKOFIrfVZIJ60OGwp51gs3DpIw0h2BRnUIPs8KDJfU2MKLj+bTCj99VBy6/zSjIeSqPxwzcPPNvU1NOL68wwW/CUcALENk+y7vH2xtSIlMmP4jOOGKPOWLF4DVXiR1jKDQpRzg2XU6TUxmNQ0xwYLSXEshA2F19nvK3AH6J3RlVCOk/ROtEigZJ4ujww0i27jMu5Ikum6YZ5/8sY3ziCs+eM7sBNQcb7EH29B1w== Github-RSA
  '';

  # Public half of the 1Password item "Home-RSA" (RSA 4096), the homelab
  # login key.
  home.file.".ssh/home-rsa.pub".text = ''
    ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQC+1rrytuxC/MXh12LYgjCaOA+bD3Xm4tr2QEo9KnQ75AdfnovDafms1Zh+l+rhmS4neuJjt2uaqqXnm/X87nRKlqmiF0q8JEGtgbHEOhACtH7bFGDEmcK0fsdm+s3wtzTShMWpMW1Ilx0YY5Ng0GyVCODFmIO9GiaGshceoDKOlA5LvXjym8xQLoCMDAfRrmQnhVc4qfg2gFWiOktgXKDS7g749BFAZOM0+568l6gc3uEdv/quVa/AX5KHaH45DrY7kMm5z75xv57EVuuDYxtv8j01sjWWlfKxhrWVEuvDIFXU84Gizh4N1LRwfPHbOteWk1fFgOBkF0/6c1DhzkyZswWG6EKvNX0XOrFPVS9LOu6i/rBVI4rS6G2IBJGrY0zuRThzgGQUYvjHMAYSe1wDbkPmAO3PVVBBt2bIDMXH1y9ytzMOk6gRialVsgVUizFnzh/C5mcpgDQ9V8utAPv9rJU2mv5rLEIo5w0dR6hhxZx7czyccxHwvhjy50+KAuO4xuHkSB+BgC7QodsEguLToqKsU5X2BWYbA+IPUTrPVxlhCtTc5wTiPdn0ssnyLx36tn8fAhFjA+x/wMQVg3W+HJIf/EcisoksPg27IToU3Qtt52uCJBuZl6h6/IigFJS0oH1xmaIynAvOdF0Z0tF6wj9rmGYr+0iwJ5XRB5NC9w== Home-RSA
  '';

  # Public half of the 1Password item "exe-dev" (RSA 4096), my personal
  # exe.dev key. exe.dev treats any key it does not know as a new user, so
  # ssh must offer exactly this one.
  home.file.".ssh/exe-dev.pub".text = ''
    ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQC4LeWRrTrk+L+yKA4oxsZ+Y3y1UYdcFr+acu4QmaST4mG4cT4lZdyv0c7vE1JNml+b6K1kWj4luYU0s1Up9/GCRYS+SKKxgf3gzcjmVhFFy/fu2wIWb6xx/buxwrNYTGXBUmM+bFTLgtNm6X3pzOBIYYQfkUaSZCKXnqmb7pW5h9kcVjuHn+crWpEaxODLq1k3hbcrzCguIKhJUolDtS/Iq1To+e+3qP5frgKsW2dMfp6moe2W4wbYV3dy7rYjgpddjrN3EZX6HqL2kPGGWo1WP/6RWQ8aMo3yQI4w5cZ/bL6ciPjAisuE2B0sVaPGvev2oCnO5ehWBG+vuGdKd5uCWaXUsLxWzkT9u9V1pxEcrapRs1G8MM4mV4REff5YefjnFFRfxS4oHAa3HSDdM4MYkiEEhKQjYiRxIPdVTk/2HyfbuFTQK9PXvajJE6PZxP2AM33H3x4mc+3rUr7vC1RBALiKmKcDtaYyy1ZAjSvUIQVMpHlFQmnIKTXsJYaonSQBN/ZM/0OAtyFESoesA6kyCcdpCkaBt/uvTWFOgxdYWm4N9KyxGJAyYmPU6Mg0qtRqSrGvlq69RHgCQv+Dcuy5Jgfznv3S32w3llAjNntSZRPoucHpASONZKgP+JQkShNn4ZysyeiHV72DCbNIo+DvC9QU0aLBcG0PX5Zl/UCIQQ== exe-dev
  '';

  # Public half of the 1Password item "exe-dev-agent" (RSA 4096, homelab
  # vault), the key exe.dev knows as "agent". The 1Password agent serves it
  # through config/1Password/ssh/agent.toml.
  home.file.".ssh/exe-dev-agent.pub".text = ''
    ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQCp/dA/xKJq5w1KDNYOAiS6PnCieKdyzK2eNzUqJ5vq/CUILjpHoCylSTJGSSznkjzvQDKudbj5ALqbGYDKDXHK9W6KnIuv/sd+RH25r2JaYq6L87XPaHvJVTGPsUNe2XT5vZE0EUDCUxyzdWwOwtgCB5xyVZzAXTL6mCf2c5hIaqqqnmuvF8aTEUI3KZ9IO//GARTq9K8fwUl7mGl3l6mcwHBDDwO7G8u2tgqsl6op55AAEwpcC8Y1IBizaVcS7cSR1kF2N09W1eLDdOInii5o3Zm36c6Yr+dcWQDeRh8JtwBHZedcwTlQxL+FdgsBoGR6w7MC6OO841xtPZlvRa9JHYmNF2ssfh9ejcIcIoy5lKa31MNCY/10QEHw7KOi/umB76HYTWr7VUJFHfklWOGXiauiRdkiznzc6dls0ms9rVvCkEvAqIpZzfM5/ucLtgirbTaIMKu1t7toZ5a5j6/JL6A/L1rs0SKlgq/bDG9veZvUp2SGOobVY3YIr4S/xvOjVKJy97QI2w0xBPICLGB4arHKH2zS9I/04FV120A+v6NRACQcsWuH1MwtLD9bb6bm2+v5doh4WCyRj0PJxXlzq1jruBgITVLkCXDy9TmScDche1WnEpQ5ySzbipPJCRttw859dICblL4/raAWpwvrMCyFq9TxlnKzM84x3y2ltw== exe-dev-agent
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
    # directive names.
    settings = {
      "*" = lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin { IdentityAgent = agentSocket; } // {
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
        IdentityFile = homelabKeys;
      };

      # ── Intel NUC ─────────────────────────────────────────────────────────
      # NOTE: Old ns2, migrated away from using as nameserver.
      "nuc" = {
        Hostname = "10.10.11.187";
        User = "root";
        IdentityFile = homelabKeys;
      };

      # ── DNS Servers ─────────────────────────────────────────────────────────

      "dns03" = {
        # NOTE: needs removal of physical device first.
        Hostname = "10.10.10.195";
        User = "rpi";
        IdentityFile = homelabKeys;
      };

      "dns03-wifi" = {
        # NOTE: needs removal of physical device first.
        Hostname = "10.10.10.194";
        User = "rpi";
        IdentityFile = homelabKeys;
      };

      "dns04" = {
        # NOTE: needs removal of physical device first.
        Hostname = "10.10.10.200";
        User = "rpi";
        IdentityFile = homelabKeys;
      };

      "dns04-fix" = {
        # NOTE: needs removal of physical device first.
        Hostname = "192.168.0.200";
        User = "rpi";
        IdentityFile = homelabKeys;
      };

      "ns1 10.10.10.190" = {
        Hostname = "10.10.10.190";
        User = "root";
        IdentityFile = homelabKeys;
      };

      "ns2 10.10.10.191" = {
        Hostname = "10.10.10.191";
        User = "root";
        IdentityFile = homelabKeys;
      };

      "ns1-servers 10.10.11.190" = {
        Hostname = "10.10.11.190";
        User = "root";
        IdentityFile = homelabKeys;
      };

      "ns2-servers 10.10.11.191" = {
        Hostname = "10.10.11.191";
        User = "root";
        IdentityFile = homelabKeys;
      };

      # ── Workstation (dev box) ───────────────────────────────────────────────
      # Like the Beelink: Tailscale with MagicDNS, Home-RSA only
      # (hosts/workstation/configuration.nix).
      "workstation" = {
        Hostname = "workstation";
        User = "donald";
        IdentityFile = "~/.ssh/home-rsa.pub";
      };

      # Its LAN address, for when the Mac's Tailscale is off. A DHCP lease:
      # reserve it in UniFi or update this if it changes.
      "10.10.10.14" = {
        User = "donald";
        IdentityFile = "~/.ssh/home-rsa.pub";
      };

      # ── Beelink (dev box) ───────────────────────────────────────────────────
      # Reached over Tailscale; "beelink" resolves through MagicDNS. Accepts
      # only Home-RSA (hosts/beelink/configuration.nix).
      "beelink" = {
        Hostname = "beelink";
        User = "donald";
        IdentityFile = "~/.ssh/home-rsa.pub";
      };

      # Its LAN address, for when the Mac's Tailscale is off; tools that take
      # only an ssh:// URL (`rex server install`) get the right key this way.
      # A DHCP lease: reserve it in UniFi or update this if it changes.
      "10.10.10.66" = {
        User = "donald";
        IdentityFile = "~/.ssh/home-rsa.pub";
      };

      # ── GitHub ──────────────────────────────────────────────────────────────
      # macOS: the 1Password key. Linux: a key file generated on the machine
      # (no 1Password agent there); see localGithubKey in git.nix.
      "github.com" = {
        User = "git";
        IdentityFile =
          if pkgs.stdenv.hostPlatform.isDarwin then "~/.ssh/github-rsa.pub" else "~/.ssh/github";
      };

      # ── exe.dev ─────────────────────────────────────────────────────────────
      # Never run a bare `ssh exe.dev` with an unregistered key: exe.dev
      # starts a new-user registration for it.
      "exe.dev *.exe.xyz" = {
        IdentityFile = "~/.ssh/exe-dev.pub";
        IdentitiesOnly = "yes";
        # Every VM (NAME.exe.xyz) is reached through exe.dev's own SSH front
        # end and presents exe.dev's host keys, so check a new VM against the
        # exe.dev entries already in known_hosts instead of trusting each
        # new name on first use. Fingerprints: https://exe.dev/docs/faq/host-key
        HostKeyAlias = "exe.dev";
      };

      # Same service, logged in with the "agent" key.
      "exe-agent" = {
        Hostname = "exe.dev";
        IdentityFile = "~/.ssh/exe-dev-agent.pub";
        IdentitiesOnly = "yes";
      };

      # ── r740a (fartlab)───────────────────────────────────────────────────
      "r740a 10.10.11.20" = {
        Hostname = "10.10.11.20";
        User = "root";
        IdentityFile = homelabKeys;
      };

      # ── r640 (fartlab) ───────────────────────────────────────────────────
      "r640a 10.10.11.21" = {
        Hostname = "10.10.11.21";
        User = "root";
        IdentityFile = homelabKeys;
      };

      # ── srv01 (fartlab) ───────────────────────────────────────────────────
      "srv01 10.10.11.40" = {
        Hostname = "10.10.11.40";
        User = "root";
        IdentityFile = homelabKeys;
      };
    };
  };
}
