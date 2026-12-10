# Troubleshooting

This page lists the known failures of the ai-session service and their fixes. Each
section is named after the error message or symptom you see, so searching this site
for the error text brings you here. It assumes you followed one of the client pages
([aider](coding/aider.md), [Continue](coding/continue.md),
[opencode and Cline](coding/opencode.md), [Claude Code](coding/claude-code.md),
[browser chat](getting-started.md)) and something did not work.

## First checks

Run these three commands first, on the login node where you started the session. They
only inspect the session; they hold no graphics processor (GPU) and change nothing.

| Step | Description | Command |
|---|---|---|
| 1 | Is the session starting, ready, failed, or stopped? | `ai-session status` |
| 2 | Is the gateway running, and is a session connected to it? | `curl -sf http://127.0.0.1:<GW_PORT>/__gateway/health` |
| 3 | Does the model server answer through the session address? | `eval "$(ai-session env)" && curl -s "$AISESSION_BASE_URL/models" -H "Authorization: Bearer $AISESSION_API_KEY"` |

Replace `<GW_PORT>` with your port. The default is `8400 + UID % 90` (set in
`ai-session/run_coding_agent.sh` and `ai-session/run_browser_demo.sh`); print yours
with `echo $((8400 + $(id -u) % 90))`.

Step 1 prints one of four things, and also shows whether an access key is set:

- `session: READY -- open the tunnel now.`, followed by the tunnel command for a chat
  session or `client settings: ai-session connect` for a coding session;
- `session: STARTING -- <stage> (m:ss elapsed).`, followed by `NOT ready yet: do not
  open the tunnel.`;
- `session: FAILED -- <reason>.`, with the path of the server log;
- that no session is running.

Step 2 checks the gateway. The gateway is a small relay on the login node that gives
clients one fixed address while the session behind it changes. Expected output:

```
{"gateway":"ok","backend_active":true}
```

This address answers without the access key, so it reports only whether the gateway
is alive and whether a session is connected. It never reports the model server's
internal address, which other users on the login node must not see (see
`ai-session/gateway.py`).

If the command fails, the gateway process is gone: see
[Connection refused after working for a while](#connection-refused-after-working-for-a-while).
If it succeeds but `backend_active` is `false`, the gateway is running but no session
is connected to it, and requests return an error of type `no_backend`. Start a
session from the [coding](coding/overview.md) or [browser chat](getting-started.md)
page.

Step 3 tests the full path to the model. Expected output is a model list in the
OpenAI format, naming the model you started:

```
{"object":"list","data":[{"id":"qwen3.8_27B", ...}]}
```

## `Unknown context window size`

aider warns:

```
Unknown context window size
```

aider did not receive the file that tells it how much text the model accepts (32768
tokens) and that tokens cost nothing. That file is
`ai-session/aider_model_metadata.json`. The `aider` provided by `module load
ai-session` sets it on every start through `AIDER_MODEL_METADATA_FILE`. The warning
therefore means a different aider ran: your own install, earlier on your `PATH`,
started without the session's settings.

To check, run `which aider`. It should print the path inside the ai-session module.

To fix it, run `module load ai-session` and then plain `aider`. To use your own aider
install, run `eval "$(ai-session env)"` in that shell first; it exports the `AIDER_*`
settings, including the file above. Details are on the [aider page](coding/aider.md).

## Prompt reported as too long

aider reports the prompt as too long, or refuses to send a request.

A coding session accepts 32768 tokens in total (set in
`ai-session/run_coding_agent.sh`). For each model it lists,
`ai-session/aider_model_metadata.json` divides that into 28000 tokens of input and
4096 tokens of output, so that a prompt plus its reply always fits. The files you added have exceeded the 28000-token input
limit.

To check, run `/tokens` inside aider to see how much is in use.

To fix it, remove files you are not editing with `/drop <path>`, or reset the
conversation history with `/clear` (added files remain). aider keeps a map of the
repository, so the model still knows the structure of files you drop. `/add` only the
files you intend to edit.

## aider rejects a diff edit

aider reports that it could not apply an edit the model proposed.

The model produced a malformed diff. This happens occasionally. The session's default,
`--edit-format diff` (set in `bin/ai-session`), uses few tokens but depends on the
model writing a well-formed diff for that file.

Retry the request first. If the same file fails repeatedly, switch aider to rewriting
whole files. This is a setting in aider, so the session keeps running. Exit aider and
start it again with the flag, which overrides the session's default:

```bash
aider --edit-format whole
```

## Tool calls fail silently in opencode or Cline

The agent reports that the model responded, but no file changed and no command ran.
The tool call appears as plain text in the model's reply, and neither side raises an
error. There are two causes.

The first is a session started without `--agent`. Tool calling is off by default, so a
session started for aider or Continue accepts no tool calls. Stop it and start it
again:

```bash
ai-session stop
ai-session code --agent
```

The second is a leftover `AGENTS.md` workaround file. Earlier versions of these
instructions asked you to put an `AGENTS.md` in your repository root telling the
model to spell out `<tool_call>` tags character by character. **If you have that
file, delete it.** Every served model now makes tool calls in its own format, and the
launcher selects the matching parser for each model (set in
`ai-session/launch_ai_session.sh`), so the file asks for a format the model does not
use. An `AGENTS.md` with ordinary project instructions is fine; only the tool-call
workaround has to go.

If tool calls still fail with `--agent` set and no workaround file, use
[aider](coding/aider.md). It makes the same edits through ordinary chat requests and
text diffs, without tool calls, against the same session.

## aider says no LLM model was specified, or asks about OpenRouter

Running `aider` prints a message that no model is set, offers to log in to
OpenRouter, or prints:

```
No ai-session is running, so aider has no model to talk to. Start one first:
```

Either no session is running or it is still starting, so there is no model and access
key to load; or an older or separate aider ran that does not load the session's
settings.

To check, run `ai-session status` on the login node, and `which aider`.

If no session is running, start one with `ai-session code` (or `ai-session code
--cpu` to try things out), wait for the READY box, and run `aider` again. If a
session is READY, run `module load ai-session` so that its `aider` comes first on
your `PATH`, or run `eval "$(ai-session env)"` before your own aider. Decline the
OpenRouter offer; it is not needed.

## opencode uses the wrong model

opencode shows a model other than the session's, for example one set by a
repository's own `opencode.json`, or its requests are refused.

opencode read its settings from somewhere other than the running session: a
repository `opencode.json`, or `OPENCODE_CONFIG_CONTENT` left over from an earlier
session in that shell. `eval "$(ai-session env)"` sets a configuration that takes
precedence over a repository `opencode.json`, but only in the shell where you ran it
and only for the session that was running at the time.

To fix it, wait until the session is READY, then run the eval again in the shell
where you run opencode, and restart opencode:

```bash
eval "$(ai-session env)"
opencode
```

opencode then shows the model by its key, for example `qwen3.8_27B`. Run the eval
again after every new session, because each session has a new access key.

## Claude Code says `Not logged in`

`ai-session claude` starts, but Claude Code reports `Not logged in`, or its requests
fail with an authentication error.

`ai-session claude` passes Claude Code the access key of the session that was running
when you launched it, and `ai-session stop` deletes that key. The error means that
session has stopped or been restarted, or that no session was running.

To check, run `ai-session status` on the login node. It should report `READY` and
`access key: set`.

To fix it, exit Claude Code, wait for the session to be READY (start one with
`ai-session code --agent` if none is running), and run `ai-session claude` again. Do
not run `/login` inside this Claude Code. `ai-session claude` uses its own
configuration directory (`~/.ai-session/claude`) and the session key, not your
Anthropic login. See [Claude Code](coding/claude-code.md).

## opencode or Claude Code is slow on a `--cpu` session

On a `--cpu` session, opencode or Claude Code takes tens of seconds to minutes per
reply, or the model does not use tools.

The time goes into reading the prompt. A node with only central processors (CPUs)
reads prompt tokens slowly, and
these clients send large prompts made mostly of tool definitions. For this reason
both run with their tools turned off on a CPU session. The figures below were
measured on `amd` with 16 cores:

| Client | Prompt, tools on | Prompt, tools off | Reply, tools on | Reply, tools off |
|---|---|---|---|---|
| opencode | 15,122 tokens | 2,006 tokens | about 2.5 minutes | 4 seconds |
| Claude Code | 15,000 to 24,000 tokens | 5,859 tokens | 229 seconds | 32 seconds |

The 0.5B model served on CPU cannot use tools reliably in any case.

Use the CPU session only to try the service and check that a client connects. For
real coding work, start a GPU session:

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

The model's files are not completely on disk. The service refuses to reserve GPUs for
a model whose directory lacks `config.json` or `*.safetensors` files, or still
contains `*.incomplete` files from a download in progress.

Research Computing Center (RCC) staff copy new models into place. Wait for that to
finish and start again, or start a model that is already complete, for example:

```bash
ai-session code --model qwen2.5_72B
```

!!! warning "The 72B reserves four GPUs, twice the coding default"
    Stop it with `ai-session stop` when finished. The GPU counts per model are set in
    `bin/ai-session`.

## Port already in use at start

The start command exits with:

```
Something is already listening on :<GW_PORT> (maybe a browser demo or another user).
```

Your port defaults to `8400 + UID % 90`, so two users on one login node normally get
different ports. The check fails in two cases. You may already have a session on this
node: chat and coding sessions share the same default port, so run one at a time. Or
another user may have set their port to yours.

To see what is listening and whether it is yours:

```bash
ss -ltnp | grep :<GW_PORT>
```

If it is your own leftover session, stop it first:

```bash
ai-session stop
```

Otherwise choose a free port:

```bash
GW_PORT=8490 ai-session code
```

!!! note "Set the same GW_PORT on every command"
    `status`, `connect`, and `stop` read `GW_PORT` too. If you set it at start,
    prefix them with the same `GW_PORT=8490` or they inspect the wrong port.

## I opened the tunnel and the page does not load

Shortly after you started the session, the browser shows a connection error or an
empty page at `http://localhost:<UI_PORT>`, or a laptop client cannot connect.

The tunnel was opened before the session was ready. Open WebUI starts only after the
model has loaded, so until the READY box appears nothing is listening on the chat
page's port and the tunnel has nothing to forward to.

To check, run `ai-session status` on the login node. `STARTING` means it is not ready
yet.

Wait until `ai-session status` reports `session: READY -- open the tunnel now.` or
the READY box appears in the starting terminal, then reload the page. A tunnel opened
earlier usually works once the session is ready. If it does not, kill it (`pkill -f
"ssh -N -f -L <UI_PORT>"`) and run the tunnel command again. If the session is READY
and the page still does not load, see the next section.

## The client on your laptop cannot connect

A client on your laptop (aider, Continue, a browser) cannot reach
`http://localhost:<GW_PORT>` although the [first checks](#first-checks) pass on the
login node.

The session's address is served on `127.0.0.1` of the login node where you started
the session and cannot be reached from outside that node. Your laptop reaches it only
through an SSH tunnel to that same login node. Usually the tunnel is not running, or
it was opened to a different login node.

??? question "What is an SSH tunnel?"
    An SSH tunnel (`ssh -L`) forwards a port on your laptop to a port on a
    remote machine over the SSH connection. After
    `ssh -N -L 8412:localhost:8412 ...`, a client on your laptop that connects
    to `localhost:8412` is connected to port 8412 on the login node. `-N` means
    the connection carries only the forward, with no remote shell.

To check, with the tunnel open, run on your laptop:

```bash
curl -sf http://localhost:<GW_PORT>/__gateway/health
```

To fix it, run the tunnel command printed in the `READY` block again. It names the
correct login node. Its form is:

```bash
ssh -N -L <GW_PORT>:localhost:<GW_PORT> <cnetid>@<login-node>.rcc.uchicago.edu
```

Replace both occurrences of `<GW_PORT>` with your port, `<cnetid>` with your CNetID,
and `<login-node>` with the login node named in the `READY` block, not any other
login node.

Leave the tunnel running while you work, and point the laptop client at
`http://localhost:<GW_PORT>/v1`.

## Connection refused after working for a while

The client worked, then requests start failing with connection refused, and
`curl -sf http://127.0.0.1:<GW_PORT>/__gateway/health` fails on the login node.

The gateway runs as a background process on the login node, started from the terminal
where you started the session. When the SSH connection behind that terminal closed
(laptop sleep, network drop), the gateway died with it. **The model server may still
be running and still holding its GPUs.**

To check, run `ai-session status` on the login node. A server still listed under
`server:` means the model server outlived the gateway.

To fix it, stop everything and start again, this time inside `tmux` or `screen` so a
dropped connection cannot kill the gateway. `ai-session stop` is safe to run when
parts of the session are already gone: it counts the tokens, ends any remaining
session, stops any remaining gateway, and prints the tokens consumed.

```bash
ai-session stop
ai-session code
```

## The terminal seems stuck after `submitted jobid`

The start command prints `[start] submitted <model> jobid=<id> port=<port>`, then a
"vLLM is starting -- PLEASE WAIT" banner, and appears to hang.

This is normal: the model is loading. The command waits until the model has loaded
and answered a test request. It prints a progress line with the elapsed time whenever
the stage changes, and periodically while it stays the same, for example
`[1:40] compiling and warming up the model ...`. The stages are: waiting for a
compute node; loading the model weights; compiling and warming up the model; starting
the API server; finishing start-up. Loading a coding model typically takes several
minutes after the node is assigned. While the stage is `waiting for a compute node`,
the cluster is busy and the session holds nothing.

To check, run this in a second terminal on the login node:

```bash
ai-session status
```

`STARTING` with the current stage means it is still loading; wait for `READY`.
`FAILED` gives the reason and the server log path. For more detail, read the launch
log under your state directory (`run/start.log`).

In most cases the fix is to wait. If the model server stops while loading, start-up
ends at once and prints the log path; read the log and the sections above. The start
command gives up after `READY_TIMEOUT` seconds. That is 900 for a coding session (set
in `ai-session/run_coding_agent.sh`) and chosen per model for browser chat (set in
`ai-session/run_browser_demo.sh`). If loading is slow but progressing and will not
finish in time, cancel with `Ctrl-C`, run `ai-session stop`, and restart with a longer
limit, for example `READY_TIMEOUT=1800 ai-session code`.

## Getting help

For anything not covered here, use the support channels listed on the
[front page](index.md). When reporting a problem, include the session id shown by
`ai-session status`, or the job id on the receipt printed at stop. For a usage
question, also include the receipt path printed by `ai-session receipt`.
