{
  config,
  pkgs,
  lib,
  ...
}: {
  imports = [
    ../../modules/homemanager/core.nix
    ../../modules/homemanager/vscode.nix
  ];

  # Keeps aikido and vercel, which the personal hosts drop. Claude rewrites
  # the file, so the two stay plain JSON copies rather than being generated
  # from a shared base.
  claude.settingsFile = "settings.work.json";

  home.packages = with pkgs; [
    google-cloud-sdk
  ];

  services.ollama = {
    enable = true;
    # Coding agents (pi) send system prompt + tool schemas + file reads; the
    # default window silently truncates them.
    environmentVariables.OLLAMA_CONTEXT_LENGTH = "32768";
  };

  # Out of store so new models can be added without a rebuild; pi rereads the
  # file whenever /model opens.
  home.file.".pi/agent/models.json".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Repos/home-setup/dotfiles/pi/models.json";

  home = {
    username = "alexp";
    homeDirectory = lib.mkForce "/Users/alexp";
    stateVersion = "24.05";
  };
}
