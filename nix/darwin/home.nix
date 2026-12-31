# Dotfiles and background jobs. Files live in ../../home.
{
  config,
  lib,
  pkgs,
  self,
  ...
}:
let
  user = config.system.primaryUser;
  home = config.users.users.${user}.home;
  src = ../../home;

  link = path: { source = src + "/${path}"; };
  copy = path: {
    source = src + "/${path}";
    mode = "copy";
  };

  oomGuard = pkgs.writeShellScriptBin "oom-guard" (builtins.readFile ./oom-guard.sh);

  agentMachine = pkgs.writeShellScriptBin "agent-machine" (builtins.readFile ./agent-machine.sh);

  # The agent starts through this fixed path instead of a /nix/store path, so
  # macOS shows a readable name under Login Items and doesn't register a new
  # background item (and notify) every time a script changes.
  bin = name: "/run/current-system/sw/bin/${name}";
in
{
  # `darwin-version --configuration-revision` shows which commit is applied.
  system.configurationRevision = self.rev or self.dirtyRev or null;

  home-files.files = {
    ".codex/skills/chrome-extension/SKILL.md" = copy ".codex/skills/chrome-extension/SKILL.md";
    ".config/fish/config.fish" = link ".config/fish/config.fish";
    ".config/git/ignore" = link ".config/git/ignore";
    ".config/mise/config.toml" = link ".config/mise/config.toml";
    # Minimum release age for packages (supply-chain hardening)
    ".config/uv/uv.toml" = link ".config/uv/uv.toml";
    ".gitconfig" = link ".gitconfig";
    ".hushlogin" = link ".hushlogin";
    ".ssh/config" = link ".ssh/config";
    ".ssh/github.pub" = link ".ssh/github.pub";
    ".vimrc" = link ".vimrc";
    ".zprofile" = link ".zprofile";
    "Library/Application Support/com.mitchellh.ghostty/config" =
      link "Library/Application Support/com.mitchellh.ghostty/config";

    # Apps rewrite these, so they get writable copies.
    ".claude/settings.json" = copy ".claude/settings.json";
    ".config/1Password/ssh/agent.toml" = copy ".config/1Password/ssh/agent.toml";
    # OrbStack, locked down: no admin helper, no direct network route to
    # container IPs, ports on localhost only, and at most 20 GB of memory.
    ".orbstack/vmconfig.json" = copy ".orbstack/vmconfig.json";
    # Containers can't gain extra privileges through setuid programs.
    ".orbstack/config/docker.json" = copy ".orbstack/config/docker.json";

    # npm writes auth tokens here; only make sure it exists.
    ".config/npm/.npmrc" = {
      source = pkgs.writeText "npmrc" "";
      mode = "create";
    };
  };

  home-files.enforce = {
    writing-style = ''
      skill="$HOME/dev/writing-style/xxczaki-writing-style"
      [ -f "$skill/SKILL.md" ] || exit 0
      rule='When drafting or editing English text for me to send or publish under my name, use the xxczaki-writing-style skill. If it is not listed, read ~/dev/writing-style/xxczaki-writing-style/SKILL.md. Skip it for ordinary replies to me.'
      for file in "$HOME/.claude/CLAUDE.md" "$HOME/.codex/AGENTS.md"; do
        skills="$(dirname "$file")/skills"
        mkdir -p "$skills" || exit 1
        target="$skills/xxczaki-writing-style"
        if [ ! -e "$target" ] && [ ! -L "$target" ]; then
          ln -s "$skill" "$target" || exit 1
        fi
        if [ ! "$target" -ef "$skill" ]; then
          echo "Another skill already exists at $target" >&2
          exit 1
        fi
        if [ ! -f "$file" ] || ! grep -Fxq "$rule" "$file"; then
          if [ -s "$file" ]; then printf '\n' >> "$file" || exit 1; fi
          printf '%s\n' "$rule" >> "$file" || exit 1
        fi
      done
    '';

    # Keep agents from filling up npx caches and installing global packages.
    # Claude's settings also block the common global install commands.
    npm-packages = ''
      rule='For npm packages, use `pnpm exec` for tools the project already has and `pnpm dlx` for one-off tools, not `npx`. If a project uses another package manager, use that one. Never install packages globally or run `corepack enable`: global tools are declared in ~/dev/dotfiles (nixpkgs first, then mise), and mise provides Node and pnpm.'
      for file in "$HOME/.claude/CLAUDE.md" "$HOME/.codex/AGENTS.md"; do
        mkdir -p "$(dirname "$file")" || exit 1
        if [ ! -f "$file" ] || ! grep -Fxq "$rule" "$file"; then
          if [ -s "$file" ]; then printf '\n' >> "$file" || exit 1; fi
          printf '%s\n' "$rule" >> "$file" || exit 1
        fi
      done
    '';

    # Keep T3's preview tools out of agent sessions. Claude opts into Chrome
    # explicitly because T3 stops enabling it when browser access is off.
    # Agents can drive simulators; the Device panel also needs its setup done.
    # Also stop T3 from asking to compact idle threads.
    # The model picker lists only get a starting value, so new models can be
    # hidden in the app without a rebuild bringing them back.
    t3-settings = ''
      f="$HOME/.t3/userdata/settings.json"
      mkdir -p "$(dirname "$f")" || exit 1
      [ -e "$f" ] || printf '{}\n' > "$f"
      tmp=$(mktemp "$f.XXXXXX") || exit 1
      jq -e '
        .enableAgentBrowserAccess = false
        | .enableDeviceSupport = true
        | .enableAgentDeviceAccess = true
        | .deviceOnboardingCompleted = true
        | .idleCompaction = "off"
        | .defaultRuntimeMode = "auto"
        | .defaultThreadEnvMode = "worktree"
        | .defaultAutoPull = true
        | .storageCleanup.worktreeAfterDays = 7
        | .providerInstances.claudeAgent.driver //= "claudeAgent"
        | .providerInstances.claudeAgent.usageAccess = "allowed"
        | .providerInstances.claudeAgent.config.launchArgs |= (
            (. // "")
            | if test("(^|\\s)--chrome(\\s|$)") then .
              elif . == "" then "--chrome"
              else . + " --chrome" end
          )
        | .providerInstances.codex.driver //= "codex"
        | .providerInstances.codex.enabled = true
        | .providerInstances.codex.usageAccess = "allowed"
        # Grok Build
        | .providerInstances.cursor.driver //= "cursor"
        | .providerInstances.cursor.enabled = true
        | .providerInstances.cursor.usageAccess = "allowed"
        | .favorites //= [{ provider: "claudeAgent", model: "claude-opus-5-6" }]
        | .providerModelPreferences.claudeAgent //= {
            hiddenModels: [
              "claude-fable-5-1",
              "claude-fable-5",
              "claude-opus-5",
              "claude-opus-4-8",
              "claude-opus-4-7",
              "claude-opus-4-6",
              "claude-opus-4-5",
              "claude-sonnet-5",
              "claude-sonnet-4-6",
              "claude-haiku-5-5",
              "claude-haiku-4-5",
              "claude-sonnet-5-5"
            ],
            modelOrder: []
          }
      ' "$f" > "$tmp" || { rm -f "$tmp"; exit 1; }
      if cmp -s "$tmp" "$f"; then rm -f "$tmp"; else mv "$tmp" "$f"; fi
    '';

    # The desktop app's own settings. It writes every option to this file, so
    # only list the ones that differ from T3's defaults.
    t3-client-settings = ''
      f="$HOME/.t3/userdata/client-settings.json"
      mkdir -p "$(dirname "$f")" || exit 1
      [ -e "$f" ] || printf '{}\n' > "$f"
      tmp=$(mktemp "$f.XXXXXX") || exit 1
      jq -e '
        .pullRequestLinksOpenInApp = false
        | .mathRenderingEnabled = true
      ' "$f" > "$tmp" || { rm -f "$tmp"; exit 1; }
      if cmp -s "$tmp" "$f"; then rm -f "$tmp"; else mv "$tmp" "$f"; fi
    '';

    codex-ui = ''
      f="$HOME/.codex/AGENTS.md"
      mkdir -p "$HOME/.codex" || exit 1
      touch "$f" || exit 1
      rule="For browser automation use Google Chrome through the extension. Read ~/.codex/skills/chrome-extension/SKILL.md first, even if no Chrome tool is listed. Never use AppleScript, osascript, or Apple Events for browser automation. Avoid T3 Code’s built-in browser and preview_* tools. If the Chrome extension is unavailable, report the blocker before trying any other browser automation method."
      tmp=$(mktemp "$f.XXXXXX") || exit 1
      desktop="For macOS desktop apps, read /Applications/ChatGPT.app/Contents/Resources/plugins/openai-bundled/plugins/computer-use/skills/computer-use/SKILL.md and use @oai/sky through mcp__node_repl__js, even if no dedicated Computer Use tool is listed. Keep using the Chrome extension for browser automation."
      legacy="Use Google Chrome for browser automation. Avoid T3 Code's built-in browser and preview_* tools."
      previous="Use Google Chrome through the Chrome extension for browser automation. Never use AppleScript, osascript, or Apple Events for browser automation. Avoid T3 Code’s built-in browser and preview_* tools. If the Chrome extension is unavailable, report the blocker before trying any other browser automation method."
      awk -v rule="$rule" -v desktop="$desktop" -v legacy="$legacy" -v previous="$previous" '
        $0 == desktop { next }
        $0 == rule || $0 == legacy || $0 == previous {
          if (!seen++) print rule
          next
        }
        { print }
        END { if (!seen) print rule; print desktop }
      ' "$f" > "$tmp" || exit 1
      cmp -s "$tmp" "$f" || cat "$tmp" > "$f"
      rm -f "$tmp"
    '';

    # Keep Codex login and MCP OAuth tokens in Keychain. Codex owns the
    # rest of config.toml, so only replace these two top-level settings.
    codex-keyring = ''
      f="$HOME/.codex/config.toml"
      mkdir -p "$HOME/.codex"
      [ -e "$f" ] || install -m 600 /dev/null "$f"
      tmp=$(mktemp) || exit 1
      awk '
        BEGIN {
          print "cli_auth_credentials_store = \"keyring\""
          print "mcp_oauth_credentials_store = \"keyring\""
        }
        /^[[:space:]]*\[/ { intable = 1 }
        !intable && /^[[:space:]]*(cli_auth|mcp_oauth)_credentials_store[[:space:]]*=/ { next }
        { print }
      ' "$f" > "$tmp" || exit 1
      cmp -s "$tmp" "$f" || cat "$tmp" > "$f"
      rm -f "$tmp"
    '';
  };

  environment.systemPackages = [
    agentMachine
    oomGuard
  ];

  launchd.user.agents = {
    oom-guard.serviceConfig = {
      ProgramArguments = [ (bin "oom-guard") ];
      RunAtLoad = true;
      KeepAlive = true;
      ProcessType = "Interactive";
      StandardErrorPath = "${home}/Library/Logs/oom-guard.log";
    };
  };
}
