{pkgs, ...}: {
  environment.systemPackages = with pkgs; [
    slack
    bitwarden-desktop
    ghostty-bin
    alt-tab-macos
    pinentry_mac
    nerd-fonts.jetbrains-mono
  ];

  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
  ];

  # Apps nixpkgs can't (or shouldn't) ship on darwin. Homebrew itself stays a
  # manual install and off PATH; this only declares what it holds. cleanup
  # uninstalls anything not listed here on each switch ("zap" would also wipe
  # app data — not worth it). Casks that self-update are left to do so.
  homebrew = {
    enable = true;
    onActivation = {
      cleanup = "uninstall";
      autoUpdate = false;
      upgrade = false;
    };
    taps = ["anthropics/tap"];
    casks = [
      "anthropics/tap/ant"
      "claude"
      "docker-desktop"
      "google-chrome"
      "teleport-connect"
      "zen"
    ];
  };

  # Nix is installed and managed by Determinate Nix, which owns
  # /etc/nix/nix.conf and the daemon. nix-darwin must not manage them;
  # nix.conf tweaks go in /etc/nix/nix.custom.conf, which it includes.
  nix.enable = false;

  environment.etc."nix/nix.custom.conf" = {
    text = ''
      extra-substituters = https://cache.manic.systems
      extra-trusted-public-keys = cache.manic.systems-1:s6OZanN8Us8vRi0jVivP3qlMn0cYHBjBALKrNe5nH8s=
    '';
    # Installer defaults (DetSys v0.33.0, v0.34.0). Any other existing
    # content aborts activation rather than being overwritten.
    knownSha256Hashes = [
      "6787fade1cf934f82db554e78e1fc788705c2c5257fddf9b59bdd963ca6fec63"
      "3bd68ef979a42070a44f8d82c205cfd8e8cca425d91253ec2c10a88179bb34aa"
    ];
  };

  nixpkgs = {
    hostPlatform = "aarch64-darwin";
    config.allowUnfree = true;
  };

  programs.zsh.enable = true;
  # nix-darwin needs this for any user-scoped option (launchd user agents etc).
  system.primaryUser = "alexp";
  system.stateVersion = 4;
}
