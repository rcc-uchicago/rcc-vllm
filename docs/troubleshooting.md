# Troubleshooting

Each section is named after the error message or symptom you see. The client pages
are [aider](coding/aider.md), [Continue](coding/continue.md),
[opencode and Cline](coding/opencode.md), [Claude Code](coding/claude-code.md), and
[browser chat](getting-started.md).

## First checks

Run these on the login node where you started the session. They change nothing and
hold no graphics processor (GPU).

| Step | Question | Command |
|---|---|---|
| 1 | Is the session starting, ready, failed, or stopped? | `ai-session status` |
| 2 | Is the gateway running, and is a session connected to it? | `curl -sf http://127.0.0.1:<GW_PORT>/__gateway/health` |
| 3 | Does the model answer through the session address? | `eval "$(ai-session env)" && curl -s "$AISESSION_BASE_URL/models" -H "Authorization: Bearer $AISESSION_API_KEY"` |

`<GW_PORT>` defaults to `8400 + UID % 90`; print yours with
`echo $((8400 + $(id -u) % 90))`.

Step 1 prints `READY`, `STARTING` with the current stage, `FAILED` with the reason
and the path of the server log, or that no session is running. Step 2 needs no access
key and should print:

```
{"gateway":"ok","backend_active":true}
```

If the command fails, the gateway process is gone: see
[Connection refused after working for a while](#connection-refused-after-working-for-a-while).
If `backend_active` is `false`, no session is connected and requests return an error
of type `no_backend`; start a session from the [coding](coding/overview.md) or
[browser chat](getting-started.md) page.

Step 3 should print a model list naming the model you started:

```
{"object":"list","data":[{"id":"qwen3.8_27B", ...}]}
```

## `Unknown context window size`

aider prints this warning when it did not receive
`ai-session/aider_model_metadata.json`, which the `aider` from `module load
ai-session` sets through `AIDER_MODEL_METADATA_FILE`. A different aider ran: your own
install, earlier on your `PATH` (check with `which aider`).

Run `module load ai-session` and then plain `aider`. To use your own install, run
`eval "$(ai-session env)"` in that shell first, which exports the `AIDER_*` settings.
See the [aider page](coding/aider.md).

## Prompt reported as too long

aider reports the prompt as too long, or refuses to send a request.

A coding session accepts 32768 tokens in total (`ai-session/run_coding_agent.sh`),
which `ai-session/aider_model_metadata.json` divides into 28000 of input and 4096 of
output. The files you added have exceeded the input limit; `/tokens` inside aider
shows how much is in use.

Remove files you are not editing with `/drop <path>`, or reset the conversation
history with `/clear` (added files remain).

## aider rejects a diff edit

aider reports that it could not apply an edit: the model produced a malformed diff.
The session's default, `--edit-format diff` (`bin/ai-session`), uses few tokens but
depends on a well-formed diff.

Retry the request first. If the same file fails repeatedly, exit aider and start it
again rewriting whole files; the session keeps running:

```bash
aider --edit-format whole
```

## Tool calls fail silently in opencode or Cline

The agent reports that the model responded, but no file changed and no command ran;
the tool call appears as plain text in the reply. There are two causes.

The first is a session started without `--agent`; tool calling is off by default.
Restart it:

```bash
ai-session stop
ai-session code --agent
```

The second is a leftover `AGENTS.md` workaround file. Earlier versions of these
instructions asked you to put an `AGENTS.md` in your repository root telling the
model to spell out `<tool_call>` tags character by character. **If you have that
file, delete it.** Every served model now makes tool calls in its own format, with a
matching parser selected by the launcher (`ai-session/launch_ai_session.sh`), so the
file asks for a format the model does not use. An `AGENTS.md` with ordinary project
instructions is fine.

If tool calls still fail, use [aider](coding/aider.md), which makes the same edits
through text diffs, without tool calls, against the same session.

## aider says no LLM model was specified, or asks about OpenRouter

Running `aider` prints a message that no model is set, offers to log in to
OpenRouter, or prints:

```
No ai-session is running, so aider has no model to talk to. Start one first:
```

Check with `ai-session status` and `which aider`. If no session is running, start
one with `ai-session code` (or `ai-session code --cpu` to try things out), wait for
the READY box, and run `aider` again. If a session is READY, a separate aider ran:
run `module load ai-session` so that its `aider` comes first on your `PATH`, or run
`eval "$(ai-session env)"` before your own aider. Decline the OpenRouter offer.

## opencode uses the wrong model

opencode shows a model other than the session's, or its requests are refused.

It read its settings from a repository `opencode.json`, or from
`OPENCODE_CONFIG_CONTENT` left over from an earlier session in that shell.
`eval "$(ai-session env)"` overrides a repository `opencode.json`, but only in the
shell where you ran it and only for the session running at the time. Wait until the
session is READY, then:

```bash
eval "$(ai-session env)"
opencode
```

opencode then shows the model by its key, for example `qwen3.8_27B`. Repeat the eval
after every new session, because each has a new access key.

## Claude Code says `Not logged in`

Claude Code reports `Not logged in`, or its requests fail with an authentication
error.

`ai-session claude` passes Claude Code the access key of the session running when you
launched it, and that session has stopped or restarted. `ai-session status` should
report `READY` and `access key: set`.

Exit Claude Code, wait for the session to be READY (start one with
`ai-session code --agent` if needed), and run `ai-session claude` again. Do not run
`/login` inside this Claude Code: it uses its own configuration directory
(`~/.ai-session/claude`) and the session key, not your Anthropic login. See
[Claude Code](coding/claude-code.md).

## opencode or Claude Code is slow on a `--cpu` session

On a `--cpu` session, opencode or Claude Code takes tens of seconds to minutes per
reply, or the model does not use tools.

A node with only central processors (CPUs) reads prompt tokens slowly, and these
clients send prompts made mostly of tool definitions, so both run with tools turned
off on a CPU session. Measured on `amd` with 16 cores, a reply then takes 4 seconds
in opencode and 32 seconds in Claude Code, against about 2.5 minutes and 229 seconds
with tools on. The prompt is 2,006 tokens with tools off against 15,122 with them on
in opencode, and 5,859 against 15,000 to 24,000 in Claude Code. The 0.5B model cannot
use tools reliably in any case (see the
[Command Reference](reference.md#trying-the-service-without-a-gpu)). Use the CPU session only to check that a
client connects, and a GPU session for real work:

```bash
ai-session stop
ai-session code --agent
```

## `model '...' is not fully staged`

The start command exits immediately with:

```
ERROR: model 'qwen3.8_27B' is not fully staged at: <path>
       (missing config.json/*.safetensors, or a download is still in flight).
```

The service refuses to reserve GPUs for a model whose directory is incomplete or
still contains `*.incomplete` files. Research Computing Center staff copy new models
into place. Wait for that to finish, or start a model that is complete, for example:

```bash
ai-session code --model qwen2.5_72B
```

!!! warning "The 72B reserves four GPUs, twice the coding default"
    Stop it with `ai-session stop` when finished.

## Port already in use at start

The start command exits with:

```
Something is already listening on :<GW_PORT> (maybe a browser demo or another user).
```

Either you already have a session on this node (chat and coding sessions share the
same default port, so run one at a time), or another user has set their port to
yours. To see what is listening:

```bash
ss -ltnp | grep :<GW_PORT>
```

If it is your own leftover session, run `ai-session stop`. Otherwise choose a free
port:

```bash
GW_PORT=8490 ai-session code
```

!!! note "Set the same GW_PORT on every command"
    `status`, `connect`, and `stop` read `GW_PORT` too. Prefix them with the same
    `GW_PORT=8490` or they inspect the wrong port.

## I opened the tunnel and the page does not load

Shortly after you started the session, the browser shows a connection error or an
empty page at `http://localhost:<UI_PORT>`.

The tunnel was opened before the session was ready, so nothing was listening on the
chat page's port.

Wait until `ai-session status` reports `session: READY -- open the tunnel now.`, then
reload the page. If it still does not load, kill the tunnel (`pkill -f "ssh -N -f -L
<UI_PORT>"`) and run the tunnel command again. If that fails too, see the next
section.

## The client on your laptop cannot connect

A client on your laptop (aider, Continue, a browser) cannot reach
`http://localhost:<GW_PORT>` although the [first checks](#first-checks) pass on the
login node.

The session's address is served on `127.0.0.1` of the login node where you started
it, so your laptop reaches it only through an SSH tunnel to that same node (explained
under [Getting Started](getting-started.md#step-2-open-the-ssh-tunnel)). Usually the
tunnel is not running, or it was opened to a different login node. With the tunnel
open, check on your laptop:

```bash
curl -sf http://localhost:<GW_PORT>/__gateway/health
```

To fix it, run the tunnel command printed in the `READY` block again. Its form is:

```bash
ssh -N -L <GW_PORT>:localhost:<GW_PORT> <cnetid>@<login-node>.rcc.uchicago.edu
```

`<login-node>` is the node named in the `READY` block, not any other login node and
not the `midway3.rcc.uchicago.edu` alias. Leave the tunnel running while you work,
and point the laptop client at `http://localhost:<GW_PORT>/v1`.

If your network cannot reach that node directly, jump through the alias, which asks
you to log in twice:
`ssh -N -f -L <PORT>:localhost:<PORT> -J <cnetid>@midway3.rcc.uchicago.edu <cnetid>@<login-node>`.

## Connection refused after working for a while

The client worked, then requests fail with connection refused, and
`curl -sf http://127.0.0.1:<GW_PORT>/__gateway/health` fails on the login node.

The gateway is a background process of the terminal where you started the session.
When that terminal's SSH connection closed (laptop sleep, network drop), the gateway
died with it. **The model server may still be running and still holding its GPUs**;
`ai-session status` then still lists it under `server:`.

Stop everything and start again inside `tmux` or `screen`. `ai-session stop` is safe
to run when parts of the session are already gone, and still prints the tokens
consumed.

```bash
ai-session stop
ai-session code
```

## The terminal seems stuck after `submitted jobid`

The start command prints `[start] submitted <model> jobid=<id> port=<port>`, then a
"vLLM is starting -- PLEASE WAIT" banner, and appears to hang.

This is normal: the model is loading, which typically takes several minutes after
the node is assigned. A progress line such as
`[1:40] compiling and warming up the model ...` is printed at each stage. The stages
are: waiting for a compute node; loading the model weights; compiling and warming up
the model; starting the model server; finishing start-up. While the stage is `waiting for a compute node`, the cluster is busy and the session holds
nothing.

Run `ai-session status` in a second terminal: `STARTING` means wait. The launch log
is `run/start.log` under your state directory.

If the model server stops while loading, start-up ends at once and prints the log
path. Otherwise the start command gives up after `READY_TIMEOUT` seconds: 900 for a
coding session (`ai-session/run_coding_agent.sh`), chosen per model for browser chat
(`ai-session/run_browser_demo.sh`). If loading is progressing but too slow, cancel
with `Ctrl-C`, run `ai-session stop`, and restart with a longer limit, for example
`READY_TIMEOUT=1800 ai-session code`.

## Getting help

For anything not covered here, use the support channels listed on the
[front page](index.md). Include the session id shown by `ai-session status`, or the
job id on the receipt printed at stop. For a usage question, also include the receipt
path printed by `ai-session receipt`.
