#!/bin/bash
# Gives the agents machine read-only Doppler tokens for development configs.
# Tokens last 4 hours. launchd runs this every 10 minutes and right after the
# Mac wakes up, and it replaces a token once less than 2 hours are left.
#
# Tokens only stay in memory: in this script, and on the machine in /run/user.
# Pipes matter here, because bash may write <<< to a temporary file. Doppler
# deletes the tokens when they expire.
set -uo pipefail

# One config per project. Never add staging or production here.
configs=(kombo-engine/dev kombo-frontends/dev kombo-dev-auth-options/default)
lifetime=4h
renew_below=$((2 * 60 * 60))

name=agents
orb=/Applications/OrbStack.app/Contents/MacOS/bin/orb
doppler=/etc/profiles/per-user/$USER/bin/doppler

# Any other `orb` command would start OrbStack or the machine.
"$orb" status >/dev/null 2>&1 || exit 0
grep -qx "$name" < <("$orb" list --running --quiet) || exit 0

# Runs a script on the machine, in the folder that holds the tokens.
agent() {
  local script=$1
  shift
  "$orb" -m "$name" -u agent -w / sh -c "
    set -e
    umask 077
    mkdir -p /run/user/\$(id -u)/doppler
    cd /run/user/\$(id -u)/doppler
    $script" sh "$@"
}

# Logs a problem and leaves it on the machine, so agents can say what's wrong.
fail() {
  local message
  message="$(date '+%F %T') $1: $2"
  echo "$message" >&2
  # shellcheck disable=SC2016 # expands on the machine
  echo "$message" | agent 'cat >"$1.error"' "$1"
  failed=1
}

renew() {
  local project=${1%/*} config=${1#*/} expires created slug token

  # shellcheck disable=SC2016 # expands on the machine
  if ! expires=$(agent 'if [ -e "$1" ]; then head -n 1 "$1"; else echo 0; fi' "$project" </dev/null); then
    fail "$project" "couldn't read the current token's expiry on the machine"
    return
  fi
  ((expires - $(date +%s) < renew_below)) || return 0

  if ! created=$("$doppler" configs tokens create "$name" --project "$project" --config "$config" \
    --access read --max-age "$lifetime" --json --no-check-version 2>&1); then
    fail "$project" "Doppler didn't create a token: $created"
    return
  fi
  # The output holds the token from here on, so it must never be logged.
  if ! read -r slug expires token < <(printf '%s' "$created" |
    jq -r '[.slug, (.expires_at | sub("\\.[0-9]+Z$"; "Z") | fromdate), .token] | @tsv' 2>/dev/null); then
    fail "$project" "couldn't read Doppler's answer"
    return
  fi

  # shellcheck disable=SC2016 # expands on the machine
  if ! printf '%s\n' "$expires" "$token" |
    agent 'cat >"$1.new"; mv "$1.new" "$1"; rm -f "$1.error"' "$project"; then
    # Otherwise every failed run would leave a token behind until it expires.
    "$doppler" configs tokens revoke --slug "$slug" --project "$project" --config "$config" >/dev/null 2>&1
    fail "$project" "couldn't copy the token to the machine"
    return
  fi
  echo "$(date '+%F %T') $project: new token until $(date -r "$expires" '+%F %T')" >&2
}

failed=0
for config in "${configs[@]}"; do
  renew "$config"
done
exit "$failed"
