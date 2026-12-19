# Workstation

Desktop tower with an RTX 2080 Ti, on WiFi (10.10.10.14 on the LAN). A
headless remote dev box like the Beelink: the server setup they share is
`hosts/common/headless.nix` (key-only SSH, Tailscale, the network watchdog,
rootless Docker, no sleep, linger, the `op` CLI only). It keeps the Nvidia
driver for GPU work. Home: `home/nixos.nix` + `home/hosts/workstation.nix`.

The Sway desktop it used to run is still in `home/linux/`, unused, for a
possible remote desktop later.

## Host key

The workstation decrypts `secrets/workstation.yaml` with its SSH host key,
enrolled in `.sops.yaml` as `&workstation`
(`SHA256:ipsv82eiJ/RmBYW/1usOtO1naM7Z9plJnoHVleXE87k`). A reinstall makes a
new host key: enroll the new one as in `secrets/README.md` before switching.

## Switching from the desktop to headless

Do it at the keyboard: the switch stops greetd (ending the Sway session) and
changes NetworkManager's settings, which can drop the WiFi for a moment.

The Mac's `ssh.nix` maps `workstation` and `10.10.10.14` to Home-RSA; until
the Mac has run `nrs` with that, add `-i ~/.ssh/home-rsa.pub` to the `ssh`
commands below. `rex server install` needs the mapping.

1. From the Mac, before the switch, check the checkout and build it there
   (no sudo):

   ```bash
   ssh 10.10.10.14 'cd ~/code/nix-config && git pull && nixos-rebuild build --flake .'
   ```

2. At the workstation, go to a text console (Ctrl+Alt+F2), log in, and keep a
   root shell open on another (Ctrl+Alt+F3, `sudo -i`). Then, from the first:

   ```bash
   cd ~/code/nix-config
   sudo nixos-rebuild test --flake .
   ```

   Sway goes away; the console stays. Check `ssh 10.10.10.14 true` from the
   Mac and `sudo -v` on the box. If anything is wrong:
   `nixos-rebuild switch --rollback` from the root shell.

3. Make it stick: `nrs`.

## After the switch

These are the Beelink's first-boot steps (`hosts/beelink/README.md`), with
the workstation's names.

1. **gh.** Its token was in the GNOME keyring, which is gone. Log in again,
   keeping the token in a file so it works over SSH (mise reads it for the
   private aqua registry):

   ```bash
   gh auth login --insecure-storage
   ```

2. **Tailscale.** `sudo tailscale up` on the workstation and open the link.
   Then from the Mac: `ssh workstation true && echo ok`. Turn off key expiry
   for the node in the Tailscale admin console.

3. **Rex**, from the Mac over the LAN address:

   ```bash
   rex server install ssh://donald@10.10.10.14 --label workstation --channel preview
   ```

   Then on the workstation:

   ```bash
   systemctl --user daemon-reload
   systemctl --user enable rex.service
   systemctl --user restart rex.service
   rex server status            # Tailscale sign-in link the first time
   ```

   The Rex node is `workstation-rex` (`home/nixos.nix`). Turn off its key
   expiry too.

4. **op.** A service account of its own, read-only on the homelab vault, as
   in the Beelink README's 1Password section:

   ```bash
   token=$(op service-account create workstation --vault "<homelab vault>:read_items" --expires-in 90d --raw)
   op item create --category "API Credential" --title "Workstation service account" --vault Private "credential=$token"
   unset token
   op read "op://Private/Workstation service account/credential" \
     | ssh 10.10.10.14 'umask 077; mkdir -p ~/.config/op; cat > ~/.config/op/service-account-token'
   ```

   In a new shell on the workstation, `op whoami` reports a service account.

5. **Docker** is rootless: `docker run --rm hello-world` as `donald`.

6. **Claude Code** (optional): set up by hand as on the Beelink.

See `secrets/README.md` for the secrets side.
