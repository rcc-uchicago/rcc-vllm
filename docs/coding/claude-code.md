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

## What `ai-session claude` sets, and why your normal `claude` is unaffected

The settings apply only to the one process that `ai-session claude` starts
(`bin/ai-session`). Nothing is written to your shell, `~/.claude`, or your Claude
Code settings files, so a later plain `claude` uses Anthropic with your own login.

| Setting | Value | Purpose |
|---|---|---|
| `ANTHROPIC_BASE_URL` | `http://localhost:<GW_PORT>` | Sends requests to the session's gateway, not to Anthropic. |
| `ANTHROPIC_AUTH_TOKEN` | the session access key | A request without it is refused. |
| `ANTHROPIC_MODEL` | the session's model, e.g. `qwen3.8_27B` | Selects the served model. |
| `CLAUDE_CODE_MAX_OUTPUT_TOKENS` | `4096` | Caps each reply, keeping prompt plus reply inside the 32768-token limit (`MAX_MODEL_LEN` in `ai-session/run_coding_agent.sh`). |
| `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` | `1` | Turns off Claude Code's non-essential network traffic. |
| `--settings` | one model-picker entry, `<model> (ai-session)` | Shows the session model under its own name. |
| `CLAUDE_CONFIG_DIR` | `~/.ai-session/claude` | Keeps your normal login, history, plugins, and hooks unused and unchanged. |

Any `ANTHROPIC_API_KEY` in your environment is removed for that run.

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
