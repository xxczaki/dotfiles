---
name: chrome-extension
description: Use Google Chrome through the ChatGPT extension for browser automation, open tabs, signed-in sites, UI checks, screenshots and local web testing. Skip for ordinary web research.
---

Use the user's standing Google Chrome preference even when the prompt just says browser. The extension is accessed through `mcp__node_repl__js`. No dedicated Chrome tool or plugin search is needed.

Read and follow `/Applications/ChatGPT.app/Contents/Resources/plugins/openai-bundled/plugins/chrome/skills/control-chrome/SKILL.md`. Use the explicit Chrome scenario. Resolve `<plugin root>` to the absolute path of `~/.codex/plugins/cache/openai-bundled/chrome/latest` (expand the home directory before importing). Capture the return value of `await setupBrowserRuntime()` as `agent` and select `await agent.browsers.get("chrome")`. For existing user tabs use `chrome.user.openTabs()`.

If setup fails, use the bundled Chrome diagnostics and report the specific blocker before switching methods.
