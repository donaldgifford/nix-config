---
id: INV-0007
title: "Use the Beelink EQR6 to bring the Linux side level with the Mac"
status: In Progress
author: Donald Gifford
created: 2026-12-08
---

<!-- markdownlint-disable-file MD025 MD041 -->

# INV-0007: Use the Beelink EQR6 to bring the Linux side level with the Mac

<!--toc:start-->
<!-- markdownlint-capture -->
<!-- markdownlint-disable MD013 -->
- [Question](#question)
- [Hypothesis](#hypothesis)
- [Context](#context)
- [Approach](#approach)
- [Environment](#environment)
- [Findings](#findings)
  - [The hardware needs no out-of-tree drivers](#the-hardware-needs-no-out-of-tree-drivers)
  - [The Linux home config is a fork, not a platform variant](#the-linux-home-config-is-a-fork-not-a-platform-variant)
  - [The shared modules evaluate on Linux with two small changes](#the-shared-modules-evaluate-on-linux-with-two-small-changes)
  - [The workstation config cannot be evaluated from the Mac](#the-workstation-config-cannot-be-evaluated-from-the-mac)
  - [The Beelink follows the Mac's nixpkgs, not the workstation's](#the-beelink-follows-the-macs-nixpkgs-not-the-workstations)
  - [Install tooling: disko replaces the bootstrap script](#install-tooling-disko-replaces-the-bootstrap-script)
  - [Ventoy works, but not from macOS](#ventoy-works-but-not-from-macos)
  - [Password hashes are committed to a public repository](#password-hashes-are-committed-to-a-public-repository)
  - [The install: what the machine showed (2026-12-11)](#the-install-what-the-machine-showed-2026-12-11)
  - [Not yet known](#not-yet-known)
- [Conclusion](#conclusion)
- [Recommendation](#recommendation)
  - [Done on this branch](#done-on-this-branch)
  - [Next, in order](#next-in-order)
  - [Decisions for Donald](#decisions-for-donald)
- [References](#references)
<!-- markdownlint-restore -->
<!--toc:end-->

<!--docz:question:start-->
## Question

Can the Beelink EQR6 run NixOS from this flake using the same Home Manager
modules as the Mac, and can it then serve as the machine on which the Linux
side of this repo is brought level with the Mac side?

Three parts:

1. Is the hardware supported by NixOS without out-of-tree drivers?
2. Do the Mac's `home/common` modules work on Linux, and what has to change?
3. What is a repeatable way to install it from a USB stick?

<!--docz:question:end-->

<!--docz:hypothesis:start-->
## Hypothesis

The hardware should be easy: an AMD CPU with integrated graphics, with none of
the Nvidia workarounds the workstation needs. Most of `home/common` should
work on Linux, because several modules already branch on the platform. The
work is expected to be in the few places that call macOS-only tools, and in
install tooling, where the current bootstrap script is tied to the
workstation.

<!--docz:hypothesis:end-->

<!--docz:context:start-->
## Context

A Beelink EQR6 mini PC is being added: Ryzen 7 6800H (8 cores, 16 threads),
32 GB LPDDR5, 1 TB NVMe, two HDMI outputs, two 1 Gb Ethernet ports, WiFi 6,
built-in power supply. The vendor ships it with Windows 11 Pro; this unit came
with Debian instead, which is not kept. The install is over WiFi.

The Linux side of this repo has fallen behind. `home/linux.nix` imports only
`home/linux/*`, which is a fork of `home/common` from early 2026. Every
feature added since then (themes, atuin, nushell modules, herdr, rex,
ci-status, the `config/` links) landed on the Mac only. The workstation is the
only Linux host, and changes for it cannot be checked from the Mac (see
[Findings](#the-workstation-config-cannot-be-evaluated-from-the-mac)).

A new machine with simple hardware is a low-risk place to converge the two
sides: nothing on it has to keep working while the change is made.

**Triggered by:** purchase of the Beelink EQR6. Related:
[ADR-0002](../adr/0002-use-nixos-with-sway-and-nvidia-for-workstation.md),
[RFC-0001](../rfc/0001-multi-platform-nix-configuration-management.md),
[INV-0006](0006-post-quantum-readiness-of-ssh-and-git-signing-in-this-setup.md).

<!--docz:context:end-->

<!--docz:approach:start-->
## Approach

1. Look up the EQR6's components and the Linux driver for each.
2. Compare `home/linux/*` with `home/common/*` to list what has drifted.
3. Write a `beelink` host and a Home Manager entry that imports `home/common`
   on Linux, then evaluate the whole system from the Mac.
4. Fix what fails to evaluate, and confirm the Mac's own system still builds.
5. Work out the install path from USB, including Ventoy.
6. Install on the machine and run the hardware checks. **Not done yet: the
   machine has not been set up.**

<!--docz:approach:end-->

<!--docz:environment:start-->
## Environment

| Component | Version / Value |
| --------- | --------------- |
| Evaluated from | MacBook, aarch64-darwin, macOS 27.2 |
| nixpkgs (Mac and Beelink) | `nixpkgs-unstable`, 26.11 pre-release, locked 2026-10-28 |
| nixpkgs (workstation) | `nixos-26.05` |
| Kernel the Beelink config selects | 6.18.59 |
| disko | locked 2026-12-07 |
| nixos-hardware | locked 2026-12-06 |
| Ventoy | 1.1.19 (released 2026-12-04) |
| Branch | `feat/beelink-nixos-host` |

<!--docz:environment:end-->

<!--docz:findings:start-->
## Findings

Findings 1 and 7 come from published sources. Findings 2 to 6 were checked by
evaluating the configurations on the Mac. Nothing has been run on the Beelink.

### The hardware needs no out-of-tree drivers

| Component | Part | Linux driver | Confidence |
| --- | --- | --- | --- |
| CPU | Ryzen 7 6800H (Rembrandt, Zen 3+) | `amd-pstate` | High |
| Graphics | Radeon 680M, PCI `1002:1681` | `amdgpu` with Mesa, in the kernel since 5.14 | High |
| Ethernet (both ports) | Realtek RTL8111H | `r8169` | High for the driver; the part comes from Beelink's spec sheet |
| WiFi and Bluetooth | Intel Wi-Fi 6, likely AX200 | `iwlwifi`, `btusb` | High for the driver: the card came up as `wlp4s0` in the installer. AX101 is ruled out: it is CNVi and needs an Intel CPU |
| Storage | NVMe M.2 | `nvme` | High |

Beelink's page says AX200. Two reviews say AX101. Both use the same driver and
need firmware from `linux-firmware`, which the config enables with
`hardware.enableRedistributableFirmware`. The first `lspci -nn` on the machine
settles it.

One reseller lists the Ethernet ports as 2.5 Gb. Every other source, including
the listing this unit was bought from, says 1 Gb.

nixos-hardware has no Beelink module. The closest is `minisforum-um690s`, a
Ryzen 9 6900HX mini PC with the same graphics. The Beelink config uses the
generic modules instead: `common-cpu-amd`, `common-cpu-amd-pstate`,
`common-gpu-amd` and `common-pc-ssd`. Evaluation confirms they apply:
`amd_pstate=active` is on the kernel command line, microcode updates are on,
and `fstrim` is enabled.

Compared with the workstation, the Beelink config drops every Nvidia item: the
kernel parameters, the early-loaded modules, the `GBM_BACKEND` and
`WLR_NO_HARDWARE_CURSORS` variables, the hard-coded `/dev/dri/card1`, and
Sway's `--unsupported-gpu` flag.

### The Linux home config is a fork, not a platform variant

`home/linux.nix` imports nothing from `home/common`. What the workstation has
today, against the Mac:

| Area | Mac (`home/common`) | Workstation (`home/linux`) |
| --- | --- | --- |
| `config/` links (ghostty, starship, yazi, bat, btop, lazygit, themes, …) | 48 entries | None |
| zsh | zinit, zsh-vi-mode, atuin, theme hook | Older copy; about 500 lines differ |
| Shell history | atuin, synced | Plain zsh history |
| git pager and signing key | hunk and diffnav; RSA 4096 key | delta; the old Ed25519 key |
| ssh | `settings`, post-quantum key exchange only | `matchBlocks`, agent socket only |
| mise tools | Pinned in `config/mise/conf.d/global.toml`, Renovate-managed | Eight tools set to `latest` in Nix |
| Neovim | `config/nvim` linked live | lazyvim-nix module, separate plugin files |
| tmux | claude-tmux-notify, theme override | Neither |
| Not present at all | — | herdr, rex, ci-status, Claude status line, nushell modules, Berkeley Mono |

The rebuild aliases also differ: the workstation's point at `/etc/nixos`, the
Mac's at `~/code/nix-config`.

### The shared modules evaluate on Linux with two small changes

A new entry, `home/nixos.nix`, imports the same module list as
`home/darwin.nix` plus the four desktop modules from `home/linux` (sway,
waybar, wofi, swaylock). With it, `nixosConfigurations.beelink` evaluates to a
full system derivation.

Changes needed in `home/common`:

- **`mise.nix`:** `github.credential_command` calls macOS's `security`
  Keychain tool. It is now set on macOS only. On Linux mise uses its other
  token sources until a replacement is wired.
- **`shell.nix`:** the Linux rebuild aliases and `hm-diff` named
  `#workstation`. They now leave the name out, so `nixos-rebuild` picks the
  configuration matching the hostname. Same for the `justfile`.

One module is left out on Linux: `temporal-oidc.nix`, which stores its refresh
token in the Keychain.

Modules that already handled Linux and needed nothing: `ssh.nix` and `git.nix`
(1Password paths), `fonts.nix`, `packages.nix`, and `atuin.nix`, whose
background daemon becomes a systemd user service in place of a launchd agent.

After these edits the Mac's system still builds, and its mise settings still
contain the Keychain command.

### The workstation config cannot be evaluated from the Mac

Evaluating `nixosConfigurations.workstation` on the Mac fails:

```text
error: Cannot build '…-scan-user-plugins.drv'.
       Reason: platform mismatch
       Required system: 'x86_64-linux'
       Current system: 'aarch64-darwin'
```

The lazyvim-nix module builds something during evaluation, and the Mac cannot
build for x86_64 Linux. So no change to the workstation can be checked before
it is applied on the workstation itself.

The Beelink config does not have this problem, because it uses the Mac's
linked `config/nvim` in place of lazyvim-nix. Every Beelink change on this
branch was checked from the Mac.

### The Beelink follows the Mac's nixpkgs, not the workstation's

The workstation is on `nixos-26.05` with `home-manager` release 26.05. The
Beelink is on `nixpkgs-unstable` with `home-manager` master, the same pair as
the Mac.

The shared modules assume recent versions. `mise.nix` uses a setting that
needs mise 2026.10.17 or newer, and several comments in `home/common` note
that the stable Home Manager lacks an option. Using the Mac's inputs means a
module that works on the Mac is evaluated against the same code on Linux.

The cost is that the Beelink's system packages move with unstable. NixOS
generations and the boot menu's last five entries cover a bad update.

### Install tooling: disko replaces the bootstrap script

`scripts/nixos-bootstrap.sh` partitions by hand and then writes a starter
`configuration.nix` with Nvidia settings baked in. It does not install from
this flake. The README's `curl` command for it also points at a path that no
longer exists.

The Beelink uses [disko](https://github.com/nix-community/disko) instead.
`hosts/beelink/disk-config.nix` declares the same layout the script creates: a
1 GB EFI partition, 16 GB swap, and btrfs with `@`, `@home`, `@nix`, `@log`
and `@snapshots`. The one file both partitions the disk at install time and
generates the mount entries afterwards. Evaluation shows all six mount points
and the swap device, addressed by partition label.

Two install paths are written up in
[hosts/beelink/README.md](../../hosts/beelink/README.md):

- **From the Mac, with nixos-anywhere.** It connects to the booted installer
  over SSH, runs disko, installs, and writes the real
  `hardware-configuration.nix` into the checkout on the Mac. It must be run
  with `--build-on remote`, because the Mac cannot build Linux packages.
- **On the Beelink alone**, with `disko` then `nixos-install --flake`.

`hosts/beelink/hardware-configuration.nix` on this branch is provisional. It
was written by hand so the config evaluates, and is replaced during install.

### Ventoy works, but not from macOS

- Ventoy has installers for Windows and Linux only. From a Mac it needs a
  Linux VM with USB passthrough. This unit had no Windows to make it from, so
  Ventoy was not used: the minimal ISO was written straight to the stick with
  Etcher on the Mac.
- Copying images onto a finished Ventoy stick works from macOS.
- Ventoy 1.1.19 fixes a boot problem with NixOS 26.05 and newer images. One
  tester did complete an install from 26.05 on 1.1.18, so the problem is not
  universal.
- Ventoy's own tested-image list is out of date for NixOS; its newest entry is
  22.11.
- Secure Boot has to be off in the firmware in any case. NixOS as configured
  here does not boot with it on.

Writing the NixOS image straight to the stick with `dd` from the Mac is the
fallback. It gives a single-image stick.

### Password hashes are committed to a public repository

`hosts/workstation/configuration.nix` contains SHA-512 password hashes for
`root` and `donald`, and the repo is public. A hash is not a password, but it
can be attacked offline.

The Beelink needs a password for `donald` to log in at the greeter, and
`users.mutableUsers = false` means it must come from the config. On this
branch the Beelink reuses the workstation's `donald` hash, which adds no new
exposure. It differs from the workstation in three ways: root has no password
at all, SSH accepts keys only, and root cannot log in over SSH.

SSH accepts only the Home-RSA key (RSA 4096, INV-0006) since 2026-12-13.
Moving the hashes into sops-nix or agenix, and changing the passwords, is
tracked in [#168](https://github.com/donaldgifford/nix-config/issues/168).
Sudo keeps needing a password: agents run as `donald` on the Beelink.

### The install: what the machine showed (2026-12-11)

Installed with nixos-anywhere from the Mac, over WiFi, from a minimal ISO
flashed with Etcher. Notes for anyone repeating it:

- **The unit arrived with Debian, not Windows,** so the Ventoy plan was
  dropped and the ISO written straight to the stick.
- **First boots crashed.** One boot failed with squashfs errors and "failed
  to switch to sysroot"; another panicked in the CPU idle loop
  (`mwait_idle`, "Attempted to kill the idle task"). MemTest86 passed.
  Loading the BIOS's optimised defaults fixed it with no kernel parameters,
  so a previous owner's firmware settings are the likely cause. If it
  recurs, try `processor.max_cstate=1 idle=nomwait`.
- **The WiFi card works** (`wlp4s0`), but the minimal installer did not
  manage it: `wpa_cli` could not reach the service, and the image has no
  `dhcpcd`. Running `wpa_supplicant` by hand with a fixed address worked.
- **A WiFi reconnect drops the default route** and keeps the address; the
  first install attempt failed on every download until the route was put
  back. The install guide now keeps the route in place with a loop.
- **SSH from the Mac needs the key named.** The SSH config's
  `IdentitiesOnly yes` means an unknown address gets no 1Password key, and
  nixos-anywhere's `-i` wants a private key file; `--ssh-option
  IdentityFile=…/home-rsa.pub` works.
- **The disk is `/dev/nvme0n1`,** as `disk-config.nix` assumed. The generated
  hardware file matches the provisional one apart from dropping `ahci`.

### Not yet known

These need the installed system:

- Output names for the two HDMI ports. `home/linux/sway.nix` has a display
  block for the workstation's `DP-2`, which does nothing on the Beelink.
- Whether suspend and resume work.
- Whether the firmware's Secure Boot setting can be changed. One owner of a
  different EQR6 variant found it greyed out.
- Whether Rex, the theme switcher's Rex step, and the mise tools that download
  generic Linux binaries all work on NixOS.

<!--docz:findings:end-->

<!--docz:conclusion:start-->
## Conclusion

**Answer:** Yes as far as it can be checked without the machine; hardware
confirmation is pending.

1. **Hardware:** every component has an in-kernel driver. The only doubt is
   which Intel WiFi card is fitted, and both candidates use the same driver.
2. **Shared modules:** the Mac's Home Manager modules evaluate on Linux after
   two small edits and with one module left out. The convergence is far
   smaller than the size of the fork suggests, because the fork is old copies,
   not Linux-specific code.
3. **Install:** a Ventoy stick made on the Beelink's own Windows, then
   nixos-anywhere from the Mac, is a repeatable path that keeps the hardware
   file in the repo.

The Beelink is a better place than the workstation to do this work: its config
can be evaluated from the Mac, and the workstation's cannot.

<!--docz:conclusion:end-->

<!--docz:recommendation:start-->
## Recommendation

### Done on this branch

- `nixosConfigurations.beelink` in `flake.nix`, with `disko` and
  `nixos-hardware` as new inputs.
- `hosts/beelink/`: system config, disk layout, provisional hardware file, and
  the install guide.
- `home/nixos.nix`: Home Manager entry that shares `home/common` with the Mac.
- `home/common/mise.nix`, `home/common/shell.nix` and the `justfile` no longer
  assume the Mac or the `workstation` name.

The workstation and `home/linux.nix` are untouched.

### Next, in order

1. **Install the Beelink** by following `hosts/beelink/README.md`. Commit the
   real hardware file. Record the hardware-check table here.
2. **Close the Linux gaps the install shows up.** Known ones:
   - Add a Sway display block for the Beelink's outputs. Display settings are
     per host, so this likely moves out of the shared `sway.nix`.
   - Give mise a GitHub token on Linux, for example through `secret-tool` and
     gnome-keyring, which the system config already enables.
   - Make `temporal-oidc` store its token somewhere other than the Keychain,
     if it is wanted on Linux.
   - Fix the theme switcher's Rex path, which is a macOS path.
3. **Move the workstation to `home/nixos.nix`** once the Beelink has run it
   for a while. Then delete the forked files in `home/linux` (keeping sway,
   waybar, wofi and swaylock), and drop the `lazyvim-nix` input.
4. **Share the system config.** Once both hosts want the same desktop, pull
   the common part (Sway, greetd, audio, 1Password, users, Nix settings) into
   one module and keep only hardware in each host directory.
5. **Clean up.** Retire `scripts/nixos-bootstrap.sh`, and bring `README.md`
   and `CLAUDE.md` in line with the layout.

### Decisions for Donald

- **Password hashes in a public repo.** Options: keep as is; move the hash to
  a file outside the repo with `hashedPasswordFile`; or adopt a secrets tool
  such as sops-nix. Changing the password is part of any fix, since the
  current hash is already published.
- **The workstation's nixpkgs.** Step 3 is simplest if the workstation also
  moves to unstable. Staying on stable means keeping the shared modules
  compatible with two Home Manager versions.
- **Disk encryption.** The Beelink layout is unencrypted, like the
  workstation. Adding LUKS is a disko change, and has to be decided before
  install.
- **Hostname.** The config uses `beelink`.

<!--docz:recommendation:end-->

<!--docz:references:start-->
## References

- [hosts/beelink/README.md](../../hosts/beelink/README.md): install guide
- [Beelink EQR6 product page](https://www.bee-link.com/products/beelink-eqr6?variant=47885187907826)
- [Beelink EQR6 review, androidpctv](https://androidpctv.com/beelink-eqr6-review/)
- [Beelink EQR6 analysis, minipc-review](https://minipc-review.com/en/beelink-eqr6-full-analysis)
- [Beelink forum: EQ series BIOS and drivers](https://bbs.bee-link.com/d/4785-eq-series-driver-and-bios-download-?page=12)
- [Beelink forum: booting from USB](https://bbs.bee-link.com/d/3678-booting-from-usb)
- [nixos-hardware: minisforum um690s](https://github.com/NixOS/nixos-hardware/tree/master/minisforum/um690s)
- [nixos-hardware: AMD pstate module](https://github.com/NixOS/nixos-hardware/blob/master/common/cpu/amd/pstate.nix)
- [linux-hardware.org: Radeon 680M](https://linux-hardware.org/?id=pci%3A1002-1681-17aa-3b07)
- [disko: btrfs subvolumes example](https://github.com/nix-community/disko/blob/master/example/btrfs-subvolumes.nix)
- [nixos-anywhere quickstart](https://github.com/nix-community/nixos-anywhere/blob/main/docs/quickstart.md)
- [nixos-anywhere reference](https://github.com/nix-community/nixos-anywhere/blob/main/docs/reference.md)
- [Ventoy news](https://www.ventoy.net/en/doc_news.html)
- [Ventoy issue 3813: NixOS 26.05 compatibility report](https://github.com/ventoy/Ventoy/issues/3813)
- [Ventoy issue 3774: Secure Boot support and Macs](https://github.com/ventoy/Ventoy/issues/3774)
- [Ventoy 1.1.19 downloads](https://sourceforge.net/projects/ventoy/files/v1.1.19/)

<!--docz:references:end-->
