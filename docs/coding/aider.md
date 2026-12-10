# aider

aider is the default coding client for AI sessions. It asks the model for edits as
plain text and applies them itself, so it does not depend on the model calling
tools. Clients that do are on [opencode and Cline](opencode.md). Starting,
checking, and stopping a session is on [Coding Sessions](overview.md).

`module load ai-session` puts aider on your `PATH`. The working directory must be
inside a git repository; run `git init` first if necessary.

## Quick start

Run every step **on the login node**.

| Step | Description | Command |
|---|---|---|
| 1 | Start a coding session and wait for the READY box | `ai-session code` (or `ai-session code --cpu` to try it without a graphics processor (GPU)) |
| 2 | In a second terminal, change into your git repository | `cd /path/to/your/repo` |
| 3 | Run aider | `aider` |
| 4 | Stop the session when finished | `ai-session stop` |

!!! warning "A running session holds its node whether or not you send requests"
    Run `ai-session stop` as soon as you stop working.

## What the service sets

Leave the start terminal running and run `aider` in a second terminal once
`ai-session status` reports `session: READY`. No other configuration is needed: the service's `aider` command
(`bin/aider`) reads the running session's settings each time it starts. You do not
need `eval "$(ai-session env)"`, `--model`, `--model-metadata-file`, or
`--edit-format`. If no session is running, aider does not start and tells you to
run `ai-session code` first.

The settings (in `bin/ai-session`):

| Setting | Value | Purpose |
|---|---|---|
| `OPENAI_API_BASE`, `OPENAI_API_KEY` | `http://localhost:<GW_PORT>/v1` and the session access key | A request without the key is refused with status 401. |
| `AIDER_MODEL` | `openai/<model>` | Selects the served model. |
| `AIDER_WEAK_MODEL` | `openai/<model>` | Keeps commit messages and history summaries on the local model. |
| `AIDER_MODEL_METADATA_FILE` | `ai-session/aider_model_metadata.json` | Gives the context window: 32768 tokens, divided into 28000 of input and 4096 of output (`MAX_MODEL_LEN` in `ai-session/run_coding_agent.sh`). |
| `AIDER_EDIT_FORMAT` | `diff` | Asks for edits as diffs, not whole-file rewrites. |
| `AIDER_ANALYTICS_DISABLE` | `true` | Turns off aider's own usage reporting. See [Data location](../index.md#data-location). |

Options on the command line take precedence. For example, if diffs are rejected
for a file, run `aider --edit-format whole`.

To run aider on your laptop, open the `ssh` tunnel printed in the READY box (see
[Coding Sessions](overview.md#remote-access-from-your-laptop)) and give your own
aider installation the values `ai-session connect` prints.

A processor-only (CPU) session (`ai-session code --cpu`) serves the 0.5B model
`qwen2.5_0.5B`. It is enough to check your setup, but it produces poor edits.

## In-session commands

| Command | Effect |
|---|---|
| `/add <path>` | Add a file to the set aider may edit. |
| `/drop <path>` | Remove a file from that set. |
| `/ask <question>` | Ask a question without editing files. |
| `/tokens` | Report how much of the context window is in use. |
| `/clear` | Clear conversation history; added files remain. |
| `/run <cmd>` | Run a shell command; optionally add its output to the conversation. |

aider keeps a map of the repository, so add a file only when you intend to edit it.

## Non-interactive use

To make one edit and exit, for example from a batch script, add `--yes-always`
(answers aider's confirmation prompts), `--no-auto-commit` (leaves the change
uncommitted; review it with `git diff`), and `--message`:

```bash
aider --yes-always --no-auto-commit \
  --message "add type hints to the public functions in utils.py"
```

Standard input can be piped in:

```bash
cat build.log | aider --message "explain the traceback in this log and propose a fix"
```

## Errors

aider's error messages (`Unknown context window size`, a prompt reported as too
long, rejected diff edits, no model specified) are listed with fixes on
[Troubleshooting](../troubleshooting.md).
