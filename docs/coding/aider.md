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

The service sets these values (`bin/ai-session`):

| Setting | Value | Why |
|---|---|---|
| `OPENAI_API_BASE` | `http://localhost:<GW_PORT>/v1` | The address of your session's gateway. |
| `OPENAI_API_KEY` | the session access key | The gateway refuses a request without it, with status 401. |
| `AIDER_MODEL` | `openai/<model>` | The model your session serves. The `openai/` prefix means a server that accepts requests in OpenAI's format, not OpenAI's own servers. |
| `AIDER_WEAK_MODEL` | `openai/<model>` | aider writes commit messages and chat-history summaries with this model. Its default is a commercial cloud model, so this keeps that text on the cluster. |
| `AIDER_MODEL_METADATA_FILE` | `ai-session/aider_model_metadata.json` | The context window: 32768 tokens, with up to 28000 of input and 4096 of output (`MAX_MODEL_LEN` in `ai-session/run_coding_agent.sh`). |
| `AIDER_EDIT_FORMAT` | `diff` | Edits sent as diffs use fewer tokens than whole-file rewrites. |
| `AIDER_ANALYTICS_DISABLE` | `true` | aider does not send usage statistics to its developers. See [Data location](../index.md#data-location). |

To use a different model, stop the session and start a new one with
`ai-session code --model <name>`. Do not change `AIDER_MODEL`.

To run aider on your laptop, open the `ssh` tunnel printed in the READY box (see
[Coding Sessions](overview.md#remote-access-from-your-laptop)) and give your own
aider installation the values `ai-session connect` prints.

A processor-only (CPU) session (`ai-session code --cpu`) serves the 0.5B model
`qwen2.5_0.5B`. It is enough to check your setup, but it produces poor edits.

## Changing a setting

aider ranks a command-line option above an environment variable, and a variable
above `.aider.conf.yml`. It reads `.env` files after the service has set its
values, and a value in a `.env` file replaces the service's.

| To change it for | Put it in | Example |
|---|---|---|
| One run | an option on the command line | `aider --edit-format whole` |
| One project | `.env` in the repository root | `AIDER_EDIT_FORMAT=whole` |
| Every project | `~/.env`, or an alias in `~/.bashrc` | `alias aider='aider --edit-format whole'` |

```bash
# .env in the repository root
AIDER_EDIT_FORMAT=whole
```

aider reads `.env` from your home folder, the git root, and the current folder,
in that order. A later file wins. It offers to add `.env` to `.gitignore`.

Three things have no effect on the seven settings above. The first is
`export AIDER_EDIT_FORMAT=...` (or another of the seven) before you run `aider`,
because `bin/aider` sets the variable again. The second is editing
`~/.ai-session/env`, which is rewritten on every run. The third is setting any of
them in `.aider.conf.yml`, which ranks below the variables.

### Other options and project instructions

For every other aider option, use `.aider.conf.yml`. aider looks for it in the
current folder, the git root, and your home folder. To give the model standing
instructions for a project, put them in a file such as `CONVENTIONS.md`. aider does
not load such a file on its own, so name it with `read:` or run
`aider --read CONVENTIONS.md`.

```yaml
# .aider.conf.yml in the repository root
auto-commits: false
read: CONVENTIONS.md
```

!!! warning "Keep `OPENAI_API_KEY`, `OPENAI_API_BASE` and `AIDER_MODEL` out of `.env` files"
    Many projects already keep an `OPENAI_API_KEY` in `.env`, sometimes with an
    `OPENAI_API_BASE`. aider loads them over the session's values. A different key
    makes the gateway refuse every request with status 401. A different address
    sends your code and prompts off the cluster, to whatever service it names. While
    you use ai-session, remove these three from `.env` in your home folder, the
    git root, and the folder you run `aider` from.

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
