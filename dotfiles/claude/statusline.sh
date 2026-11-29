#!/usr/bin/env bash
# Claude Code pipes session JSON on stdin; prints one line:
# model (effort) · dir · branch · ctx N%

# \x1f, not tab: read collapses runs of whitespace delimiters, which would
# shift fields whenever one is empty.
IFS=$'\x1f' read -r model effort dir ctx < <(
  jq -r '[
    .model.display_name,
    (.effort.level // ""),
    .workspace.current_dir,
    (.context_window.used_percentage | if . == null then "" else floor | tostring end)
  ] | join("\u001f")'
)

branch=$(git -C "$dir" branch --show-current 2>/dev/null)

out=$model
[[ -n $effort ]] && out+=" ($effort)"
out+=" · ${dir/#$HOME/\~}"
[[ -n $branch ]] && out+=" · $branch"
[[ -n $ctx ]] && out+=" · ctx $ctx%"
printf '%s' "$out"
