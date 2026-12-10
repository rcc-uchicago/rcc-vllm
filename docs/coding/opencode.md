# opencode and Cline (Tool-Calling Agents)

opencode and Cline are coding agents that act on their own. Where
[aider](aider.md) asks the model for edits as plain text, these use tool calling:
the model replies with a function name plus JSON arguments, and the agent carries it
out, for example by reading a file, applying an edit, or running `grep` or `squeue`.

opencode is a supported client and needs no configuration file. aider remains the
default and recommended client. The session must be started with
`ai-session code --agent`; one started for aider or [Continue](continue.md) does not
accept tool calls. [Coding Sessions](overview.md) explains sessions, the gateway,
and SSH tunnels, and [Agent responsibilities and risks](agents.md) what an agent can
do in your name.

## Step 1: Start the session with tool calling enabled

Run this on the login node, inside `tmux` or `screen`:

```bash
ai-session code --agent
```

!!! warning "A running session holds its node whether or not you send requests"
    The session occupies its graphics processors (GPUs; 2 A100 for the default
    Qwen3.8-27B) until you stop it, busy or idle. Stop with `ai-session stop` as
    soon as you finish.

`--agent` turns on tool calling and changes nothing else: the context window stays
at 32768 tokens. Do not start opencode before
the READY box appears, typically after several minutes. From another terminal,
`ai-session status` reports `session: STARTING -- <stage>` and then
`session: READY`.

## Step 2: Run opencode

Run this on the login node, in your git repository:

```bash
module load opencode
cd /path/to/your/repo
eval "$(ai-session env)"
opencode
```

`eval "$(ai-session env)"` sets the session URL, access key, and model name, and
`OPENCODE_CONFIG_CONTENT`, a complete opencode configuration built from them. You
need no `opencode.json`, and nothing in your repository or `~/.config/opencode/` is
changed. Run the line again after you start a new session, because the access key
changes. **The line also replaces any `OPENAI_API_KEY` you had in that shell with
the session key.**

The configuration (`ai-session/opencode.ai-session.json`) keeps every request on
the cluster:

| Setting | Effect |
|---|---|
| `model` and `small_model` | Both name the session's model. opencode's own default `small_model`, used for session titles, is hosted elsewhere. |
| `enabled_providers` | Makes the session the only provider you can select. |
| `share` disabled, `autoupdate` off | opencode does not contact its outside services while you work. |
| `limit` | Declares the 32768-token context window and an 8192-token output cap. |

It overrides a repository's own `opencode.json`, so a project file that names
another model does not redirect your requests. Check the setup before you spend
tokens:

```bash
opencode models   # lists one model: rcc/<the model your session serves>
```

!!! note "A per-repository file is still possible"
    `$AISESSION_HOME/ai-session/opencode.example.json` is an `opencode.json` you can
    keep in a repository. It reads the URL and key from the environment, so you
    still run `eval "$(ai-session env)"` first. Its model name is fixed to
    `qwen3.8_27B`; edit it if you run another model.

!!! note "Personal MCP servers inflate every prompt"
    Tool servers (Model Context Protocol servers) listed in your personal
    `~/.config/opencode/opencode.json` are described to the model on every request.
    Turn them off for ai-session work by setting `"enabled": false` on each entry.

### opencode on your laptop

Install opencode with `curl -fsSL https://opencode.ai/install | bash` or
`npm install -g opencode-ai`. Open the SSH tunnel printed in the READY box (see
[Coding Sessions](overview.md#remote-access-from-your-laptop)), then copy the
settings that `ai-session connect` prints.

### opencode on a CPU session

On a [CPU session](overview.md#cpu-sessions) (`ai-session code --cpu --agent`),
`eval "$(ai-session env)"` loads `ai-session/opencode.ai-session-cpu.json`, which
turns opencode's tools off. The measured prompt drops from 15,122 to 2,006 tokens
and a reply from about 2.5 minutes to 4 seconds. opencode can then answer questions
but cannot read or edit files, so use this to check your setup, not for coding work.

### If you have an `AGENTS.md` workaround file, delete it

Earlier instructions for this service asked for an `AGENTS.md` file in your
repository root that told the model to spell out `<tool_call>` tags character by
character. **That file now does harm: delete it.** Every available model produces
tool calls on its own, and the service reads each model's format with the matching
parser (`qwen3_coder` for `qwen3.8_27B`, job 53534097). A file that asks for a
hand-written format tells the model to produce something else. `AGENTS.md` is still
useful for ordinary project instructions. Only the tool-call workaround must go.

### Run

If opencode occasionally prints a tool call as ordinary chat text instead of acting
on it, give the instruction again. If it happens on every turn, see
[Tool calls fail silently in opencode or Cline](../troubleshooting.md#tool-calls-fail-silently-in-opencode-or-cline),
or switch to [aider](aider.md).

### Seeing the model's reasoning

Some models think before they answer, and the session returns that reasoning in a
separate `reasoning_content` field (for the Qwen3 models with
`--reasoning-parser qwen3`, set in `ai-session/launch_ai_session.sh`; see the
[Command Reference](../reference.md#thinking-and-where-the-reasoning-text-goes)).
opencode shows it as a **Thinking** block above each reply in its interactive
screen, and on the command line when you ask:

```bash
ai-session code --model qwen3_4b --agent           # serve a thinking model
eval "$(ai-session env)"                           # opencode now uses rcc/qwen3_4b
opencode run --thinking "…"                        # prints a "Thinking: …" block, then the answer
```

`qwen3_4b` and `qwen3.8_27B` think by default and `gemma4_31B` only when you ask per
request. `qwen2.5_72B` and `qwen2.5_0.5B` do not think, so `--thinking` has no
effect. aider shows only the answer.

## Cline

Cline is a VS Code extension that also works through tool calling. Against a session
started with `ai-session code --agent`, give it the base URL
`http://localhost:<GW_PORT>/v1`, the session access key as the API key, and model
`qwen3.8_27B`. **Cline has not been tested with this service.** aider is the
fallback.

## Step 3: Stop the session

```bash
ai-session stop
```

This releases the GPUs, stops the gateway, deletes the access key, and prints the
TOKEN USAGE box described under
[Coding Sessions](overview.md#step-3-stop-the-session).
