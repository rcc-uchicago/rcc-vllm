# Claude Code

`ai-session claude` runs Claude Code, Anthropic's terminal coding agent, against the
model your session is serving, not against Anthropic's servers. The gateway
(see [How it works](../index.md#how-it-works)) accepts Anthropic's request format
at `/v1/messages`. No prompt, file content, or reply leaves the cluster.

Like [opencode](opencode.md), Claude Code reads files, edits them, and runs
commands on your behalf. Read [Agent responsibilities and risks](agents.md) before
using it on real work.

## Requirements

- Claude Code installed, with `claude` on your `PATH` on the login node. It is not
  part of the service and needs no Anthropic account here. Install it with:

    ```bash
    curl -fsSL https://claude.ai/install.sh | bash
    ```

- A running coding session started with `--agent`, which turns on tool calling.

## Steps

1. Start a session **on the login node**, inside `tmux` or `screen`. The default
   model is Qwen3.8-27B.

    ```bash
    ai-session code --agent
    ```

    To try the setup without a graphics processor (GPU), start a processor-only
    (CPU) session (see [Running on a CPU session](#running-on-a-cpu-session)):

    ```bash
    ai-session code --cpu --agent
    ```

    Add `--account <acct> --partition <part>` the first time. For `--cpu`, use a
    CPU partition such as `amd` or `caslake`.

2. Once `ai-session status` reports `session: READY`, change into your git
   repository in a second terminal and run:

    ```bash
    cd /path/to/your/repo
    ai-session claude
    ```

    No `eval "$(ai-session env)"` is needed. The first run shows Claude Code's
    one-time setup screens. Extra arguments are passed to `claude`:

    ```bash
    ai-session claude -p "summarize what utils.py does"
    ```

3. Check the model by typing `/model`. The only entry is `<model> (ai-session)`,
   for example `qwen3.8_27B (ai-session)`. If you see an Anthropic model name, you
   started plain `claude`, not `ai-session claude`.

4. When finished, leave Claude Code and stop the session **on the login node**:

    ```bash
    ai-session stop
    ```

    The TOKEN USAGE box it prints includes Claude Code's requests.

## Settings

### What the service sets

`ai-session claude` starts Claude Code with these values for that one run
(bin/ai-session). It writes nothing to your shell or to `~/.claude`.

| Setting | Value | Why |
|---|---|---|
| `ANTHROPIC_BASE_URL` | `http://localhost:<GW_PORT>` | Sends every request to your session, not to Anthropic. |
| `ANTHROPIC_AUTH_TOKEN` | the session access key | The session refuses requests without it. |
| `ANTHROPIC_MODEL`, `ANTHROPIC_DEFAULT_HAIKU_MODEL` | the session model, e.g. `qwen3.8_27B` | Replies and Claude Code's small background tasks both go to the session model. |
| `CLAUDE_CODE_MAX_OUTPUT_TOKENS` | `4096` | Keeps prompt plus reply inside the 32,768-token limit (`MAX_MODEL_LEN` in `ai-session/run_coding_agent.sh`). |
| `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` | `1` | Turns off Claude Code's background calls to Anthropic. |
| `CLAUDE_CONFIG_DIR` | `~/.ai-session/claude` | A separate folder for settings and history, so your own login, plugins, and hooks stay untouched. |
| model picker, via `--settings` | one entry, `<model> (ai-session)` | Shows the session model by name in `/model`. |
| `--tools ""` | CPU sessions only | See [Running on a CPU session](#running-on-a-cpu-session). |

Any `ANTHROPIC_API_KEY` in your environment is removed for the run. A plain
`claude` afterwards uses Anthropic with your own login.

### Changing a setting

- **One run.** Add Claude Code flags after `ai-session claude`. They are passed
  through:

    ```bash
    ai-session claude --permission-mode plan
    ```

- **One project.** Put settings such as `permissions` in the repository's
  `.claude/settings.json` (shared with the repository) or
  `.claude/settings.local.json` (yours only).
- **Every project.** Put them in `~/.ai-session/claude/settings.json`, the user
  settings file for `ai-session claude` runs.

Three things have no effect. Exporting a variable from the table before you run
`ai-session claude` does nothing, because the command sets its own value. Editing
`~/.claude/settings.json` changes only plain `claude`. Running `/login` does not
replace the session key.

!!! warning "Keep `ANTHROPIC_` variables out of settings files"
    An `env` block in any settings file overrides the values in the table. This
    applies to a repository's `.claude/settings.json`,
    `.claude/settings.local.json`, and `~/.ai-session/claude/settings.json`.

    - `ANTHROPIC_BASE_URL` sends your prompts and file contents to that address,
      which can be off the cluster.
    - `ANTHROPIC_AUTH_TOKEN` replaces the session key, and the session refuses
      every request (see
      [Claude Code says `Not logged in`](../troubleshooting.md#claude-code-says-not-logged-in)).

    Before running `ai-session claude` in a repository you did not write, check it:

    ```bash
    grep -n ANTHROPIC_ .claude/settings*.json
    ```

### Project instructions

Claude Code reads `CLAUDE.md` in the folder you start it from, as it does
normally. Instructions meant for every project go in
`~/.ai-session/claude/CLAUDE.md`. Your `~/.claude/CLAUDE.md` is not read. Each
`CLAUDE.md` is sent with every request, so keep it short: prompt and reply share
32,768 tokens.

## Running on a CPU session

On a `--cpu` session the model is the 0.5B `qwen2.5_0.5B`, and `ai-session claude`
starts Claude Code with its tools turned off (`--tools ""` in `bin/ai-session`), so
it can answer questions but cannot read or edit files or run commands. Use it only
to confirm that Claude Code connects. Measured on the `amd` partition with 16
cores:

| | With tools | Without tools |
|---|---:|---:|
| Prompt size | 15,000–24,000 tokens | 5,859 tokens |
| Reply time | 229 s | 32 s |

## Limits

- A small model (`qwen2.5_0.5B`, and to a lesser degree `qwen3_4b`) cannot drive
  Claude Code's tools. Use `ai-session code --agent` with the default Qwen3.8-27B.
- Notices that assume an Anthropic model or account do not affect the session.

## Troubleshooting

`Not logged in` and slow replies on a `--cpu` session are covered on
[Troubleshooting](../troubleshooting.md). If `ai-session claude` prints
`Claude Code is not installed (no 'claude' on PATH)`, run the install command
under [Requirements](#requirements) and open a new shell. If it prints
`No ai-session is running`, start one and wait for `READY`.
