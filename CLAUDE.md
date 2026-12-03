# agent-isolation

Claude Code marketplace with two plugins: `agent-isolation` (the isolation warning, the main one) and `retro` (session retrospective, a skill only). User docs are in README.md.

## Structure

- `.claude-plugin/marketplace.json`: the marketplace, pointing at `plugins/agent-isolation` and `plugins/retro`.
- `plugins/agent-isolation/.claude-plugin/plugin.json`: plugin manifest (name, version).
- `plugins/agent-isolation/hooks/hooks.json`: registers the SessionStart hook three times. For
  `startup` and `resume`: the main run, which shows the warning at once, and an `analyse` run
  (`asyncRewake`) that regenerates the analysis in the background and wakes Claude to show it.
  For `clear` and `compact`: a `reminder` run, one line for the developer and the host rules
  again for Claude, with no side effects.
- `plugins/agent-isolation/hooks/isolation-check.sh`: the hook. On the host (`SANDBOX_NAME`
  unset, not in a container) it prints the warning; inside sbx it installs DDEV when `.ddev/`
  exists. On the host it also shows sbx install steps when `sbx` is missing and KVM fixes on Linux
  (`AGENT_ISOLATION_SYSROOT` relocates `/dev/kvm`, `/etc/os-release` and `/var/run/docker.sock`
  for the tests), and, while no analysis can be shown, the facts it checks itself (`host_facts`:
  existence of keys, logins, a Docker socket, never their content). The same facts go as one line of text
  (`host_situation`) into the analysis prompt, which names no isolation option: the model picks
  one from the project risks and that line. On the host only, the
  `analyse` run regenerates `.claude/agent-isolation.local.txt` with a headless read only
  `claude -p` (`--restricted` when the installed version has it, retried once without it, deny
  list in `analysis_deny`), falling back to asking Claude in the session if that fails. The file
  is regenerated when it is missing, when it is older than a day and the files in `risk_paths`
  changed (fingerprint in `~/.claude/agent-isolation/fingerprints/<cksum of project dir>`), or
  when it is older than `AGENT_ISOLATION_KEEP_DAYS`. The `analyse` run also fetches the
  marketplace clone once a day and caches a newer plugin `version` in
  `~/.claude/agent-isolation/latest-version`; the main run shows the update commands from that
  cache. In a Dev Container or other container it exits silently.
- `plugins/agent-isolation/launcher.sh`: optional shell functions, copied by the hook to
  `~/.claude/agent-isolation/launcher.sh`. `sbx run claude` starts the sandbox detached,
  installs the plugin there with `sbx exec` (once per sandbox id, marker in
  `~/.claude/agent-isolation/sandboxes/`), installs DDEV when `.ddev/` exists and the sandbox
  lacks it (`install-ddev.sh` sent through `sbx exec -i … bash -s`, progress on the terminal),
  then attaches; `claude` offers to use sbx. When sbx is
  installed, the host run adds a guarded `.` of that copy to `~/.bashrc`/`~/.zshrc` whenever it
  is missing (opt out with `AGENT_ISOLATION_LAUNCHER=off`). `sbx` and `claude` reload that copy when
  its checksum changed, so terminals opened before an update run the new launcher.
- `plugins/agent-isolation/install-ddev.sh`: installs the latest DDEV release from GitHub
  (checked against the sha256 list of the same release, so it catches a corrupted download, not
  a compromised release), one line per step. Copied by the hook next to the launcher; the hook runs it
  itself inside sbx as a fallback when the session starts without DDEV.
- `plugins/agent-isolation/statusline.sh`: opt-in status line segment, copied by the hook to
  `~/.claude/agent-isolation/statusline.sh`. It prints a spinner while the `analyse` run holds
  its lock (`~/.claude/agent-isolation/locks/<cksum of project dir>.lock`), so keep both paths in sync.
- `plugins/retro/`: the `retro` plugin, with its own manifest and version and no hook. It holds
  the `/retro:retro` skill in `skills/retro/`. `digest.sh` (bash and jq) turns this project's
  transcripts (`~/.claude/projects/<path with non alphanumerics as ->`, worktree dirs and
  subagents) into a capped, redacted digest, and adds `retro.local.md` to `.git/info/exclude`;
  `SKILL.md` has Claude rank the findings, write `.claude/retro.local.md` and apply only the
  fixes the developer picks. It was part of `agent-isolation` until 0.9.0: keep it out of the
  hook, which only deals with isolation. The launcher and the kit do not install it in sandboxes.
- `kit/spec.yaml`: sbx mixin kit for users without the launcher, installing the plugin in a
  sandbox (`sbx run claude --kit` on creation, `sbx kit add` on an existing one), since
  sandboxes do not share the host's `~/.claude`. It uses `setup.install`, because `kit add` rejects `setup.startup`.

The main and `reminder` runs must always exit 0 and print either nothing or one valid JSON
object. The text given to `emit` is already JSON-escaped (it holds `\n` sequences), so every
value that does not come from the script itself (paths, tool output) goes through `json_escape`
first. The `analyse` run prints nothing on stdout and exits 2 with a message for Claude on
stderr, or 0 to stay quiet.

## Testing the hook

```bash
claude plugin validate . && claude plugin validate plugins/agent-isolation && claude plugin validate plugins/retro
bash -n plugins/agent-isolation/hooks/isolation-check.sh plugins/agent-isolation/launcher.sh plugins/agent-isolation/statusline.sh plugins/retro/skills/retro/digest.sh
bash tests/run.sh
```

`tests/run.sh` covers the hook (main, `analyse` and `reminder` runs), the retro digest and the launcher with fake `claude`
and `sbx` binaries, so it needs no login or network. Add a case there for every behaviour
change. CI (`.github/workflows/test.yml`) runs the same three steps on every push, then
`tests/check-version.sh` (fails when a directory of `plugins/` changed since `origin/main`
without a higher `version` in its manifest). ShellCheck and the macOS job are informative for now
(`continue-on-error`): neither has run green yet.
Not covered: the real DDEV download (the fake `sbx exec -i` only captures the script), the interactive launcher prompt and the kit
(check it with `sbx kit validate kit`).

For a manual run against the real `claude`:

```bash
t=$(mktemp -d); git init -q "$t/proj"
CLAUDE_PROJECT_DIR="$t/proj" CLAUDE_PLUGIN_ROOT="$PWD/plugins/agent-isolation" \
CLAUDE_CONFIG_DIR="$t/cfg" bash plugins/agent-isolation/hooks/isolation-check.sh | jq .
```

Pass `analyse` as first argument to test the background run. It needs a logged in `claude`, so
drop `CLAUDE_CONFIG_DIR` to exercise it. Pass `reminder` for the run after `/clear` or a compaction.
Vary the case with `AGENT_ISOLATION_ANALYSIS_TIMEOUT=1` (fallback), `SANDBOX_NAME=test` (sbx), `AGENT_ISOLATION_DISABLE=1`, or by writing
`$t/proj/.claude/agent-isolation.local.txt` and aging it with `touch -d '2 days ago'`.
The host branch stays silent when run inside a container (`/.dockerenv`).

## Publishing

1. Bump `version` in the `.claude-plugin/plugin.json` of the plugin that changed (users only get
   updates, and for `agent-isolation` the hook's update notice, when it changes) and add the
   version to `CHANGELOG.md`, which follows the versions of `agent-isolation`.
   `bash tests/check-version.sh` tells whether a bump is missing.
2. Validate, commit, push.
3. Users run `claude plugin marketplace update agent-isolation` and
   `claude plugin update agent-isolation@agent-isolation` (`retro@agent-isolation` for the other).
