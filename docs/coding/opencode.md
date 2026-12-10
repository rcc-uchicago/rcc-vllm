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

`eval "$(ai-session env)"` gives opencode its settings for this session. Run it again
after every new session, because each session has a new access key. The line also
replaces any `OPENAI_API_KEY` in that shell with the session key. It writes nothing
to your repository or to `~/.config/opencode/`.

Check the setup before you spend tokens:

```bash
opencode models   # lists one model: rcc/<the model your session serves>
```

!!! warning "Without the `eval` line, opencode sends your code off the cluster"
    In a shell where you have not run `eval "$(ai-session env)"`, opencode uses its
    own defaults and any `opencode.json` it finds. With no file, it offers opencode's
    free hosted models. A file that names another provider sends your requests there.
    Both carry your code and prompts outside the university. If `opencode models`
    lists anything other than one `rcc/` model, quit and run the `eval` line. A shell
    left over from an earlier session holds an old access key, and the session
    refuses its requests.

### What the service sets

| Setting | Value | Why |
|---|---|---|
| `model`, `small_model` | `rcc/<session model>` | Every request goes to your session, including the short one opencode sends to title a conversation. opencode's own choice for that request is a hosted model. |
| `enabled_providers` | `rcc` only | No other provider can be selected, whatever a file or flag names. |
| `baseURL`, `apiKey` | from `AISESSION_BASE_URL`, `AISESSION_API_KEY` | Requests reach your session through its gateway, with its key. |
| `limit` | 32768-token context, 8192-token output | Tells opencode how much the session accepts. |
| `share`, `autoupdate` | off | opencode does not contact its outside services while you work. |
| `tools` (CPU session only) | all off | See [opencode on a CPU session](#opencode-on-a-cpu-session). |

The full settings are in `ai-session/opencode.ai-session.json`
(`opencode.ai-session-cpu.json` on a CPU session). The `eval` line passes them to
opencode in the variable `OPENCODE_CONFIG_CONTENT` (bin/ai-session).

### Changing a setting

opencode combines settings from several places. The session's settings win for every
key in the table above. Every other key is yours to set, for example permissions,
extra instruction files, agents and tool servers.

| Scope | Where | Example |
|---|---|---|
| One run | a flag on the command line | `opencode --agent plan` starts in the planning agent, which cannot edit files |
| One project | `opencode.json` in the repository root | `{"permission": {"bash": "ask"}}` asks before each shell command |
| Every project | `~/.config/opencode/opencode.json` | `{"mcp": {"my-server": {"enabled": false}}}` turns off a personal tool server |

A model, provider, address or key named in any of these has no effect. `opencode -m`
and an agent's own `model` fail with `Model not found` for anything outside the
session. To use another model, start a session with it
(`ai-session code --model <key> --agent`) and run the `eval` line again.

Turn off personal tool servers (Model Context Protocol servers) for ai-session work.
Each one is described to the model on every request, which makes every prompt longer.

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

### Project instructions

opencode reads `AGENTS.md` in your repository as standing instructions for the
model. If there is no `AGENTS.md`, it reads `CLAUDE.md` instead. A file at
`~/.config/opencode/AGENTS.md` applies to every project. Use these files for
conventions, such as how to run the tests or which directories to leave alone.

If there is no `~/.config/opencode/AGENTS.md`, opencode sends your personal Claude
Code instructions, `~/.claude/CLAUDE.md`, with every request. To stop that, and the
project `CLAUDE.md` fallback, run `export OPENCODE_DISABLE_CLAUDE_CODE_PROMPT=1`
after the `eval` line.

#### If you have an `AGENTS.md` workaround file, delete it

Earlier instructions for this service asked for an `AGENTS.md` file in your
repository root that told the model to spell out `<tool_call>` tags character by
character. **That file now does harm: delete it.** Every available model produces
tool calls on its own, and the service reads each model's format with the matching
parser (`qwen3_coder` for `qwen3.8_27B`, job 53534097). A file that asks for a
hand-written format makes the model produce something else. Keep `AGENTS.md` for
ordinary project instructions. Only the tool-call workaround must go.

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
