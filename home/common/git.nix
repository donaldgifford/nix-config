{
  config,
  pkgs,
  lib,
  ...
}:

let
  inherit (pkgs.stdenv.hostPlatform) isDarwin;

  # Linux hosts on home/common (the Beelink) have no 1Password app to sign
  # with: they sign and push with a key generated on the machine itself,
  # registered on GitHub for both authentication and signing. Same path as
  # the github.com IdentityFile in ssh.nix. Setup: hosts/beelink/README.md.
  localGithubKey = "${config.home.homeDirectory}/.ssh/github";

  signingProgram =
    if isDarwin then
      "/Applications/1Password.app/Contents/MacOS/op-ssh-sign"
    else
      "${pkgs.openssh}/bin/ssh-keygen";
in

{
  programs.git = {
    enable = true;

    settings = {
      user = {
        name = "Donald Gifford";
        email = "dgifford@pm.me";
        # 1Password item "Github-Signing-RSA" (RSA 4096), the interim type until
        # 1Password and GitHub accept ML-DSA keys (INV-0006). The previous
        # Ed25519 key ("donald") stays registered on GitHub so older commits
        # still verify.
        signingkey =
          if isDarwin then
            "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQD9C/pHzEKRQBA1FFQ43JAIC/FobjAueNDq5CxPkxFUcltnOwy20t+VNclZfFOmigLf4I9m52EMZFxhGV4pxh1zdMry67ed61leEoP5MyxDHHWmA7mQnxm9pr1XstY+Y99X4QCVbrW8tQVsrNUjazK8ae+egU9Y+E0m0uzDZmvw2OcZuuDC6BA8mL2EtUx0GhovHoSgvO0w/jneqjgdMFa3RQe/A9uVPsv+2hEIBUzAiW2wtyQFepymQ6NdYf6K/YEHB3hyE+aIGuzv61q3oAO98JdBjfFWGtLSVZH1IOEHztfGUZ1/qdJ4m96Ywzs8Ql26X7OSUVFG9P1zQEkTZdTV6I5X4mDT4dVVy7GLQehTJt65tbjfptyDIY8zqQZqJiosbTSc2BtmaVpA80zf1CBlSzOfL2X5vdGwJWvYXXwluU81rsZfRcyF+vqKNyxJgKtCnZw9l/EVzUQC3XHjz05jckJd3WqQLO0CCcnT996DEEqYbiVnf6LuPx70JJv3b+6RmKbHpiqLnPPPP098C69aC1rVOwiwXP+wkhGobim6oQ6W7agYF42yzseb3ceIdwnV0PbBI1ydBb2xOjomIW+zVnkLxo2mHJytVbkkEn1HahEjQMOXJxLo3XYTz2FmsDKqNoXItJFhNfiI/dTfSeLXzTZ8fNGK5bXvb6Uv4oiUfQ== Github-Signing-RSA"
          else
            localGithubKey;
      };

      alias = {
        s = "status -sb";
        lg = "log --oneline --graph --decorate";
        co = "checkout";
        br = "branch";
        undo = "reset HEAD~1 --mixed";
        amend = "commit --amend --no-edit";
        wip = "commit -am 'wip'";
      };

      init.defaultBranch = "main";
      pull.rebase = true;
      push.autoSetupRemote = true;
      rerere.enabled = true;
      fetch.prune = true;
      merge.conflictstyle = "diff3";
      diff.colorMoved = "default";

      core = {
        editor = "nvim";
        # hunk is installed via mise (config/mise/conf.d/global.toml), not nix —
        # so set the pager here rather than via its HM module's enableGitIntegration.
        pager = "hunk pager";
      };

      # HTTPS remotes for my repos go over SSH (1Password key), never the gh
      # OAuth token, which lacks the `workflow` scope. Must be a top-level
      # `url` key: `settings` sections map 1:1 to gitconfig sections, so the
      # old `extraConfig = { "url \"…\"" … }` became an ignored
      # [extraConfig.url …] section.
      url."ssh://git@github.com/donaldgifford".insteadOf = "https://github.com/donaldgifford";

      # interactive.diffFilter = "delta --color-only";  # disabled while testing hunk

      delta = {
        syntax-theme = "tokyonight_night";
        dark = true;
        tabs = 2;

        file-style = "omit";
        file-decoration-style = "none";

        line-numbers = true;
        line-numbers-left-format = "{nm:>4} ";
        line-numbers-right-format = "│ {np:>4} ";
        line-numbers-left-style = "white dim";
        line-numbers-right-style = "#1f2335 dim";
        line-numbers-plus-style = "white dim";
        line-numbers-minus-style = "white dim";
        line-numbers-zero-style = "white dim";

        wrap-left-symbol = " ";
        wrap-right-symbol = " ";
        wrap-right-prefix-symbol = " ";

        plus-style = "syntax \"#152339\"";
        plus-emph-style = "syntax \"#234E88\"";
        minus-style = "syntax \"#2D1F1B\"";
        minus-emph-style = "syntax \"#724022\"";

        hunk-label = "  󰡏 ";
        hunk-header-line-number-style = "#10233A";
        hunk-header-style = "#868E99";
        hunk-header-file-style = "#868E99 dim";
        hunk-header-decoration-style = "#163050 ol ul";
      };

      pager = {
        # log = "delta";     # disabled while testing hunk
        # reflog = "delta";  # disabled while testing hunk
        # show = "delta";
        show = "diffnav";
        difftool = true;
        branch = "";
        diff = "diffnav";
      };

      gpg.format = "ssh";
      "gpg \"ssh\"".program = signingProgram;
      commit.gpgsign = true;
      tag.gpgsign = true;
    };
  };

  programs.gh = {
    enable = true;
    settings = {
      git_protocol = "ssh";
      editor = "nvim";
      prompt = "enabled";
      aliases = {
        clean-branches = "poi";
        co = "pr checkout";
        vpr = "pr view --web";
        vr = "repo view --web";
      };
    };
    extensions = with pkgs; [
      gh-dash
      gh-enhance # gh-dash companion (dlvhdr/gh-enhance) — free since the insiders program ended
      gh-stack
    ];
  };
}
