# Beelink EQR6: install from USB

How to take the Beelink EQR6 from the Debian install it came with to the
`beelink` NixOS configuration in this repo, over WiFi. Nothing on the current
disk is kept. Background and open items are in
[INV-0007](../../docs/investigation/0007-use-the-beelink-eqr6-to-bring-the-linux-side-level-with-the-mac.md).

Nothing here has been run on the machine yet. Steps marked **(unverified)**
come from vendor forums or upstream docs; correct this file as you go.

| What | Value |
| --- | --- |
| Flake attribute | `nixosConfigurations.beelink` |
| System config | `hosts/beelink/configuration.nix` |
| Disk layout | `hosts/beelink/disk-config.nix` (disko) |
| Home Manager entry | `home/nixos.nix` |
| User | `donald`, same password and SSH key as the workstation |

## What you need

- A USB stick of 8 GB or more. It will be erased.
- The WiFi network name and password. The installer has no saved networks, and
  the installed system does not get the password either, so you type it twice:
  once in the installer and once at first boot.
- A monitor and keyboard on the Beelink.
- The Mac, on the same WiFi network, for the recommended install path. A guest
  network usually blocks devices from reaching each other; use the main one.

## 1. Before wiping

The Beelink ships with Debian here, and nothing on it is kept, so there is
little to do first.

- If Debian boots, it is a quick way to check the hardware works before the
  wipe (`lspci -k`, `ip -br link`). If it does not boot, skip it: the install
  does not need it.
- A BIOS update is optional. Beelink's updates are usually built for Windows
  or a UEFI shell stick **(unverified for this unit)**; leave it unless
  something misbehaves.

## 2. Make the USB stick

Write the NixOS image to the stick from the Mac. The stick then holds only
that one image.

1. Download the **minimal ISO, 64-bit Intel/AMD** from
   <https://nixos.org/download> and check its SHA-256:

   ```bash
   shasum -a 256 nixos-minimal-*.iso
   ```

2. Open **Etcher** (installed by the Homebrew cask in
   `hosts/macbook/darwin.nix`), choose the ISO, choose the stick, and click
   **Flash**. Etcher verifies the write when it finishes.

Without Etcher, `dd` does the same. **Check the disk number**: `dd` erases
whatever disk you name.

```bash
diskutil list                       # find the stick, e.g. /dev/disk4
diskutil unmountDisk /dev/disk4
sudo dd if=nixos-minimal-*.iso of=/dev/rdisk4 bs=4m status=progress
diskutil eject /dev/disk4
```

## 3. Firmware settings

1. Plug the stick into a **rear** USB port. One EQR owner's stick was not
   detected in other ports **(unverified)**.
2. Power on and press **Del** repeatedly to open BIOS setup.
3. On the **Security** tab, turn **Secure Boot** off. NixOS as configured here
   does not boot with it on.
4. Save with **F4**.
5. Power on again and press **F7** for the one-time boot menu. Pick the USB
   stick.

## 4. Boot the installer

1. In the stick's boot menu, pick the **Linux LTS** entry. The installed
   system runs nixpkgs' default kernel, which is the LTS series, so this
   tests the kernel you will actually run. Pick the newer-kernel entry only
   if something is missing on LTS, such as the WiFi card; in that case also
   set `boot.kernelPackages = pkgs.linuxPackages_latest;` in
   `hosts/beelink/configuration.nix`, or the installed system has the same
   gap.
2. Wait for the `nixos@nixos` prompt.
3. Join the WiFi. On this unit the card shows up as `wlp4s0`, but the
   installer's `wpa_supplicant` service does not manage it, so `wpa_cli`
   cannot connect, and the installer has no DHCP client. Connect by hand and
   give the card a fixed address: a free address on the LAN, the router as
   gateway, and the LAN's DNS server:

   ```bash
   sudo systemctl stop wpa_supplicant
   cat > /tmp/wifi.conf <<'EOF'
   network={
     ssid="<network name>"
     psk="<password>"
     key_mgmt=WPA-PSK WPA-PSK-SHA256 SAE
     ieee80211w=1
   }
   EOF
   sudo wpa_supplicant -B -i wlp4s0 -c /tmp/wifi.conf
   sudo ip addr add <address>/24 dev wlp4s0
   sudo ip route add default via <gateway>
   echo "nameserver <dns server>" | sudo tee /etc/resolv.conf
   ```

   Ignore `Failed to enable P2P Device interface`; it is harmless. The
   `key_mgmt` and `ieee80211w` lines let one config join WPA2, WPA3 and
   mixed networks. The UniFi client list shows the Beelink as connected once
   this works.

   A WiFi reconnect drops the default route but keeps the address, and the
   install then fails with `Could not connect to server` on every download.
   Keep the route in place for the length of the install:

   ```bash
   sudo sh -c 'while sleep 5; do ip route replace default via <gateway> dev wlp4s0; done' &
   ```

4. Check the network and set a root password for the Mac to log in with:

   ```bash
   ping -c 3 nixos.org
   sudo passwd root
   ```

5. Check which disk will be wiped. `disk-config.nix` expects `/dev/nvme0n1`.

   ```bash
   lsblk -d -o NAME,SIZE,MODEL
   ```

   If the 1 TB drive has another name, change `device` in
   `hosts/beelink/disk-config.nix` before installing.

6. Record the hardware for INV-0007:

   ```bash
   lspci -nn | grep -Ei 'network|ethernet|vga'
   ```

## 5. Install

Both paths erase the whole disk named in `disk-config.nix`.

### Path A: from the Mac (recommended)

[nixos-anywhere](https://github.com/nix-community/nixos-anywhere) connects
over SSH, partitions the disk with disko, installs, and reboots. The real
hardware file is written into the repo on the Mac, ready to commit.

1. On the Mac, install your SSH key for root on the installer. The SSH
   config sets `IdentitiesOnly yes` and has no entry for the installer's
   address, so name the 1Password key explicitly. `-f` and
   `PubkeyAuthentication=no` stop `ssh-copy-id` hanging on the agent:

   ```bash
   ssh-copy-id -f -o PubkeyAuthentication=no root@<beelink-ip>
   ssh -i ~/.ssh/home-rsa.pub root@<beelink-ip> true && echo ok
   ```

2. On the Mac, in the checkout that has the Beelink config:

   ```bash
   nix run github:nix-community/nixos-anywhere -- \
     --ssh-option "IdentityFile=$HOME/.ssh/home-rsa.pub" \
     --flake .#beelink \
     --target-host root@<beelink-ip> \
     --build-on remote \
     --phases disko,install,reboot \
     --generate-hardware-config nixos-generate-config ./hosts/beelink/hardware-configuration.nix
   ```

   Use `--ssh-option`, not `-i`: nixos-anywhere copies `-i` as a private key
   file, and `home-rsa.pub` is only the public half (the private key stays in
   1Password). The `Identity file /tmp/…/nixos-anywhere not accessible`
   warning is harmless.

   `--build-on remote` is required: the Mac cannot build x86_64 Linux
   packages, so the Beelink builds its own system.

   `--phases disko,install,reboot` leaves out the default `kexec` phase.
   Kexec boots a fresh installer image in memory, which would drop the WiFi
   connection you set up by hand. The USB installer is already NixOS, so it
   is not needed.

3. Approve the 1Password prompts. The Beelink reboots when the install
   finishes. Remove the stick, and on the Mac drop the installer's host key
   with `ssh-keygen -R <beelink-ip>`.
4. On the Mac, review and keep the generated hardware file:

   ```bash
   git diff hosts/beelink/hardware-configuration.nix
   ```

   It must not contain `fileSystems` or `swapDevices` entries. Those come from
   `disk-config.nix`, and a second definition conflicts.

### Path B: on the Beelink only

Use this if the Mac is not available. It clones from GitHub, so the Beelink
branch must be pushed first.

```bash
sudo -i
nix-shell -p git
git clone https://github.com/donaldgifford/nix-config /tmp/nix-config
cd /tmp/nix-config
# Until the Beelink branch is merged: git switch feat/beelink-nixos-host

# Partition, format and mount under /mnt. ERASES THE DISK.
nix --experimental-features 'nix-command flakes' run github:nix-community/disko/latest -- \
  --mode destroy,format,mount --flake .#beelink

# Replace the provisional hardware file with the real one
nixos-generate-config --no-filesystems --show-hardware-config \
  > hosts/beelink/hardware-configuration.nix
git add hosts/beelink/hardware-configuration.nix

nixos-install --flake .#beelink --no-root-passwd

# Keep the checkout, including the new hardware file, for first boot
mkdir -p /mnt/home/donald/code
cp -a /tmp/nix-config /mnt/home/donald/code/nix-config
nixos-enter --root /mnt -c 'chown -R donald:users /home/donald/code'

reboot
```

After first boot, commit the hardware file from the Beelink.

## 6. First boot

1. Log in as `donald` at the text console. The password is the workstation's.
   There is no desktop: the Beelink is headless.
2. Join the WiFi again. The installer's connection is not carried over;
   NetworkManager remembers it from here on:

   ```bash
   nmcli device wifi list
   nmcli device wifi connect "<network name>" --ask
   ```

3. Make the Beelink's GitHub key. It is generated here and never leaves the
   machine; git signs and pushes with it (`home/common/git.nix` and
   `ssh.nix` point at `~/.ssh/github` on Linux). RSA 4096 is the interim key
   type from INV-0006. No passphrase, so agents can push and sign
   unattended; if the box is ever compromised, delete the key on GitHub.

   ```bash
   ssh-keygen -t rsa -b 4096 -f ~/.ssh/github -N "" -C beelink
   cat ~/.ssh/github.pub
   ```

   On GitHub, under **Settings → SSH and GPG keys → New SSH key**, add the
   public key **twice**, both titled `beelink`: once as an **Authentication
   key** and once as a **Signing key**.

   Or from the Mac, once `ssh beelink` works (step 6). `gh` needs the two
   key scopes the first time:

   ```bash
   gh auth refresh -h github.com -s admin:public_key,admin:ssh_signing_key
   ssh beelink cat .ssh/github.pub > /tmp/beelink.pub
   gh ssh-key add /tmp/beelink.pub --title beelink --type authentication
   gh ssh-key add /tmp/beelink.pub --title beelink --type signing
   ```

4. Clone the repo to `~/code/nix-config`. The path matters: every
   `~/.config` link points into it. Clone over HTTPS with the git config
   bypassed, since the system as installed may not have the key settings yet:

   ```bash
   mkdir -p ~/code
   GIT_CONFIG_GLOBAL=/dev/null git clone https://github.com/donaldgifford/nix-config ~/code/nix-config
   ```

   Add `-b feat/beelink-nixos-host` until the Beelink branch is merged.

5. Pick a theme once, then rebuild from the checkout. The `current` theme
   link is not in git, so several tools have no colours until `theme` runs.
   Use the theme the repo has committed (the one the Mac runs, read it from
   `head -1 config/ghostty/config`): `theme` also rewrites theme lines in
   tracked files under `config/`, and another theme leaves the clone dirty,
   which blocks `git pull`.

   ```bash
   theme warm-burnout-dark
   cd ~/code/nix-config && nrs
   ```

   After this the Beelink accepts only the Home-RSA SSH key, so do it at the
   keyboard.

6. Join Tailscale, then check access from the Mac:

   ```bash
   sudo tailscale up            # on the Beelink; open the printed link
   ssh beelink true && echo ok  # on the Mac
   ```

7. Check GitHub access and signing, on the Beelink:

   ```bash
   ssh -T git@github.com        # "Hi donaldgifford! ..."
   cd ~/code/nix-config && git commit --allow-empty -m "test: signing"
   git cat-file -p HEAD | grep -c 'BEGIN SSH SIGNATURE'   # prints 1
   git reset --hard HEAD~1
   ```

   `git log --show-signature` would need an allowed-signers file, so check
   the raw commit instead. GitHub shows commits from here as **Verified**
   once pushed. Drop the test commit with the `git reset`.

8. One-time logins, in this order:

   ```bash
   gh auth login --insecure-storage   # device code; works over ssh
   atuin login -u donald              # password + encryption key (1Password)
   atuin sync
   mise install
   ```

   - `gh` first: on Linux mise reads its GitHub token from `gh auth token`
     (`home/common/mise.nix`), which the private aqua registry needs.
     `--insecure-storage` keeps the token in `~/.config/gh/hosts.yml`,
     readable only by you; the GNOME keyring is not unlocked in an ssh
     session and gh can hang waiting for it.
   - atuin syncs to `https://atuin.fartlab.dev`. `atuin status` keeps
     showing "Last sync: 1969" with record sync on; `atuin sync` reporting
     "Sync complete" is the real check.
   - mise installs prebuilt node and python (`all_compile = false`), run
     through nix-ld. A Rust "checksum failed" on the first try was a bad
     download; a second `mise install` fixed it.
   - Docker is rootless: `docker run --rm hello-world` works as `donald`
     with no `docker` group.
9. Set up Rex, from the Mac, over the LAN address (`ssh.nix` maps it to
    the Home-RSA key, and Rex runs the user's own `ssh`):

    ```bash
    rex server install ssh://donald@<beelink-ip> --label beelink --channel preview
    ```

    This puts `rex` in `~/.local/bin` on the Beelink and writes
    `rex.service` and `rex.socket` as systemd user units; lingering (in
    `configuration.nix`) keeps them up while logged out. `--label` adds the
    host to your Rex home, which the phone shares. Server flags cannot be
    passed after `--` over `ssh://`.

    For the phone, the server runs as its own tailnet node, separate from
    `tailscaled`. `home/nixos.nix` adds `--tailscale` through a drop-in,
    `rex.service.d/tailscale.conf`. The node only exists while the server
    runs, so start the server at boot rather than on the first local `rex`
    command, then restart it to pick up the drop-in:

    ```bash
    # on the Beelink, after an nrs that includes the drop-in
    systemctl --user daemon-reload
    systemctl --user enable rex.service
    systemctl --user restart rex.service
    rex server status            # shows a Tailscale sign-in link the first time
    ```

    Open the sign-in link once. Rex on the phone then lists `beelink`; if
    not, scan the QR code from `rex server tailscale pair` on the Beelink.

10. Optional: copy the Berkeley Mono font files from the Mac into
   `home/common/fonts/`. They are not in git. Ghostty falls back to another
   font without them.

## 7. Check the hardware

Run these and record the results in INV-0007.

| Check | Command | Expect |
| --- | --- | --- |
| Drivers bound | `lspci -k` | `amdgpu`, `r8169`, `iwlwifi` in use |
| CPU scaling | `cat /sys/devices/system/cpu/amd_pstate/status` | `active` |
| WiFi | `nmcli device` | A `wifi` device is listed |
| Video decode | `nix run nixpkgs#libva-utils -- vainfo` | A list of VA-API profiles |
| Both NICs | `ip -br link` | Two `enp…` interfaces |
| Firmware | `fwupdmgr get-devices` | Devices listed |

The Beelink is headless: no desktop, audio or Bluetooth, and sleep is
disabled, so there is nothing to check for those.

## Staying reachable

There is no KVM, so the box has to bring its own network back:

- WiFi power saving is off, and NetworkManager rejoins the saved network at
  boot. Its password is in the system profile, not a login keyring: check
  that `nmcli -g 802-11-wireless-security.psk-flags con show <network>`
  prints `0`.
- `net-watchdog` pings the gateway every minute. It restarts NetworkManager
  after 5 failed minutes and reboots after 15 (never in the first 30
  minutes after boot). Log: `journalctl -u net-watchdog`.
- Both wired profiles connect on their own, so an Ethernet cable is the
  fallback if WiFi fails.
- `tailscaled`, and Rex with its own tailnet node, start at boot.
- Before rebooting after a change, check the switch worked while still
  connected. `sudo nixos-rebuild switch --rollback` undoes it.

## 1Password (`op`)

There is no 1Password app here, so nothing can approve a sign-in. `op` runs
as a service account with read-only access to the homelab vault, and the
shell sets `OP_SERVICE_ACCOUNT_TOKEN` from `~/.config/op/service-account-token`
when that file exists (`home/common/shell.nix`). The token is not in the repo.

From the Mac, once (the token is shown only once, so store it straight away):

```bash
token=$(op service-account create beelink --vault "<homelab vault>:read_items" --expires-in 90d --raw)
op item create --category "API Credential" --title "Beelink service account" --vault Private "credential=$token"
unset token
op read "op://Private/Beelink service account/credential" \
  | ssh beelink 'umask 077; mkdir -p ~/.config/op; cat > ~/.config/op/service-account-token'
```

Then, in a new shell on the Beelink: `op whoami` reports a service account
and `op vault list` lists only the homelab vault.

- Every process running as donald can read that vault, agents included.
  Keep it read-only.
- While the variable is set, `op` ignores personal sign-ins. For your own
  vaults: `env -u OP_SERVICE_ACCOUNT_TOKEN op signin`.
- The token expires after 90 days: repeat the steps above, then delete the
  old service account on 1password.com.

## Day to day

```bash
nrs          # rebuild and switch (sudo)
nrt          # try a build without making it the boot default
nrd          # build and show what would change
just build   # same as nrd, via the justfile
```

To roll back, pick an older generation in the boot menu, or run
`sudo nixos-rebuild switch --rollback`.
