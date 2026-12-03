# Security

This plugin runs on your host with your privileges at every session start, and it edits your shell rc files, so problems in it matter.

## Reporting a vulnerability

Please do not open a public issue. Use GitHub's private reporting instead: on the repository page, open **Security**, then **Report a vulnerability**. Describe what you found, the plugin and its version (`version` in `plugins/<plugin>/.claude-plugin/plugin.json`) and how to reproduce it.

## What is in scope

- The session start hook printing or doing something an attacker controls, for example through the content of a repository you open (file names, a committed analysis file, text the headless analysis reads).
- The headless analysis reading files outside the project or files denied by name.
- The launcher or the kit installing something other than this plugin, or DDEV from somewhere other than its GitHub releases.
- The retrospective digest of the `retro` plugin letting secrets through unredacted.

## What the plugin does not protect against

It only warns and helps you start an isolated session. A session you keep running on the host is not confined by it. The DDEV download is checked against the checksum list of the same release, which catches a corrupted download, not a compromised release.
