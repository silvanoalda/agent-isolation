# Changelog

Versions are the `version` of `plugins/agent-isolation/.claude-plugin/plugin.json`. Users receive a change only when it goes up. The `retro` plugin has its own version, noted where it changes.

## 0.10.1

Changed:

- The analysis chooses the isolation to recommend from the situation alone: the risks in the project, and what an agent can reach on the host (SSH keys, stored logins, a writable Docker socket). The hook only tests whether those files exist and passes that on as text; their content is never read. The prompt no longer lists the options or ranks them, and an existing `.devcontainer` no longer counts. Analyses already written keep their recommendation until they are refreshed: delete `.claude/agent-isolation.local.txt` to get a new one at once.

## 0.10.0

Removed:

- The session retrospective moved out of this plugin, which now only deals with isolation. It is the separate `retro` plugin of the same marketplace (0.1.0): install it with `claude plugin install retro@agent-isolation` and type `/retro:retro` instead of `/agent-isolation:retro`. The `📊` reminder at session start is gone, with its settings `AGENT_ISOLATION_RETRO_DAYS` and `AGENT_ISOLATION_RETRO_REMINDER`.

Changed:

- The risk analysis is refreshed when the files it is based on change (secret templates, Docker and Compose files, CI, deploy scripts, MCP servers, package manifests), instead of every day. An unchanged project keeps its analysis for 7 days (`AGENT_ISOLATION_KEEP_DAYS`).
- The headless analysis runs in restricted mode when Claude Code has it, so it is confined to the project whatever your settings allow, and it denies many more secret files by name.
- After `/clear` or a compaction the full warning is not shown again. You get one line, and Claude gets its rules for the host again without being told to warn a second time.
- Until a first analysis exists, the warning lists what the hook finds on the host by itself: SSH keys, a writable Docker socket, stored logins, a project `.env`, MCP servers.
- The lock of a running analysis moved from the temporary directory to `~/.claude/agent-isolation/locks/`.

Fixed:

- An analysis without the `Risks by severity:` section was saved and then regenerated at every start.
- A quote or backslash in the configuration or temporary directory path made the hook print invalid JSON.
- The launcher left two variables behind in the interactive shell.
- The retrospective digest (now in the `retro` plugin) redacts passwords in URLs and in assignments such as `PASSWORD=...`.

## 0.9.0

- Session retrospective: the `/agent-isolation:retro` skill and its reminder at session start.
- The risk analysis no longer runs or shows inside sbx.

## 0.8.4

- Claude repeats the isolation warning only before risky actions.

## 0.8.3

- The launcher installs DDEV in the sandbox before the session, with visible progress.

## 0.8.2

- The launcher finds the sandbox with the current `sbx ls --json` format.
- Quick start and troubleshooting in the README. Read only shell rc files no longer print errors.

## 0.8.1

- A session still running an older plugin version no longer downgrades the launcher copy.

## 0.8.0

- Status line spinner while the analysis runs. The start command stands out in the warning.

## 0.7.0

- The launcher is added to the shell rc files automatically, and the warning guides the sbx install.

## 0.6.0

- The launcher installs the plugin in sbx sandboxes.

## 0.5.0

- Notice when a newer plugin version is available. sbx kit that installs the plugin in a sandbox.

## 0.4.0

- Risks ranked by severity, with one recommended isolation option.

## 0.3.0

- The analysis runs in the background and Claude shows the result. Test suite and CI.

## 0.2.0 to 0.2.3

- The hook generates the risk analysis itself, with a wait message while it runs.

## 0.1.0

- First version.
