{
  config,
  pkgs,
  lib,
  ...
}:

{
  programs.git = {
    enable = true;

    settings = {
      user.name = "Donald Gifford";
      user.email = "dgifford@pm.me";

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

      core = {
        editor = "nvim";
        pager = "delta";
      };

      interactive.diffFilter = "delta --color-only";

      delta = {
        navigate = true;
        side-by-side = true;
        line-numbers = true;
        light = false;
      };

      gpg.format = "ssh";
      gpg.ssh.program = "${pkgs._1password-gui}/bin/op-ssh-sign";
      commit.gpgsign = true;
      user.signingkey = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQD9C/pHzEKRQBA1FFQ43JAIC/FobjAueNDq5CxPkxFUcltnOwy20t+VNclZfFOmigLf4I9m52EMZFxhGV4pxh1zdMry67ed61leEoP5MyxDHHWmA7mQnxm9pr1XstY+Y99X4QCVbrW8tQVsrNUjazK8ae+egU9Y+E0m0uzDZmvw2OcZuuDC6BA8mL2EtUx0GhovHoSgvO0w/jneqjgdMFa3RQe/A9uVPsv+2hEIBUzAiW2wtyQFepymQ6NdYf6K/YEHB3hyE+aIGuzv61q3oAO98JdBjfFWGtLSVZH1IOEHztfGUZ1/qdJ4m96Ywzs8Ql26X7OSUVFG9P1zQEkTZdTV6I5X4mDT4dVVy7GLQehTJt65tbjfptyDIY8zqQZqJiosbTSc2BtmaVpA80zf1CBlSzOfL2X5vdGwJWvYXXwluU81rsZfRcyF+vqKNyxJgKtCnZw9l/EVzUQC3XHjz05jckJd3WqQLO0CCcnT996DEEqYbiVnf6LuPx70JJv3b+6RmKbHpiqLnPPPP098C69aC1rVOwiwXP+wkhGobim6oQ6W7agYF42yzseb3ceIdwnV0PbBI1ydBb2xOjomIW+zVnkLxo2mHJytVbkkEn1HahEjQMOXJxLo3XYTz2FmsDKqNoXItJFhNfiI/dTfSeLXzTZ8fNGK5bXvb6Uv4oiUfQ== Github-Signing-RSA";
    };
  };
}
