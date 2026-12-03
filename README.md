# agent-isolation

What your coding agent can reach on your host, and how isolating it protects you. For Claude Code.

A Claude Code plugin that reminds you, for every project you open, to run Claude Code isolated from your host.

At session start it:

- **On the host**: shows a warning listing the risks for this project and recommending the isolation that fits them, with how to start it. The model chooses it from the situation alone: the risks in the project and what the hook finds within reach on the host (SSH keys, stored logins, a writable Docker socket: only whether they exist, never their content). A project that runs containers needs its own Docker daemon, for example, whether or not it already has a `.devcontainer`. When sbx is missing, it shows how to install it for your system (sbx needs no Docker), and on Linux it checks that KVM, which sbx needs, is available to your user. After `/clear` or a compaction the warning is not repeated: you get one line, and Claude gets its rules for the host again.
- **On the host, when the project changed**: runs, in the background, a headless read only Claude that re-analyses the current project and rewrites that list. See [Risk analysis](#risk-analysis). The warning shows at once with the previous analysis, and Claude shows the new one in the session as soon as it is ready, usually within a minute. Until a first analysis exists, the warning lists what the hook finds on your host by itself (SSH keys, a writable Docker socket, stored logins, a project `.env`, MCP servers).
- **Inside sbx**: installs DDEV from GitHub releases when the project has a `.ddev/` directory and `ddev` is missing. With the [launcher](#launcher) this happens before the session starts, with the progress shown in the terminal; the hook does it at session start otherwise. The risk analysis is about the host, so it neither runs nor shows there.
- **Inside a Dev Container or other container**: stays silent.
- **Once a day** (on the host and inside sbx): checks the marketplace for a newer version of the plugin. When there is one, the next start shows the update commands and Claude offers to run them.

## Install

```bash
claude plugin marketplace add silvanoalda/agent-isolation
claude plugin install agent-isolation@agent-isolation
```

Or `/plugin marketplace add …` and `/plugin install …` from inside Claude Code.

## Quick start

1. Install the plugin on the host (above).
2. Start `claude` once on the host, in any project. The warning shows how to install sbx when it is missing, and adds the [launcher](#launcher) to your shell rc file once sbx is there.
3. Open a new terminal and, from the project directory, run `sbx run claude`. The first time, it installs the plugin in the project's sandbox (`🔌 Installing the agent-isolation plugin in sandbox …`), then starts the session. When the project has a `.ddev/` directory and the sandbox has no DDEV, it then installs DDEV there (`📦 Installing DDEV in sandbox …`, one line per step): run `ddev start` in the session.

### Inside sbx

Each sbx sandbox has its own Claude Code configuration, so the plugin installed on the host is not there. It must be installed in the sandbox for the DDEV install and the update check to work there.

The [launcher](#launcher) does it for you: `sbx run claude` installs the plugin in the project's sandbox the first time (new or existing sandbox), then starts the session. Nothing else to do.

Without the launcher, the `kit/` directory is an sbx kit that does the same. sbx only accepts kits from Docker Hub by default, so allow this repository once (keep any other entries you already have, see `sbx settings get kit.allowedSources`):

```bash
sbx settings set kit.allowedSources '["docker.io/","github.com/silvanoalda/agent-isolation"]'
```

Then, for a new sandbox, from the project directory:

```bash
sbx run claude --kit 'git+https://github.com/silvanoalda/agent-isolation.git#dir=kit'
```

`--kit` only applies when the sandbox is created. For a sandbox that already exists (its name is in `sbx ls`), add the kit once:

```bash
sbx kit add claude-<project> 'git+https://github.com/silvanoalda/agent-isolation.git#dir=kit'
```

## Risk analysis

The project-specific part of the warning is written by Claude itself: a headless `claude -p` run in the project directory, with only the Read, Glob and Grep tools. It is cached in `.claude/agent-isolation.local.txt`, kept out of git through `.git/info/exclude`. A copy committed to git is ignored, since anyone with push access could have written it.

What that run can read:

- It runs in restricted mode (`claude --restricted`, when your Claude Code version has it), which confines the file tools to the project directory and ignores your user and project settings, so allow rules, `bypassPermissions` or other plugins' hooks cannot widen it. If that run fails, for example because your login is defined in `settings.json`, it is tried once more without restricted mode.
- Secret files are denied by name wherever they are: `.env` and its per-environment variants, private keys and keystores, `.ssh`, `.aws`, `.kube/config`, `.netrc`, `.npmrc`, `auth.json`, Terraform state and variables. Templates such as `.env.example` stay readable, since the analysis infers the secrets in use from their names.
- Anything else in the project can be read and sent to the model, as in any Claude Code session.

When it runs, and what it costs:

- Each run is a model call that reads part of your project, billed like any other Claude Code usage (Sonnet by default, see `AGENT_ISOLATION_MODEL`).
- An analysis less than a day old is always kept. After that it is kept for up to 7 days as long as the files it is based on are unchanged: secret templates, Docker and Compose files, CI workflows, deploy scripts, Terraform, `.mcp.json`, DDEV and Dev Container configuration, package manifests. Git tells whether they changed, so outside a git repository the analysis is refreshed once a day.
- Set `AGENT_ISOLATION_KEEP_DAYS=0` to refresh it every day whatever changed.
- If the background run fails, Claude writes the analysis in the session after your first message instead.

## Updates

Claude Code does not update plugins from third-party marketplaces unless you turn it on. Recommended: in a session, open `/plugin`, go to **Marketplaces**, select **agent-isolation** and choose **Enable auto-update**.

Without auto-update, the hook checks the marketplace once a day in the background and, when a newer version exists, shows at the next start:

```bash
claude plugin marketplace update agent-isolation
claude plugin update agent-isolation@agent-isolation
```

Then run `/reload-plugins` (or restart Claude Code). A marketplace added from a local path is not checked: run `git pull` in that directory, then the two commands above.

## Launcher

When sbx is installed, the hook adds the launcher to `~/.bashrc` and `~/.zshrc` (those that exist, or the one of your login shell) at the first start on the host, and says so in the warning. It takes effect in new terminals. A removed line is added back at the next start. To opt out, set `AGENT_ISOLATION_LAUNCHER=off`, or comment the line out instead of deleting it: a file that still mentions `agent-isolation/launcher.sh` is left alone. If none of those files can be used, the warning shows the line to add yourself:

```bash
source ~/.claude/agent-isolation/launcher.sh
```

With the launcher:

- `sbx run claude` installs the plugin in the project's sandbox when it is not there yet (a few seconds, once per sandbox, also when a sandbox is recreated), then starts the session as usual. With other arguments, `sbx` runs unchanged.
- In a project with a `.ddev/` directory, `sbx run claude` checks at every start that DDEV is in the sandbox and installs it when missing, showing each step.
- `claude` without arguments in a git repository asks whether to start it with `sbx run claude` instead of on the host.

The hook keeps that copy up to date, and the launcher reloads it when it changes, so terminals opened before an update use the new version too. Set `AGENT_ISOLATION_LAUNCHER=off` to turn both off and keep the hook from adding the line.

## Status line (optional)

The analysis runs in the background for about a minute. To see an animated spinner in the status line meanwhile, call the segment the plugin keeps at `~/.claude/agent-isolation/statusline.sh` (under `$CLAUDE_CONFIG_DIR` instead of `~/.claude` if you set it, as for the launcher) from your status line script, passing it the JSON Claude Code gives on stdin. It prints nothing when no analysis runs:

```bash
input=$(cat)
# ... your status line ...
seg="$(printf '%s' "$input" | ~/.claude/agent-isolation/statusline.sh 2>/dev/null)"
[ -n "$seg" ] && printf ' | %s' "$seg"
```

Then add `"refreshInterval": 1` to `statusLine` in `~/.claude/settings.json`, so the status line is redrawn every second while the session is idle. Plugins cannot set the status line themselves, which is why this step is manual.

## Session retrospective (separate plugin)

The retrospective is not part of the isolation plugin. It is a second plugin of this marketplace, `retro`, to install only if you want it:

```bash
claude plugin install retro@agent-isolation
```

Until 0.9.0 it was the `/agent-isolation:retro` skill of the isolation plugin. The launcher and the kit do not install it in sbx sandboxes: run the same command there to use it inside one.

Type `/retro:retro` (optionally followed by a number of days, 30 by default) to review this project's past Claude Code sessions. A script reads the transcripts of this project in `~/.claude/projects` (including Claude Code worktrees and subagents) and builds a compact digest: real prompts, tool use, errors, skills, subagents and sensitive paths, with tokens redacted. Claude never reads the raw transcripts. From that digest Claude looks for:

- prompts you repeat across sessions, which could become a skill or command,
- skills never used, overlapping, or not firing when they should,
- CLAUDE.md rules you keep repeating, or that are out of date,
- tool, MCP and hook errors that come back, and missing tools,
- wasted work (the same command or file over and over, long sessions with compactions),
- security anomalies (`.ssh`, `.env` or keys touched, `bypassPermissions`, secrets in prompts).

Findings are ranked by frequency, impact and ease of the fix, and saved in `.claude/retro.local.md` (kept out of git). Claude then asks which fixes to apply and changes only those. Files outside the project, such as `~/.claude/CLAUDE.md`, need a separate yes. It never commits.

Only the sessions of the environment it runs in are analysed: on the host it sees host sessions, inside sbx it sees the sandbox's own sessions. Permission prompts are left to the built in `fewer-permission-prompts` skill.

It needs `jq`. Nothing reminds you to run it: no hook comes with this plugin.

## Settings (environment variables)

| Variable | Default | Effect |
|---|---|---|
| `AGENT_ISOLATION_DISABLE` | unset | `1` disables the hook |
| `AGENT_ISOLATION_MAX_AGE_MINUTES` | `1440` | Age below which the analysis is always kept |
| `AGENT_ISOLATION_KEEP_DAYS` | `7` | Days an older analysis is kept while the files it is based on are unchanged. `0` refreshes it as soon as it is older than the age above |
| `AGENT_ISOLATION_MODEL` | `sonnet` | Model used to generate the analysis |
| `AGENT_ISOLATION_ANALYSIS_TIMEOUT` | `150` | Seconds before the background analysis gives up and falls back to the session |
| `AGENT_ISOLATION_LAUNCHER` | unset | `off` disables the launcher (prompt and plugin install in sbx) |
| `AGENT_ISOLATION_UPDATE_CHECK` | unset | `off` disables the daily check for a newer plugin version |
| `DDEV_INSTALL_DIR` | `/usr/local/bin` | Where DDEV is installed inside sbx |

## Troubleshooting

- **`sbx run claude` does not print `🔌 Installing…`**: the launcher is not loaded in that shell. `type sbx` should say `sbx is a function`. Open a new terminal, or check that `~/.bashrc` (or `~/.zshrc`) has the `agent-isolation/launcher.sh` line. Terminals opened before 0.8.3 keep the launcher they loaded at startup: open a new one once. A Claude Code session still running an older plugin version could rewrite the launcher copy with its own: since 0.8.1 a newer copy is kept, so restart sessions started before an update.
- **`⚠️  Could not install it`**: the sandbox clones this repository over HTTPS without credentials, so it must be public (a fork must be public too). To see the error, run the install by hand: `sbx exec claude-<project> -- claude plugin marketplace add https://github.com/silvanoalda/agent-isolation.git`. The launcher tries again at the next `sbx run claude`.
- **`⚠️  Could not find sandbox …`**: the launcher looks the sandbox up with `sbx ls --json` and `jq`. Install `jq` on the host, or install the plugin by hand with the command above.
- **DDEV is missing in the sandbox**: check that the project has a `.ddev/` directory and run `sbx run claude` again, the launcher shows each step of the install. Without the launcher, check that the plugin is in the sandbox (`sbx exec claude-<project> -- claude plugin list`), then start a new session.

## License

MIT, see [LICENSE](LICENSE).
