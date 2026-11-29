{
  inputs,
  config,
  pkgs,
  lib,
  ...
}: {
  # nvim's config is edited far too often to go through a rebuild each time,
  # and vim.pack writes nvim-pack-lock.json back into the config directory —
  # a store copy would be read-only and the lockfile would drift. Link the
  # whole directory out of the store instead: edits are live, and the lockfile
  # lands straight in the repo ready to commit. Path is the same $HOME/Repos
  # checkout scripts/rebuild.sh already assumes.
  xdg.configFile."nvim".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Repos/home-setup/dotfiles/nvim";

  # Same idea for Claude Code: /config, /model and plugin installs rewrite
  # settings.json, so those edits land in the repo. Only the two hand-owned
  # files — the rest of ~/.claude is sessions, history, caches and plugin
  # state.
  # dasworkmac overrides settings.json with settings.work.json (aikido,
  # vercel). Claude rewrites the file, so the two stay plain JSON copies
  # rather than being generated from a shared base.
  home.file = {
    ".claude/settings.json".source = lib.mkDefault (
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Repos/home-setup/dotfiles/claude/settings.json"
    );
    ".claude/CLAUDE.md".source =
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Repos/home-setup/dotfiles/claude/CLAUDE.md";
    ".claude/statusline.sh".source =
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Repos/home-setup/dotfiles/claude/statusline.sh";
    # pi has no built-in vim mode. pi-vim is plain TypeScript with no
    # dependencies of its own (pi aliases its @earendil-works imports), so the
    # npm tarball works as-is from the store — no `pi install`, which would
    # rewrite ~/.pi/agent/settings.json.
    ".pi/agent/extensions/pi-vim".source = pkgs.fetchzip {
      url = "https://registry.npmjs.org/pi-vim/-/pi-vim-0.16.0.tgz";
      hash = "sha256-Ef7KOS40+cYRyEEqUvAYrAGmQE40Hr+7HeddUlXRpnc=";
    };
    # Out of store so new models can be added without a rebuild; pi rereads
    # the file whenever /model opens.
    ".pi/agent/models.json".source =
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Repos/home-setup/dotfiles/pi/models.json";
  };

  programs = {
    starship = {
      enable = true;
      enableZshIntegration = true;
      settings = lib.importTOML ../../dotfiles/starship.toml;
    };

    ssh = {
      enable = true;
      enableDefaultConfig = false;
      # Separate alias so plain `ssh homelab` sessions don't fight over the
      # port. Ollama on the homelab binds loopback only and its Caddy vhost
      # sits behind Authelia, so a tunnel is how pi (models.json) reaches it.
      # Run `ssh ollama-tunnel` and leave it open.
      matchBlocks."ollama-tunnel" = {
        hostname = "homelab";
        localForwards = [
          {
            bind.port = 11434;
            host.address = "127.0.0.1";
            host.port = 11434;
          }
        ];
        extraOptions = {
          SessionType = "none";
          ExitOnForwardFailure = "yes";
        };
      };
    };

    tmux = {
      enable = true;
      mouse = true;
      keyMode = "vi";
      plugins = with pkgs.tmuxPlugins; [
        sensible
        yank
        {
          plugin = resurrect;
          extraConfig = ''
            set -g @resurrect-strategy-nvim 'session'
            # save/restore the visible scrollback of every pane, not just layout
            set -g @resurrect-capture-pane-contents 'on'
          '';
        }
        {
          plugin = inputs.minimal-tmux.packages.${pkgs.stdenv.hostPlatform.system}.default;
        }
        # continuum has to load *after* minimal-tmux-status: it appends its
        # periodic-save hook to status-right, and minimal-tmux-status
        # overwrites status-right wholesale when it loads. Reverse the order
        # and auto-save silently stops happening.
        {
          plugin = continuum;
          extraConfig = ''
            set -g @continuum-restore 'on'
            set -g @continuum-save-interval '5'
          '';
        }
      ];
      extraConfig = lib.readFile ../../dotfiles/dot_tmux.conf;
    };

    git = {
      enable = true;
      signing.format = "openpgp";
      settings = {
        alias = {
          up = "pull --rebase";
          pfl = "push --force-with-lease";
          ana = "commit --amend --no-edit --allow-empty";
          cb = "checkout -b";
        };
        user = {
          name = "Alex Petrean";
          email = "git@alexptr.addy.io";
          useConfigOnly = true;
        };
        pull.rebase = true;
        init.defaultBranch = "main";
        "url \"ssh://git@github.com/\"" = {
          insteadOf = "https://github.com/";
        };
        # per-directory work identity: commits under ~/Repos/optura/
        # use alex.petrean@optura.ai from ~/.gitconfig.optura
        "includeIf \"gitdir:~/Repos/optura/\"" = {
          path = "~/.gitconfig.optura";
        };
      };
      ignores = [
        "node_modules"
        ".DS_Store"
        ".AppleDouble"
        ".LSOverride"
        "._*" # thumbnails
        # vim related
        "[._]*.s[a-v][a-z]"
        "!*.svg"
        "[._]*.sw[a-p]"
        "[._]s[a-rt-v][a-z]"
        "[._]ss[a-gi-z]"
        "[._]sw[a-p]"
        "[._]*.un~" # persistent undo
      ];
    };

    lazygit = {
      enable = true;
    };

    gh = {
      enable = true;
      extensions = with pkgs; [
        gh-dash
      ];
    };

    zsh = {
      enable = true;
      autosuggestion.enable = true;
      enableCompletion = true;
      enableVteIntegration = true;
      defaultKeymap = "viins";
      initContent = ''
        # Machine-local env (tokens, brew paths) stays out of the store, in a
        # file home-manager does not own (it writes .zprofile itself). Absent
        # on fresh hosts, hence the guard.
        [ -f "$HOME/.zprofile.local" ] && source "$HOME/.zprofile.local"
        export GOPATH="$HOME/go/"
        export PATH="$GOPATH:$HOME/.local/share/npm/bin:$HOME/.local/share/fnm:$HOME/.cargo/bin:$GOPATH/bin:$HOME/.local/bin:$PATH"
        export EDITOR="nvim"
        export VISUAL="nvim"

        # auto-switch node version on cd
        eval "$(fnm env --use-on-cd)"
      '';
      shellAliases = {
        lzg = "lazygit";
        ad = "agent-deck";
        ls = "eza -lgh --icons";
        lt = "eza --tree --level=2 --long --icons --git";
        dc = "docker compose";
        dcu = "docker compose up";
        dce = "docker compose exec";
        dcb = "docker compose build";
        dcd = "docker compose down";
        dcr = "docker compose run";
      };
      antidote = {
        enable = true;
        plugins = [
          "ohmyzsh/ohmyzsh path:plugins/fzf"
          "ohmyzsh/ohmyzsh path:plugins/zsh-interactive-cd"
          "ohmyzsh/ohmyzsh path:plugins/command-not-found"
          "zsh-users/zsh-autosuggestions"
          "zsh-users/zsh-syntax-highlighting"
          "zsh-users/zsh-completions"
        ];
      };
    };

    diff-so-fancy.enable = true;
  };

  # Bring the tmux server up at login so sessions survive a reboot: starting
  # the server sources tmux.conf, continuum sees a fresh server and replays the
  # newest resurrect save. The throwaway session "0" created here is killed by
  # resurrect once it has restored the real ones (handle_session_0).
  launchd.agents = lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
    tmux = {
      enable = true;
      config = {
        ProgramArguments = ["${pkgs.tmux}/bin/tmux" "new-session" "-d"];
        RunAtLoad = true;
        # tmux daemonises, so the job's main process exits immediately; without
        # this launchd reaps the server along with it.
        AbandonProcessGroup = true;
        EnvironmentVariables = {
          # launchd hands out a bare PATH. Restored panes re-exec their program
          # (nvim, ...) with the server's environment, so it needs the profiles.
          PATH = "/etc/profiles/per-user/${config.home.username}/bin:/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin";
        };
      };
    };
  };

  systemd.user.services = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
    tmux = {
      Unit.Description = "tmux server, restored from the last continuum save";
      Service = {
        Type = "forking";
        ExecStart = "${pkgs.tmux}/bin/tmux new-session -d";
        # take a final save on logout/shutdown instead of losing up to
        # @continuum-save-interval minutes of layout changes.
        ExecStop = [
          "-${pkgs.tmuxPlugins.resurrect}/share/tmux-plugins/resurrect/scripts/save.sh"
          "${pkgs.tmux}/bin/tmux kill-server"
        ];
        Environment = ["PATH=/etc/profiles/per-user/${config.home.username}/bin:/run/current-system/sw/bin"];
      };
      Install.WantedBy = ["default.target"];
    };
  };

  home.packages = with pkgs;
    [
      tmux-sessionizer
      alejandra
      fzf
      direnv
      gnupg
      ripgrep
      fd
      eza
      glow
      bat
      delve
      httpie
      cmake
      gnumake
      rustup
      nodejs_24
      (python3.withPackages (ps: with ps; [pip debugpy]))
      go
      fnm
      postgresql
      beamPackages.elixir
      htop
      fastfetch
      charm-freeze
      gum
      # Google's terminal agent (`agy`), replaces gemini-cli.
      antigravity-cli
      # not in nixpkgs
      (callPackage ../../pkgs/agent-deck.nix {})
      # optura repo tooling
      kubectl
      trivy
      uv
      argocd
      kubeseal
      yq-go
      k3d
      kind
      kustomize
      awscli2
      (azure-cli.withExtensions [azure-cli-extensions.resource-graph])
      # regctl, regsync, regbot. Upstream postInstall unsets $outputBin, which
      # leaves an empty entry in the multiple-outputs fixup hook's propagation
      # list and aborts the build ("invalid variable name"). Nothing to
      # propagate anyway, so say so explicitly.
      (regclient.overrideAttrs (_: {propagatedBuildOutputs = [];}))
      # migrated off homebrew
      just
      k9s
      lazydocker
      cloc
      pgcli
      chezmoi
      stylua
      terraform
      kubernetes-helm
      tilt
      teleport
      stow
      # nvim binary; config lives in dotfiles/nvim
      neovim
      # codecompanion.nvim's claude_code ACP adapter spawns `claude-agent-acp`
      # off PATH; zed.nix pins the same package by store path.
      claude-agent-acp
      claude-code
      jq # dotfiles/claude/statusline.sh
      pi-coding-agent
      # nvim LSP servers (replaces mason)
      clang-tools # clangd
      gopls
      helm-ls
      lua-language-server
      marksman
      pyright
      ruby-lsp
      ruff
      sqls
      terraform-ls
      tflint
      typescript-language-server
      vscode-langservers-extracted # jsonls, eslint
      vtsls
      yaml-language-server
      # nvim formatters/linters (replaces mason-tool-installer)
      black
      eslint_d
      golangci-lint
      golines
      gotools # goimports
      isort
      prettier
      prettierd
      rubocop
    ]
    ++ [
      (pkgs.writeShellScriptBin "fzb" (lib.readFile ../../scripts/fzb.sh))
      (pkgs.writeShellScriptBin "rebnix" (lib.readFile ../../scripts/rebuild.sh))
      (pkgs.writeShellScriptBin "is_vim" (lib.readFile ../../scripts/is_vim.sh))
    ];

  programs = {
    home-manager.enable = true;
  };

  home = {
    username = "alexp";
    homeDirectory = "/home/alexp";
    stateVersion = "24.05";
    # Exported from .zshenv via hm-session-vars so every shell (and anything
    # it spawns, notably the tmux server) runs UTF-8. Without it the tmux
    # server starts with LC_CTYPE=C and mangles non-ASCII in copy-mode.
    language.base = "en_US.UTF-8";
  };
}
