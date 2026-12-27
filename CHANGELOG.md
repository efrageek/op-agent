# Changelog

## 0.3.0 - 2026-12-27

- Add `--profile <name>` to `run`, `ssh` and `ssh-window`: an extra vault, `claude-<name>`, with its own Service Account token in `<name>.token`. There is nothing else to configure. Only `prod` asks; an extra vault runs freely, like dev.
- `ls` lists every vault that has a token file, each with the command that reads it, and says which token files it skips.
- An empty token file is an error (exit 2) for `run`, `ssh` and `ssh-window`. Before, `op` ran with an empty token.

## 0.2.2 - 2026-12-09

- For `ssh` and `ssh-window`, try reading keys in OpenSSH format first; if that read fails, read as stored. SSH Key item fields (including keys generated in 1Password) use OpenSSH format; other fields (for example a custom `private key` field) use the stored format.

## 0.2.1 - 2026-11-29

- The token guard no longer scans message-only tools (subagent briefs and hand-backs, new sessions). Their text reaches a model, not a shell or the disk, and the reader's own calls are still checked.

## 0.2.0 - 2026-11-10

First public release.

- English UI and docs, plus a Spanish README.
- Removed the two environment overrides for the home and token folder: the token, ticket and cache locations no longer come from the environment.
- Linux-only check.
- `ssh` rejects options before the host and passes `--`.
- ssh key lifetimes: `ssh-add -t 3600` for `ssh`; windows use `ssh-add -t <minutes>`; the window agent gets a `-t 7200` default for any key added without one.
- All inherited `OP_*` variables are cleared.
- `--prod ssh-window --close` works.
- `ls` without token files exits 2.
- `ls` runs `jq` with `HOME=/nonexistent`, so a caller's `~/.jq` cannot redefine the filter and print values.
- The approval prompt warns when the command uses `$(`, backticks, `<(`, `eval`, `cd`, `pushd` or `source`.
- CI: `bash -n`, shellcheck and wrapper tests with an `op` stub.
- `scripts/op-host`.
