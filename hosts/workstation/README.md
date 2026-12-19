# Workstation

NixOS desktop: Nvidia (open kernel module), Sway on Wayland, greetd. Same
nixpkgs and Home Manager as the Mac and the Beelink, and the same shared
Linux home (`home/nixos.nix`) plus the Sway desktop (`home/hosts/workstation.nix`).

## First switch to the shared home

The first `nrs` after the move from the old forked home (`home/linux.nix`)
changes a lot at once, so do it at the keyboard:

- **SSH**: key only, no root login. From the Mac, Home-RSA or the existing
  ed25519 key; passwords stop working.
- **Password**: comes from `secrets/workstation.yaml` (sops-nix) with
  `users.mutableUsers = false`. Same password as before. Root's is locked.
- **Git and GitHub**: its own key at `~/.ssh/github`, as on the Beelink. The
  1Password SSH agent and `op-ssh-sign` are no longer used here (the
  1Password app stays installed).
- **Neovim**: the lazyvim-nix config is gone; `~/.config/nvim` becomes a link
  to `config/nvim`, as on the Mac.
- **`~/.config`**: every tool in `home/common/configs.nix` now links into the
  checkout. Existing real files or folders there are moved aside with a
  `.bak` suffix; a leftover `.bak` from an earlier run makes the switch fail,
  so delete those first.

### Host key

The workstation (10.10.10.14 on the LAN) decrypts its file with its SSH host
key, enrolled in `.sops.yaml` as `&workstation`
(`SHA256:ipsv82eiJ/RmBYW/1usOtO1naM7Z9plJnoHVleXE87k`). A reinstall makes a
new host key: enroll the new one as in `secrets/README.md` before switching.

### At the workstation

1. The checkout must be at `~/code/nix-config` (every `~/.config` link
   points into it), on the branch with these changes.

2. Make its GitHub key and add it to GitHub **twice**, both titled
   `workstation`: once as an Authentication key, once as a Signing key.

   ```bash
   ssh-keygen -t rsa -b 4096 -f ~/.ssh/github -N "" -C workstation
   cat ~/.ssh/github.pub
   ```

   Or from the Mac:

   ```bash
   ssh donald@10.10.10.14 cat .ssh/github.pub > /tmp/workstation.pub
   gh ssh-key add /tmp/workstation.pub --title workstation --type authentication
   gh ssh-key add /tmp/workstation.pub --title workstation --type signing
   ```

3. Check the host can decrypt its secret:

   ```bash
   cd ~/code/nix-config
   sudo nix shell nixpkgs#sops nixpkgs#ssh-to-age -c sh -c \
     'SOPS_AGE_KEY=$(ssh-to-age -private-key -i /etc/ssh/ssh_host_ed25519_key) sops decrypt secrets/workstation.yaml' >/dev/null && echo OK
   ```

4. Keep a root shell open (`sudo -i`) on another TTY (Ctrl+Alt+F2).

5. Activate without making it the boot default. The old home has no `nrt`
   alias, so use the full command:

   ```bash
   sudo nixos-rebuild test --flake ~/code/nix-config
   ```

   In a new terminal, check `sudo -v` takes the password and Sway still
   works. If not: `nixos-rebuild switch --rollback` from the root shell.
   Then pick the theme the repo has committed (the `current` link isn't in
   git, so several tools have no colours until it runs):

   ```bash
   theme warm-burnout-dark
   ```

6. Make it stick, then install the mise tools. mise reads the private aqua
   registry with `gh`'s login token on Linux (`home/common/mise.nix`), so log
   `gh` in first; without it every `aqua:` tool fails with a 404 for
   `donaldgifford/Aqua-Registry`.

   ```bash
   nrs
   gh auth login   # GitHub.com, SSH, skip the key upload, web browser
   mise install
   ```

See `secrets/README.md` for the secrets side.
