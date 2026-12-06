#!/bin/bash
# Run by the com.chezmoi.sync LaunchAgent every 4h.
#
# One-way: pulls the repo and applies it to this Mac. Never writes local
# edits back to the repo and never commits or pushes.
# - If a managed file was edited locally, nothing is applied; you get a
#   notification listing the files so you can move the change into the repo
#   (chezmoi edit / chezmoi add) or drop it (chezmoi apply --force <file>).
# - run_ scripts are skipped here; they run when you `chezmoi apply` by hand.
# - Nix changes need root, so they are only reported, never applied.
set -uo pipefail

CHEZMOI=/opt/homebrew/bin/chezmoi
# launchd gives a bare PATH; match an interactive shell so templates render the same.
export PATH="$HOME/.local/share/mise/shims:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
log() { echo "$(date '+%F %T') $*"; }
notify() { osascript -e "display notification \"$1\" with title \"chezmoi sync\"" >/dev/null 2>&1 || true; }

src="$("$CHEZMOI" source-path)"
before="$(git -C "$src" rev-parse HEAD)"

if ! git -C "$src" pull --ff-only --quiet; then
  log "git pull failed"
  notify "git pull failed in $src (local commits or no network)."
  exit 1
fi
after="$(git -C "$src" rev-parse HEAD)"

if [ "$before" != "$after" ] && ! git -C "$src" diff --quiet "$before" "$after" -- flake.nix flake.lock nix; then
  log "nix config changed: $before..$after"
  notify "Nix config changed. Run: sudo darwin-rebuild switch --flake $src#mac"
fi

# `chezmoi status` column 1 = file changed on disk since chezmoi last wrote it.
# Lines with R in column 2 are run_ scripts.
drift=()
while IFS= read -r line; do
  [ -z "$line" ] && continue
  [ "${line:1:1}" = "R" ] && continue
  [ "${line:0:1}" != " " ] && drift+=("${line:3}")
done < <("$CHEZMOI" status 2>/dev/null)

if [ ${#drift[@]} -gt 0 ]; then
  log "local edits not in repo, not applying: ${drift[*]}"
  notify "Local edits not in repo: ${drift[*]}"
  exit 0
fi

"$CHEZMOI" apply --no-tty --exclude=scripts
log "applied $after"
