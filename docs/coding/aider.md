# aider

aider is the default coding client for AI sessions. It asks the model for edits as
plain text, either a diff or a whole replacement file, and applies them itself. It
therefore does not depend on the model calling tools, which is the least reliable
part of serving a local model. Clients that do rely on tool calls are covered on
[opencode and Cline](opencode.md). Starting, checking, and stopping a session
(`ai-session code`, `ai-session status`, `ai-session stop`) is on
[Coding Sessions](overview.md).

aider is installed as part of the service. `module load ai-session` puts it on your
`PATH`. The working directory must be inside a git repository; run `git init` first
if necessary.

## Quick start

| Step | Description | Command | Run on |
|---|---|---|---|
| 1 | Start a coding session and wait for the READY box (procedure on [Coding Sessions](overview.md)) | `ai-session code` (or `ai-session code --cpu` to try it on a processor-only (CPU) node, with no graphics processor (GPU)) | Login node |
| 2 | Change into the git repository you want to edit | `cd /path/to/your/repo` | Login node |
| 3 | Run aider | `aider` | Login node |
| 4 | Stop the session when finished | `ai-session stop` | Login node |

!!! warning "A running session holds its node whether or not you send requests"
    A session occupies its node until you stop it, busy or idle. Run
    `ai-session stop` as soon as you stop working.

## Step 1: Run aider

Run aider **on the login node** where you started the session, in a second
terminal. Leave the start terminal running. Wait until the start terminal shows the
READY box or `ai-session status` reports `session: READY`.

```bash
cd /path/to/your/repo
aider
```

No other configuration is needed. The service's `aider` command (`bin/aider` in the
repository) reads the running session's settings each time it starts, so they
always match the current session and a key from an earlier session cannot be
reused. You do not need `eval "$(ai-session env)"`, and you do not pass `--model`,
`--model-metadata-file`, or `--edit-format`.

If no session is running, aider does not start. It prints:

```
No ai-session is running, so aider has no model to talk to. Start one first:

  ai-session code            (GPU)
  ai-session code --cpu      (CPU-only, small model; for trying things out)

then run `aider` again. `ai-session status` shows whether it is ready.
```

The service sets the following for you (in `bin/ai-session`):

| Setting | Value | Purpose |
|---|---|---|
| `OPENAI_API_BASE`, `OPENAI_API_KEY` | session address (`http://localhost:<GW_PORT>/v1`) and access key | Read by litellm, the library aider uses to send requests in the OpenAI request format. Every request must carry the key; one without it is refused with status 401. |
| `AIDER_MODEL` | `openai/<model>` | Selects the served model. The `openai/` prefix tells litellm to use the OpenAI request format. |
| `AIDER_WEAK_MODEL` | `openai/<model>` | Sends aider's side requests (commit messages, history summaries) to the same local model, not to `api.openai.com`. |
| `AIDER_MODEL_METADATA_FILE` | the service's `aider_model_metadata.json` | Tells litellm the size of the model's context window, which is the most text the model can read and write in one request (32768 tokens), and that tokens cost nothing. Without it, litellm cannot size prompts and prints `Unknown context window size`. |
| `AIDER_EDIT_FORMAT` | `diff` | Asks for edits as diffs, not whole-file rewrites. |
| `AIDER_ANALYTICS_DISABLE` | `true` | Turns off aider's own usage reporting. This is separate from the model traffic, which never leaves RCC; see the [Data location note on the home page](../index.md#data-location). |

Options on the command line take precedence over these settings. For example, if
diffs are rejected for a file, run `aider --edit-format whole`.

The metadata file (`ai-session/aider_model_metadata.json`) divides the 32768-token
window into 28000 input tokens and 4096 output tokens, so a prompt plus its reply
cannot exceed the window. The window size is `MAX_MODEL_LEN` in
`ai-session/run_coding_agent.sh`.

To run aider on your laptop, open the `ssh` tunnel printed in the READY box (see
[Coding Sessions](overview.md#remote-access-from-your-laptop)) and give your own
aider installation the values `ai-session connect` prints.

To verify, check that aider reaches its interactive prompt without printing
`Unknown context window size`. Then type `/tokens`; it reports how much of the
window is in use.

!!! note "aider on a CPU session"
    A CPU session (`ai-session code --cpu`) serves the 0.5B model `qwen2.5_0.5B`. aider connects to it the same way, which is useful
    for checking your setup, but a model of that size produces poor edits. Use a
    GPU session for real work.

## In-session commands

| Command | Effect |
|---|---|
| `/add <path>` | Add a file to the set aider may edit. |
| `/drop <path>` | Remove a file from that set. |
| `/ask <question>` | Ask a question without editing files. |
| `/tokens` | Report how much of the context window is in use. |
| `/clear` | Clear conversation history; added files remain. |
| `/run <cmd>` | Run a shell command and optionally add its output to the conversation. |

aider keeps a map of the repository, so the model knows the structure of files you
have not added. Add a file with `/add` only when you intend to edit it.

## Non-interactive use

To make one edit and exit, for example from a batch script, add `--yes-always`
(answers aider's confirmation prompts), `--no-auto-commit` (leaves the change
uncommitted for review), and `--message`:

```bash
aider --yes-always --no-auto-commit \
  --message "add type hints to the public functions in utils.py"
```

To verify, run `git diff` in the repository. It shows the edit, and nothing was
committed.

Standard input can be piped in, for example to analyze a log file:

```bash
cat build.log | aider --message "explain the traceback in this log and propose a fix"
```

## Errors

aider's own error messages (`Unknown context window size`, a prompt reported as too
long, and rejected diff edits) are listed with fixes on
[Troubleshooting](../troubleshooting.md).
