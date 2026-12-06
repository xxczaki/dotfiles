#!/bin/bash
# Run by the com.chezmoi.re-add LaunchAgent.
# Saves edits made on this Mac back into the chezmoi repo (autoCommit/autoPush push them).
#
# Plain `chezmoi re-add` has two problems this works around:
# - It copies every differing file back, so repo changes that were never applied
#   get overwritten with the old file from disk. Here those files get applied instead.
# - It silently skips templates. Here a template edited locally triggers a notification.
set -uo pipefail

CHEZMOI=/opt/homebrew/bin/chezmoi
# launchd gives a bare PATH; templates use lookPath, so match an interactive shell.
export PATH="$HOME/.local/share/mise/shims:/opt/homebrew/bin:/usr/local/bin:$PATH"
log() { echo "$(date '+%F %T') $*"; }
notify() { osascript -e "display notification \"$1\" with title \"chezmoi sync\"" >/dev/null 2>&1 || true; }

readd=() apply=() templates=()

# `chezmoi status`: column 1 = file changed on disk since chezmoi last wrote it,
# column 2 = `chezmoi apply` would change it.
while IFS= read -r line; do
  [ -z "$line" ] && continue
  x=${line:0:1} y=${line:1:1} target="$HOME/${line:3}"
  if [ "$x" = "M" ]; then
    case "$("$CHEZMOI" source-path "$target" 2>/dev/null)" in
      *.tmpl) templates+=("${line:3}") ;;
      *) readd+=("$target") ;;
    esac
  elif [ "$x" = " " ] && [ "$y" != " " ]; then
    apply+=("$target")
  fi
done < <("$CHEZMOI" status 2>/dev/null | grep -v '^.R')  # skip run_ scripts

if [ ${#apply[@]} -gt 0 ]; then
  log "applying unapplied repo changes: ${apply[*]}"
  "$CHEZMOI" apply --force "${apply[@]}"
fi

if [ ${#readd[@]} -gt 0 ]; then
  log "re-adding local edits: ${readd[*]}"
  "$CHEZMOI" re-add "${readd[@]}"
fi

if [ ${#templates[@]} -gt 0 ]; then
  log "WARNING: templates edited locally, not saved: ${templates[*]}"
  notify "Edited templates not saved to repo: ${templates[*]}. Use chezmoi edit."
fi

log "done"
