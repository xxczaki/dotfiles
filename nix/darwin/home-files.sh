#!/usr/bin/env bash
# Places dotfiles from the Nix store into $HOME. Run as the user (never root)
# by the nix-darwin activation, with the manifest built by home-files.nix.
#
# Modes:
#   link    read-only symlink into the store; editing in place fails
#   copy    writable copy for files apps rewrite; not overwritten if it was
#           edited since the last rebuild (you get a warning instead)
#   create  written once if missing, never touched again
set -euo pipefail

manifest=$1
state="$HOME/.local/state/home-files"
mkdir -p "$state/deployed"

key() { printf '%s' "$1" | shasum -a 256 | cut -c1-16; }
warn() { echo "home-files: $*" >&2; }

backup() {
  mv "$1" "$1.before-nix-darwin"
  warn "moved existing $1 to $1.before-nix-darwin"
}

while IFS=$'\t' read -r target source mode; do
  dest="$HOME/$target"
  mkdir -p "$(dirname "$dest")"
  # A file that used to be a read-only link becomes a real file in the
  # other modes.
  if [ "$mode" != link ] && [ -L "$dest" ] && [[ "$(readlink "$dest")" == /nix/store/* ]]; then
    rm "$dest"
  fi
  case "$mode" in
    link)
      if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$source" ]; then continue; fi
      if [ -e "$dest" ] && [ ! -L "$dest" ] && ! cmp -s "$dest" "$source"; then backup "$dest"; fi
      rm -f "$dest"
      ln -s "$source" "$dest"
      ;;
    copy)
      last="$state/deployed/$(key "$target")"
      if [ -e "$dest" ] && ! cmp -s "$dest" "$source"; then
        if [ -f "$last" ] && ! cmp -s "$dest" "$last"; then
          warn "$dest was changed since the last rebuild, not overwriting. Move the change into the repo, or delete the file and rebuild."
          continue
        fi
        [ -f "$last" ] || backup "$dest"
      fi
      if ! cmp -s "$dest" "$source" 2>/dev/null; then
        rm -f "$dest"
        install -m 600 "$source" "$dest"
      fi
      install -m 600 "$source" "$last"
      ;;
    create)
      [ -e "$dest" ] || install -m 600 "$source" "$dest"
      ;;
  esac
done < <(jq -r '.[] | [.target, .source, .mode] | @tsv' "$manifest")

# Remove links from the previous rebuild that are no longer declared.
if [ -f "$state/manifest.json" ]; then
  while IFS= read -r target; do
    if ! jq -e --arg t "$target" 'any(.[]; .target == $t)' "$manifest" >/dev/null; then
      dest="$HOME/$target"
      if [ -L "$dest" ] && [[ "$(readlink "$dest")" == /nix/store/* ]]; then
        rm "$dest"
        warn "removed $dest (no longer declared)"
      fi
    fi
  done < <(jq -r '.[] | select(.mode == "link") | .target' "$state/manifest.json")
fi
cp "$manifest" "$state/manifest.json"
chmod 644 "$state/manifest.json"
