# Secrets

Encrypted with [sops](https://github.com/getsops/sops) and decrypted on each
host by [sops-nix](https://github.com/Mic92/sops-nix) at activation
(#168). Only encrypted files are committed; the values never appear in git
in plain form.

| File | Host | Holds |
| --- | --- | --- |
| `beelink.yaml` | beelink | `donald-password-hash` (`hashedPasswordFile`) |
| `workstation.yaml` | workstation | `donald-password-hash` (`hashedPasswordFile`) |
| `claude.json` | all three, the Mac included | Claude Code `autoMode` rules (`home/common/claude.nix`); `otelHeaders` is unused since traces go through the collector |

## Keys

`.sops.yaml` (repo root) lists who can decrypt each file:

- **Me.** An age key kept only in 1Password (item `sops age key`, Private
  vault). On the Mac, `SOPS_AGE_KEY_CMD` (`home/darwin.nix`) has sops read it
  with `op read`, so no key file sits on disk.
- **The host.** An age key derived from its SSH host key. The host decrypts
  with `/etc/ssh/ssh_host_ed25519_key` (`sops.age.sshKeyPaths`), so a
  reinstall that regenerates host keys needs the new recipient added.

The Mac is a recipient too (`macbook`), with the same host-key scheme, through
sops-nix's nix-darwin module. `claude.json` is decrypted whole to
`/run/secrets/claude-settings`, readable only by the login user.

## Edit a secret

```bash
sops secrets/beelink.yaml          # opens $EDITOR on the plain text
```

A new password hash: `mkpasswd -m sha-512` (on the Beelink:
`nix shell nixpkgs#mkpasswd`), then paste it into `donald-password-hash`.

## Add a host

```bash
ssh <host> cat /etc/ssh/ssh_host_ed25519_key.pub | ssh-to-age
```

Add the result to `.sops.yaml` with a `creation_rules` entry for
`secrets/<host>.yaml`, then create the file with `sops secrets/<host>.yaml`.
After changing the recipients of an existing file:
`sops updatekeys secrets/<file>.yaml`.

## Before switching a host to a new secret

The hosts set `users.mutableUsers = false`. If a host can't decrypt its
file, `donald` ends up with no password: SSH keys still work, but sudo does
not. So, on the host:

1. Check it decrypts with the host key:
   ```bash
   sudo nix shell nixpkgs#sops nixpkgs#ssh-to-age -c sh -c \
     'SOPS_AGE_KEY=$(ssh-to-age -private-key -i /etc/ssh/ssh_host_ed25519_key) sops decrypt secrets/<host>.yaml' >/dev/null && echo OK
   ```
2. Keep a root shell open (`sudo -i`) in a second session.
3. `nrt` (activate, not the boot default), then check `sudo -v` with the
   password in a new session.
4. Only then `nrs`. If anything fails, `nixos-rebuild switch --rollback` from
   the root shell.
