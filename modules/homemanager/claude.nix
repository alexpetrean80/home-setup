{
  config,
  lib,
  ...
}: let
  cfg = config.claude;
  target = "${config.home.homeDirectory}/Repos/home-setup/dotfiles/claude/${cfg.settingsFile}";
in {
  options.claude.settingsFile = lib.mkOption {
    type = lib.types.str;
    default = "settings.json";
    description = "File under dotfiles/claude/ that ~/.claude/settings.json links to.";
  };

  # Not home.file: that chains ~/.claude/settings.json -> home-manager-files
  # in the store -> the repo. Claude Code writes settings atomically via a
  # temp file next to the first link's target, which lands in the read-only
  # store (EROFS), so /config, /model and plugin installs never save. A
  # direct link puts the temp file in the repo.
  config.home.activation.claudeSettings = lib.hm.dag.entryAfter ["linkGeneration"] ''
    run mkdir -p "$HOME/.claude"
    run ln -sfn ${lib.escapeShellArg target} "$HOME/.claude/settings.json"
  '';
}
