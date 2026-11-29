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

  home.file.".claude/settings.json".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Repos/home-setup/dotfiles/claude/settings.work.json";

  home.packages = with pkgs; [
    google-cloud-sdk
  ];

  home = {
    username = "alexp";
    homeDirectory = lib.mkForce "/Users/alexp";
    stateVersion = "24.05";
  };
}
