{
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

  home = {
    username = "alexp";
    homeDirectory = lib.mkForce "/Users/alexp";
    stateVersion = "24.05";
  };
}
