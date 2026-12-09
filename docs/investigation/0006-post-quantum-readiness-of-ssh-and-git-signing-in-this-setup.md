---
id: INV-0006
title: "Post-quantum readiness of SSH and git signing in this setup"
status: In Progress
author: Donald Gifford
created: 2026-12-03
---

<!-- markdownlint-disable-file MD025 MD041 -->

# INV-0006: Post-quantum readiness of SSH and git signing in this setup

<!--toc:start-->
<!-- markdownlint-capture -->
<!-- markdownlint-disable MD013 -->
- [Question](#question)
- [Hypothesis](#hypothesis)
- [Context](#context)
- [Approach](#approach)
- [Environment](#environment)
- [Findings](#findings)
  - [What the sources say](#what-the-sources-say)
  - [The laptop has been using classical key exchange](#the-laptop-has-been-using-classical-key-exchange)
  - [The laptop's client cannot make the final key type](#the-laptops-client-cannot-make-the-final-key-type)
  - [Almost every key is on the weak list](#almost-every-key-is-on-the-weak-list)
  - [Nothing can move to the ML-DSA key type today](#nothing-can-move-to-the-ml-dsa-key-type-today)
  - [The interim key type works everywhere today](#the-interim-key-type-works-everywhere-today)
  - [OpenSSH 10.6 is available to the laptop through the flake](#openssh-106-is-available-to-the-laptop-through-the-flake)
  - [The workstation's SSH server allows password login](#the-workstations-ssh-server-allows-password-login)
  - [PGP keys are RSA or older, and none can be post-quantum yet](#pgp-keys-are-rsa-or-older-and-none-can-be-post-quantum-yet)
  - [Private key files are left on the laptop's disk](#private-key-files-are-left-on-the-laptops-disk)
  - [Outside support for ML-DSA keys, rechecked on 2026-12-05](#outside-support-for-ml-dsa-keys-rechecked-on-2026-12-05)
  - [The YubiKey can hold RSA 4096 keys, but only as OpenPGP keys](#the-yubikey-can-hold-rsa-4096-keys-but-only-as-openpgp-keys)
- [Conclusion](#conclusion)
  - [Exposure level](#exposure-level)
- [Recommendation](#recommendation)
  - [Now, with little or no interruption](#now-with-little-or-no-interruption)
  - [Now, with a short planned change](#now-with-a-short-planned-change)
  - [Needs an app or another change first](#needs-an-app-or-another-change-first)
  - [Not looked at](#not-looked-at)
- [References](#references)
<!-- markdownlint-restore -->
<!--toc:end-->

<!--docz:question:start-->
## Question

Does anything this repo manages need to change now, in response to the NSA's
advice of 2026-12-02 to move to post-quantum cryptography?

"This repo manages" means the SSH client and its config, git signing, the
1Password SSH agent wiring, and the NixOS workstation's SSH server.

<!--docz:question:end-->

<!--docz:hypothesis:start-->
## Hypothesis

Key exchange is probably fine already, because recent OpenSSH uses a
post-quantum hybrid by default. The keys are probably all Ed25519, which the
advice now treats as weak, and replacing them will depend on tools this repo
does not control.

<!--docz:hypothesis:end-->

<!--docz:context:start-->
## Context

On 2026-12-02 the NSA advised an immediate move to post-quantum cryptography.
Filippo Valsorda's reading of the advisory is that 256-bit elliptic curves
(P-256, X25519, Ed25519) are now treated as unsafe, probably because of a
classical attack and not a quantum computer. The advisory's interim choices
are RSA 3072 or larger and P-384. Its targets are ML-KEM for key exchange and
ML-DSA for signatures. For SSH, his one line of advice is to update to
OpenSSH 10.6 and rotate to `ssh-mldsa44-ed25519` keys.

This document covers the laptop and workstation setup in this repo. The
homelab hosts, the cluster and TLS are covered by a separate investigation in
the private `homelab` repo.

This repo is public. Fingerprints, 1Password item ids, and the list of which
hosts trust which key are left out on purpose. They are in the homelab
investigation.

**Triggered by:** the NSA advisory of 2026-12-02

<!--docz:context:end-->

<!--docz:approach:start-->
## Approach

1. Read the analysis and check each claim against a primary source: the
   OpenSSH release notes, RFC 10024, and the 1Password and GitHub docs.
2. Check the SSH client on the laptop: version, key exchange methods and key
   types (`ssh -V`, `ssh -Q kex`, `ssh -Q key`).
3. List the SSH keys in 1Password by type and size, from each item's public
   key. No private key was read.
4. Trace where this repo uses each key: `home/common/ssh.nix`,
   `home/common/git.nix`, `config/git/config`, and
   `hosts/workstation/configuration.nix`.
5. Open a connection to each host in the SSH config and to github.com, and
   record the key exchange method each one negotiated.
6. Evaluate the flake for the OpenSSH version each machine would get.

Nothing was changed: no key was generated or rotated.

<!--docz:approach:end-->

<!--docz:environment:start-->
## Environment

| Component | Version / Value |
| --------- | --------------- |
| Laptop SSH client | `OpenSSH_10.5p1, LibreSSL 3.3.6`, Apple's build at `/usr/bin/ssh` |
| macOS | 27.2, Apple Silicon |
| nixpkgs `openssh`, laptop flake input | 10.6p1 |
| nixpkgs `openssh`, workstation flake input | 10.5p1 |
| Homebrew `openssh` | 10.6p2 |
| Newest OpenSSH release | 10.6p2, released 2026-11-05 |
| 1Password app | 8.12.46 |
| Homelab SSH servers | OpenSSH 10.0p2 on Debian 13 |

<!--docz:environment:end-->

<!--docz:findings:start-->
## Findings

### What the sources say

| Claim | Checked against | Result |
| --- | --- | --- |
| The NSA text itself | nsa.gov press release and the advisory PDF | **Not read.** Both return HTTP 403. Known only through quotes in the analysis. |
| `ssh-mldsa44-ed25519` exists | OpenSSH release notes | Confirmed. 10.4 added it as experimental; 10.6 (2026-10-06) enabled it. |
| OpenSSH 10.6 is the version to use | OpenSSH release notes | Confirmed. Keys made with the experimental support "must be regenerated and/or removed". |
| Post-quantum key exchange in SSH | OpenSSH release notes | `mlkem768x25519-sha256` has been the default since 10.0 (2025-04-09). |
| RFC 10024 covers hybrids | rfc-editor.org | Confirmed, but it is a TLS 1.3 document. It does not cover SSH. |
| A fuller "what should you do" post | words.filippo.io | Does not exist yet. |

### The laptop has been using classical key exchange

This is the main finding, and it contradicts the hypothesis.

macOS ships a system SSH config, `/etc/ssh/crypto/apple.conf`, which is
included for every host. It contains:

```text
KexAlgorithms ^ecdh-sha2-nistp256
```

The `^` puts that method at the front of the list. So the laptop asks for
classical P-256 key exchange first, ahead of OpenSSH's own default, and every
server accepts it.

| Test | Negotiated |
| --- | --- |
| Apple client, real config, github.com | `ecdh-sha2-nistp256` |
| Apple client, real config, a homelab host | `ecdh-sha2-nistp256` |
| Same client with the system config bypassed (`-F /dev/null`) | `mlkem768x25519-sha256` |

P-256 is one of the curves the advisory treats as unsafe, and key exchange is
what protects a recorded session. Every SSH session from this laptop,
including git traffic to GitHub over the internet, has been set up this way.
The file is dated February 2026; how long it has been in effect was not
established.

The servers are not the problem. Every host that answered, and github.com,
offers `mlkem768x25519-sha256` and uses it when the client asks. That hybrid
combines ML-KEM with X25519, so a session stays private unless both halves
are broken. Two hosts in the config did not answer and are unknown.

The nixpkgs build of OpenSSH reads the same system file, so installing it
does not fix this by itself.

### The laptop's client cannot make the final key type

Apple's OpenSSH 10.5 lists the key type as
`ssh-mldsa44-ed25519@openssh.com`. That is the experimental name from 10.4.
OpenSSH 10.6 uses the name without the suffix and does not accept the
experimental keys.

A key generated on this laptop today would have to be thrown away after an
upgrade.

### Almost every key is on the weak list

1Password holds 14 SSH key items. By type:

| Type | Count | Standing under the advisory |
| --- | --- | --- |
| Ed25519 | 9 | Treated as weak |
| RSA 2048 | 3 | Last resort only |
| RSA 3072 | 1 | Interim choice |
| RSA 4096 | 1 | Interim choice |

The keys this repo uses or names:

| 1Password item | Type | Used here for | Where in this repo |
| --- | --- | --- | --- |
| `donald` | Ed25519 | Signing every commit and tag; login to the workstation | `home/common/git.nix`, `home/linux/git.nix`, `hosts/workstation/configuration.nix` |
| `Github` | Ed25519 | Logging in to GitHub | `home/common/ssh.nix` (`github.com` block) |
| `root_home` | Ed25519 | Logging in to the homelab hosts | `home/common/ssh.nix` (every homelab block) |
| `cgforge-donald` | Ed25519 | Nothing at present. See the note below. | None |

`config/git/config` named `donald` and `cgforge-donald`, but nothing linked
that file into place, so git never read it. It was removed on 2026-12-06.
The override it held, a separate email and signing key for repos under
`~/code/cgforge/`, is not in the git config Home Manager generates, and
that directory does not exist on the laptop. So the CGForge key signs
nothing here today.

Two more Ed25519 keys in the agent log in to GitHub from other devices. This
repo does not name them.

### Nothing can move to the ML-DSA key type today

Four things block it. Three are outside this repo.

| Blocker | Evidence | Who can fix it |
| --- | --- | --- |
| The laptop client is 10.5 | `ssh -V` | This repo: install 10.6 (done on this branch) |
| The homelab servers run OpenSSH 10.0p2 | Server banner on each connection | The homelab; Debian 13 has had 10.6p2 in backports since 2026-12-03 |
| 1Password's agent documents only Ed25519 and RSA keys | 1Password docs. A community feature request says ML-DSA keys do not work. Not tested. | 1Password |
| GitHub does not document ML-DSA keys | GitHub docs. A community discussion says they are rejected. Not tested. | GitHub |

Every key here is served by the 1Password agent, and git signing goes through
1Password's `op-ssh-sign`. So 1Password is the hard dependency for both login
and signing.

### The interim key type works everywhere today

RSA 3072 or larger is the advisory's interim choice. 1Password can create and
serve RSA keys, GitHub accepts RSA 4096, and every homelab server that
answered offers the `rsa-sha2-512` signature method.

### OpenSSH 10.6 is available to the laptop through the flake

| Source | Version | Notes |
| --- | --- | --- |
| nixpkgs, at the laptop's pinned rev | 10.6p1 | Pinned by `flake.lock`, bumped by Renovate |
| Homebrew | 10.6p2 | Upgrades on every switch |
| Apple | 10.5p1 | Changes only with a macOS update |

Home Manager has a `programs.ssh.package` option in the version this flake
uses (checked by evaluating the flake).

### The workstation's SSH server allows password login

`hosts/workstation/configuration.nix` sets `PasswordAuthentication = true`.
The same file, in this public repo, holds the user's password hash. Root login
is key-only. The server offers post-quantum key exchange first, and classical
methods after it.

The workstation's flake input gives it OpenSSH 10.5p1, so it has the same
experimental key type as the laptop. The machine was unreachable during this
investigation, so the running version was not confirmed.

### PGP keys are RSA or older, and none can be post-quantum yet

Commit signing here uses SSH keys, so PGP keys are not part of the daily
path. They still matter in two places.

Keys registered on the GitHub account, which verify older commits:

| Key id | Type | State |
| --- | --- | --- |
| `0F92821B61D64121` | DSA 3072 with ElGamal 3072 | Valid to 2028-12-29 |
| `DB322CD08032178C` | RSA 3072 | Expired 2026-04-04 |
| `9352A0DA14B998B9` | RSA 4096 | Expired 2026-06-30 |

Keys this laptop holds the private half of:

| Key id | Type | Used for |
| --- | --- | --- |
| `2E2CEA0BC2BD8D59` | RSA 4096 | Signing release packages. Referenced by the release config of about fifteen repos. Registered on the GitHub account on 2026-12-05. |
| `53F0F54287D7AD23` | RSA 4096 | Signing the tflint plugin |

- **None is an elliptic-curve key,** so the suspected attack does not apply.
  RSA 4096 is inside the advisory's interim guidance. DSA is on the
  advisory's list of algorithms to move off, by the analysis's account.
- **Removing a key from GitHub** turns every commit it signed to Unverified.
  The old keys should stay.
- **Post-quantum PGP signatures are not available.** GnuPG 2.5.24, the
  version installed, lists Kyber as its only post-quantum algorithm
  (`gpg --version`), and Kyber is for encryption. The standard exists: RFC
  9980, June 2026, defines ML-DSA composites for OpenPGP. GnuPG follows a
  different specification, and its maintainer's stated target for
  post-quantum signing is summer 2027. Both of those points come from a
  search summary and were not read at the source.
- **A copy of the package signing key sat in `~/.ssh`** as a plain file with
  no passphrase. The same key is in the GnuPG keyring and in 1Password
  (compared by fingerprint), so the file was deleted on 2026-12-05.

### Private key files are left on the laptop's disk

`~/.ssh` held eleven private key files from before the move to the 1Password
agent. The SSH config points only at `.pub` files, so none is used for login
through that config. They are not managed by this repo.

Each file's fingerprint was compared with the public key of every 1Password
SSH Key item on 2026-12-05.

| File | Type | In 1Password | Result |
| --- | --- | --- | --- |
| `admin_poop_systems` | Ed25519 | Yes | Deleted |
| `donald` | Ed25519 | Yes | Deleted |
| `github` | Ed25519 | Yes | Deleted |
| `remote-claude-2` | Ed25519 | Yes | Deleted |
| `root_home` | Ed25519 | Yes | Kept. A config in another repo reads the file by path. |
| `cgforge_demo` | Ed25519 | No | Kept. The file is the only copy. |
| `democratic-csi` | Ed25519 | No | Kept. The file is the only copy. |
| `deploy_key_api` | Ed25519 | No | Kept. The file is the only copy. |
| `deploy_key_demo` | Ed25519 | No | Kept. The file is the only copy. |
| `id_rsa` | RSA 4096 | No | Kept. The file is the only copy. |
| `terraform-proxmox` | Ed25519 | No | Kept. The file is the only copy. |

- **Ten of the eleven had no passphrase.**
- **Two were readable by other users on the laptop:** `remote-claude-2` and
  `terraform-proxmox`.
- **The six with no 1Password item** are not named in any repo under
  `~/code`. Whether a server or a GitHub deploy key setting still trusts
  them was not checked.
- **After the deletions,** logins to GitHub and two homelab hosts through the
  agent still work.

### Outside support for ML-DSA keys, rechecked on 2026-12-05

| Party | State | Source |
| --- | --- | --- |
| GitHub | No change. The docs list Ed25519, RSA and the two security-key types. Two community discussions (214623, 214640) ask for `ssh-mldsa44-ed25519`; no GitHub staff answer was found. | GitHub docs, read. Discussions, from a search summary. |
| 1Password | No change. The agent docs name Ed25519 and RSA. The feature request has nine replies, none from 1Password staff. 1Password shipped ML-DSA for passkeys in 8.12.44, which does not cover SSH. | Agent docs and the feature request, read. The passkey release, from a search summary. |
| Debian 13 | **Changed.** OpenSSH 10.6p2 was accepted into `trixie-backports` on 2026-12-03. Stable stays on 10.0p1. | Debian package tracker, read. |
| Proxmox VE | Staff say cluster SSH already negotiates the hybrid key exchange on Debian 13, that there is no post-quantum host key option yet, and that they will look again when ML-DSA arrives with a later OpenSSH. No word on using the backport. | Proxmox forum thread, read. |

The Debian backport removes the server-side blocker in principle. Installing
it on the Proxmox hosts is a homelab decision and is not covered here.

### The YubiKey can hold RSA 4096 keys, but only as OpenPGP keys

The YubiKey here is a 5C Nano on firmware 5.2.4 (`ykman info`). Firmware on
a YubiKey cannot be updated.

| YubiKey function | RSA 4096 on 5.2.4 | Other types inside the interim guidance | Source |
| --- | --- | --- | --- |
| OpenPGP | Yes | P-384 | Yubico technical manual: RSA 4096 has no firmware limit; ECC from 5.2.3 |
| PIV | No. RSA 3072 and 4096 need firmware 5.7. | P-384 | Yubico technical manual, PIV algorithm table |
| FIDO2 (`ed25519-sk`, `ecdsa-sk`) | No. These key types are Ed25519 or P-256 only. | None | GitHub docs for the key types |

- **The OpenPGP slots are in use.** They hold three RSA 2048 keys created on
  2021-06-05 (`gpg --card-status`). The GnuPG keyring on this laptop has no
  public key for them. Loading new keys replaces them.
- **RSA 4096 on this YubiKey was not tested.** The answer comes from Yubico's
  documentation only.
- **The 1Password SSH keys cannot move to the YubiKey as they are.** The
  YubiKey would need them imported as OpenPGP keys, and then SSH would use
  GnuPG's agent for them instead of 1Password's.
- **The RSA 4096 package signing key is the natural fit.** It is already an
  OpenPGP key.

<!--docz:findings:end-->

<!--docz:conclusion:start-->
## Conclusion

The hypothesis was wrong about key exchange and right about the keys. The
laptop has been negotiating classical P-256 key exchange because of a macOS
default, and that is the most urgent thing to fix. The keys are nearly all
Ed25519, and their final fix waits on 1Password, GitHub and the homelab
servers.

**Answer:** Yes. The key exchange fix and the OpenSSH upgrade are made on this
branch. The keys can move to an interim type now. The move to ML-DSA keys has
to wait.

### Exposure level

Overall: **moderate until the key exchange fix is applied, low to moderate
after it.**
No attack has been published. The analysis reads the official statements as
describing something barely practical at present.

| Area | Level | Why |
| --- | --- | --- |
| Recorded SSH sessions being read later | Moderate until the fix is applied, then low | Sessions so far used P-256 key exchange. Git traffic to GitHub crosses the internet, where it can be recorded; homelab sessions stay on the home network. Past sessions cannot be fixed. After the fix, both halves of the hybrid would have to break. |
| Someone forging the GitHub login key | Moderate | The key is Ed25519 and GitHub publishes its public half for anyone to fetch. A forged key could push to every repo the account can write to. |
| Someone forging the commit signing key | Low to moderate | The public half is in this public repo. A forged key could produce commits that show as verified. No access comes with it. |
| Someone forging the homelab login key | Low to moderate | The consequence is the largest, root on the homelab hosts. The public half is not published, and the hosts are on the home network. |
| Password login on the workstation | Moderate | Not a post-quantum issue. The password hash is public, and a guessed password is enough to log in. |
| Old private key files on disk | Low | Local only, but they are copies outside 1Password with no approval prompt. |

What would raise these levels: a published attack on 256-bit curves, or
evidence that one is in use.

What keeps them down: the attacker needs a public key first, and the attack
is believed to be expensive.

<!--docz:conclusion:end-->

<!--docz:recommendation:start-->
## Recommendation

### Now, with little or no interruption

These are config changes in this repo. Each can be reverted with one commit.

- [x] **Allow only post-quantum key exchange from the client.**
      `KexAlgorithms` in the `"*"` block of `home/common/ssh.nix`, set to
      `mlkem768x25519-sha256` and `sntrup761x25519-sha512`. The user config is
      read before the system one, so it overrides Apple's default. Tested with
      the built config against github.com and eight homelab hosts: all
      negotiated `mlkem768x25519-sha256`. A server without a hybrid would
      refuse to connect; give it its own block.
- [x] **Install OpenSSH 10.6 from nixpkgs for the laptop.**
      `programs.ssh.package` in `home/common/ssh.nix`. The build gives
      10.6p1 with the final `ssh-mldsa44-ed25519` key type.
- [x] **After the switch, confirm both took effect.** Confirmed on
      2026-12-05. A new shell resolves `ssh` to 10.6p1. With the real config,
      system files included, both the new client and Apple's negotiate
      `mlkem768x25519-sha256` with github.com and four homelab hosts, so the
      user config does override Apple's file. Logins to GitHub and one
      homelab host through the 1Password agent work on the new client.
- [ ] **Turn off password login on the workstation.**
      `hosts/workstation/configuration.nix`. Test key login first.
- [ ] **Remove the old private key files from `~/.ssh`.** Four of eleven
      deleted on 2026-12-05, each the same key as a 1Password item. Left:
  - [ ] `root_home`: point the config that reads it at the agent, then
        delete.
  - [ ] The six with no 1Password item: for each, save it to 1Password or
        confirm it is retired, then delete.

The workstation's client config is a separate fork (`home/linux/ssh.nix`) and
does not get the key exchange setting. It does not have Apple's default
either, so it should already negotiate the hybrid; that was not checked.

### Now, with a short planned change

Move the keys to RSA 4096 as the interim type. Each one is a new 1Password
item, a registration, and a config edit.

| Key | Steps | Interruption |
| --- | --- | --- |
| GitHub login (`Github`) | Create the RSA key in 1Password, add it on GitHub, update the `.pub` file the config points at, then remove the old key from GitHub | Seconds. Do the two phone and remote keys the same way. |
| Commit signing (`donald`) | Create the RSA key, add it on GitHub as a signing key, change `signingkey` in `home/common/git.nix` and `home/linux/git.nix`, and the workstation's authorized key | None. **Keep the old signing key registered on GitHub**, or old commits stop showing as verified. |
| CGForge signing (`cgforge-donald`) | Not in use on the laptop. If CGForge work resumes, add the override to `home/common/git.nix` with an RSA key. | None |
| Homelab login (`root_home`) | Replaced by `Home-RSA`, rolled out to every reachable host on 2026-12-09. The old key stays alongside it for now. | Coordinate with the homelab work |

This is worth doing for the GitHub login key first, because its public half
is published.

Progress:

- [x] **GitHub login key.** New 1Password item `Github-RSA` (RSA 4096),
      registered on GitHub. The `github.com` block in `home/common/ssh.nix`
      points at it, and its public file is now managed by Home Manager.
      A login using only this key succeeds.
- [x] **Commit signing key.** New 1Password item `Github-Signing-RSA`
      (RSA 4096), registered on GitHub as a signing key. `signingkey` in
      `home/common/git.nix` points at it. A test signature made through
      `op-ssh-sign` verifies. The old Ed25519 signing key stays registered.
- [ ] Remove the old Ed25519 login key (`Github`) from GitHub, once the new
      one has been in use for a while.
- [ ] Replace the two other Ed25519 login keys on the account (phone and
      remote host) and identify the two keys nobody has the private half of.
- [ ] Workstation: `home/linux/git.nix` still signs with the old key, and
      the workstation still authorizes the old key for login.
- [ ] **Homelab login key.** New 1Password item `Home-RSA` (RSA 4096).
      Every homelab block in `home/common/ssh.nix` offers it first and
      `root_home` second, so logins keep working while hosts are updated.
  - [x] Config offers both keys. Tested against one host: the new key is
        refused, the old one logs in.
  - [x] Add the new public key to `authorized_keys` on every host. Done
        on all eight reachable hosts by 2026-12-09. The NUC, the gateway and
        one DNS host were done by hand.
  - [x] Log in to each host with only the new key. On 2026-12-09 all
        eight reachable hosts accepted it: both nameservers, the NUC, the
        three Proxmox nodes, the gateway and one DNS host.
  - [ ] The second DNS host has not answered since 2026-12-03 and is
        untested with either key.
  - [ ] Check the gateway again after a firmware update, which can rewrite
        its `authorized_keys`.
  - [ ] Add the new key to the Proxmox install answer files in the
        homelab repo, so a reinstall does not bring back only the old key.
  - [ ] Remove `root_home` from the hosts and from the config. Kept on
        purpose for now; both keys work.
- [ ] CGForge signing key. Deferred; not in use on the laptop.
- [x] Register the RSA 4096 package signing key (`2E2CEA0BC2BD8D59`) on the
      GitHub account, so tags or commits signed with it show as verified.
      Done on 2026-12-05; its email address shows as verified.

### Needs an app or another change first

| Goal | Waiting on | What to watch |
| --- | --- | --- |
| ML-DSA keys in the agent | 1Password supporting `ssh-mldsa44-ed25519` | 1Password release notes and the community feature request |
| ML-DSA signing of commits | 1Password's `op-ssh-sign`, and GitHub verifying that key type | Same, plus the GitHub changelog |
| ML-DSA login to GitHub | GitHub accepting the key type | GitHub changelog and community discussion 214640 |
| ML-DSA login to homelab hosts | The servers moving to OpenSSH 10.6 or newer, now possible from `trixie-backports` | The homelab investigation |
| A hardware-held key on the YubiKey | A decision on which key goes on it. RSA 4096 works only as an OpenPGP key on this firmware, and the slots hold old keys. | See the YubiKey finding |
| Post-quantum PGP signatures for release signing | GnuPG adding a post-quantum signature algorithm, and GitHub verifying it | GnuPG release notes |
| OpenSSH 10.6 on the workstation | Its nixpkgs input moving to a release with 10.6 | The workstation's stable input |
| The same client settings on the workstation | `home/linux/ssh.nix` is a separate fork on an older Home Manager | Port the changes when that fork is updated |

If 1Password takes a long time, the alternative is to hold ML-DSA keys as
files and stop using the agent for them. That gives up the approval prompt
and is not recommended yet.

### Not looked at

- Tailscale, which the laptop installs as a Homebrew cask. Its tunnels use
  X25519.
- TLS used by Nix, Homebrew and mise downloads.
- The two hosts in the SSH config that did not answer.

<!--docz:recommendation:end-->

<!--docz:references:start-->
## References

- [What to Make of the NSA Advisory](https://words.filippo.io/nsa-advisory/)
- [(Post-Quantum) Cryptographic Right Answers](https://words.filippo.io/right-answers/)
- [OpenSSH release notes](https://www.openssh.org/releasenotes.html)
- [RFC 10024](https://www.rfc-editor.org/rfc/rfc10024.html)
- [1Password SSH agent docs](https://www.1password.dev/ssh/agent/)
- [GitHub: generating a new SSH key](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/generating-a-new-ssh-key-and-adding-it-to-the-ssh-agent)
- [1Password community: ML-DSA SSH key feature request](https://www.1password.community/developers-69/feature-request-post-quantum-ssh-key-support-ml-dsa-26388)
- [GitHub community discussion 214640](https://github.com/orgs/community/discussions/214640)
- [Debian package tracker: openssh](https://tracker.debian.org/pkg/openssh)
- [Proxmox forum: transition to post-quantum cryptography](https://forum.proxmox.com/threads/joint-statement-on-transition-to-post-quantum-cryptography.187933/)
- [YubiKey technical manual: OpenPGP](https://docs.yubico.com/hardware/yubikey/yk-tech-manual/yk5-apps-openpgp.html)
- [YubiKey technical manual: PIV](https://docs.yubico.com/hardware/yubikey/yk-tech-manual/yk5-apps-piv.html)
- [home/common/ssh.nix](../../home/common/ssh.nix)
- [home/common/git.nix](../../home/common/git.nix)
- [hosts/workstation/configuration.nix](../../hosts/workstation/configuration.nix)

<!--docz:references:end-->
