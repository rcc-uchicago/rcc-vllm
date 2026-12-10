# opencode and Cline (Tool-Calling Agents)

opencode and Cline are coding agents that act on their own. [aider](aider.md) asks
the model for edits as plain text. These agents use tool calling instead: the model
replies with a structured request, a function name plus JSON arguments, and the
agent carries it out. It might read a file, apply an edit, or run a command such as
`grep` or `squeue`.

opencode is a supported client. It needs no configuration file, only one `eval` line
that loads the session's settings (Step 2), and occasionally a retry. aider remains
the default and recommended client.

The session must be started with tool calling turned on (`ai-session code --agent`).
A session started for aider or [Continue](continue.md) does not accept tool calls.
[Coding Sessions](overview.md) explains sessions, the gateway (the program on the
login node that your client connects to), and SSH tunnels.

## Quick Start

| Step | Description | Command | Run on |
|---|---|---|---|
| 1 | Start a session with tool calling enabled; wait for the READY box | `ai-session code --agent` | Login node |
| 2 | Put opencode on your PATH | `module load opencode` | Login node |
| 3 | Load the session's settings into the shell | `eval "$(ai-session env)"` | Login node |
| 4 | Run opencode inside your git repository | `opencode` | Login node |
| 5 | Stop the session when finished | `ai-session stop` | Login node |

## Step 1: Start the session with tool calling enabled

Run this on the login node, inside `tmux` or `screen`, so that a dropped SSH
connection does not stop the gateway:

```bash
ai-session code --agent
```

!!! warning "A running session holds its node whether or not you send requests"
    The session occupies its graphics processors (GPUs; 2 A100 for the default
    Qwen3.8-27B) until you stop it, busy or idle. Stop with `ai-session stop` as
    soon as you finish.

`--agent` turns on tool calling and picks the settings that match the model. It
changes nothing else: the context window, which is the most text the model can hold
at once, stays at the coding default of 32768 tokens.

The command shows progress and waits until the model is loaded, typically several
minutes for the 27B model. It then prints the READY box. Do not start opencode
before the READY box appears. To check from another terminal:

```bash
ai-session status
```

It reports `session: STARTING -- <stage>` while loading and `session: READY` once
clients can connect.

## Step 2: Run opencode

`module load opencode` works from any login node, with no `module use` line and no
special group membership. Run this on the login node, in your git repository:

```bash
module load opencode
cd /path/to/your/repo
eval "$(ai-session env)"
opencode
```

`eval "$(ai-session env)"` sets the session URL, access key, and model name. It also
sets `OPENCODE_CONFIG_CONTENT`, a complete opencode configuration built from those
values. You need no `opencode.json`, and nothing in your repository or your personal
`~/.config/opencode/` is changed. The same line works for every session, port,
and key. Run the `eval` line again after you start a new
session, because the access key changes with every session. **The line also replaces
any `OPENAI_API_KEY` you had in that shell with the session key.**

The configuration is the file `ai-session/opencode.ai-session.json`. It does the
following:

| Setting | Effect |
|---|---|
| The `@ai-sdk/openai-compatible` adapter | Sends requests to the session URL with the session access key. |
| `model` and `small_model` | Both name the session's model, so no request leaves the cluster. opencode's own default `small_model`, used for session titles, is hosted elsewhere. |
| `enabled_providers` | Makes the session the only provider you can select. |
| `share` disabled, `autoupdate` off | opencode does not contact its outside services while you work. |
| `limit` | Declares the 32768-token context window and an 8192-token output cap, so opencode sizes its prompts correctly. |

opencode shows the model under the name the session uses, for example
`qwen3.8_27B`. This configuration overrides a repository's own `opencode.json`, so a
project file that names another model does not redirect your requests (noted in
`bin/ai-session`).

Check the setup before you spend tokens:

```bash
opencode models   # lists one model: rcc/<the model your session serves>
```

!!! note "A per-repository file is still possible"
    `$AISESSION_HOME/ai-session/opencode.example.json` ships with the service for
    anyone who prefers an `opencode.json` kept in a repository. It reads the URL and
    key from the same environment variables, so you still run
    `eval "$(ai-session env)"` first. Its model name is fixed to `qwen3.8_27B`;
    edit it if you run another model.

!!! note "Personal MCP servers inflate every prompt"
    Tool servers (Model Context Protocol servers) listed in your personal
    `~/.config/opencode/opencode.json` are described to the model as extra tools on
    every request. Turn them off for ai-session work by setting `"enabled": false`
    on each entry.

### opencode on your laptop

Install opencode with its official script,
`curl -fsSL https://opencode.ai/install | bash`, or with
`npm install -g opencode-ai`. Open the SSH tunnel printed in the READY box so that
`localhost:<GW_PORT>` reaches the session (see
[Coding Sessions](overview.md#remote-access-from-your-laptop)). Then copy the
settings that `ai-session connect` prints. On the cluster none of this is needed.

### opencode on a CPU session

On a [CPU session](overview.md#cpu-sessions), which has no graphics processor
(`ai-session code --cpu --agent`),
`eval "$(ai-session env)"` loads a different configuration,
`ai-session/opencode.ai-session-cpu.json`, with opencode's tools turned off. The
tool descriptions are most of opencode's prompt, and a CPU node reads prompts
slowly. With tools off, the measured prompt drops from 15,122 to 2,006 tokens and a
reply from about 2.5 minutes to 4 seconds. The 0.5B model there cannot use tools
reliably in any case.

On this kind of session opencode can answer questions but cannot read or edit
files. Use it to try the service and check your setup, not for coding work.

### If you have an `AGENTS.md` workaround file, delete it

Earlier instructions for this service asked for an `AGENTS.md` file in your
repository root that told the model to spell out `<tool_call>` tags character by
character. **That file now does harm: delete it.** Every available model produces
tool calls on its own, and the service reads each model's format with the matching
parser. For `qwen3.8_27B` the parser is `qwen3_coder` (verified in job 53534097,
recorded in `CHANGELOG.md`), and the calls look like this:

```
<tool_call>
<function=read_file>
<parameter=path>
/etc/hostname
</parameter>
</function>
</tool_call>
```

An `AGENTS.md` that asks for a hand-written format tells the model to produce
something other than this. `AGENTS.md` is still useful for ordinary project
instructions. Only the tool-call workaround must go.

### Run

If opencode occasionally prints a tool call as ordinary chat text instead of acting
on it, give the instruction again. If it happens on every turn, check that the
session was started with `--agent` and that no `AGENTS.md` workaround file remains.
If it persists, switch to [aider](aider.md). See also
[Troubleshooting](../troubleshooting.md).

### Seeing the model's reasoning

Some models think before they answer. The session returns that reasoning in a
separate `reasoning_content` field, apart from the answer; for the Qwen3 models this
is done with `--reasoning-parser qwen3` (set in `ai-session/launch_ai_session.sh`;
see [Command Reference](../reference.md)). opencode can show the field as a
**Thinking** block, but does not by default.

To see it, start a session with a thinking model and ask opencode for it:

```bash
ai-session code --model qwen3_4b --agent           # serve a thinking model
eval "$(ai-session env)"                           # opencode now uses rcc/qwen3_4b
opencode run --thinking "…"                        # prints a "Thinking: …" block, then the answer
```

In its interactive screen, opencode shows the thinking block above each reply.

| Model | Thinking |
|---|---|
| `qwen3_4b`, `qwen3.8_27B` | On by default |
| `gemma4_31B` | Only when you ask for it per request |
| `qwen2.5_72B`, `qwen2.5_0.5B` | None, so `--thinking` has no effect |

aider does not show `reasoning_content` with this service. It shows only the answer.

## Cline

Cline is a VS Code extension of the same kind: an agent that works through tool
calling. Give it the same three values against a session started with
`ai-session code --agent`: base URL `http://localhost:<GW_PORT>/v1`, the session
access key as the API key, and model `qwen3.8_27B`. **Cline has not been tested with
this service.** Nothing is known to be wrong with it, and nothing has been verified.
aider is the fallback.

## Step 3: Stop the session

!!! warning "Stop the session as soon as you stop working"
    A session holds its node until it is stopped, however few requests you send.
    Run `ai-session stop` when you finish:

```bash
ai-session stop
```

This releases the GPUs, stops the gateway, and deletes the access
key. It prints a TOKEN USAGE box: the model, where it ran, tokens in, out, and
total, the number of requests, the job id, and the path of the receipt file.
