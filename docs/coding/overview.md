# Coding Sessions

`ai-session code` starts a language model on an RCC compute node and prints the
settings a coding tool needs to reach it. You run the tool yourself in the
repository you want to edit; prompts, file contents, and replies stay on the
cluster. [AI Sessions on RCC](../index.md) explains how the model, the gateway, and
your tool fit together, and [Getting Started](../getting-started.md) covers the
browser counterpart, `ai-session chat`.

!!! warning "A running session holds its node whether or not you send requests"
    The session reserves its graphics processors (GPUs), or its processor cores on
    a [CPU session](#cpu-sessions), from start until you stop it. Run
    `ai-session stop` as soon as you finish. [Billing and Service Units](../billing.md)
    explains the charge.

## Quick Start

| Step | Description | Command | Run on |
|---|---|---|---|
| 0 | Put `ai-session` on your PATH (once per shell) | `module load ai-session` | Login node |
| 1 | Start the session; wait for the READY box | `ai-session code` (first run: add `--account <acct> --partition <part>`) | Login node |
| 2 | Check whether it is ready (from any terminal) | `ai-session status` | Login node |
| 3 | In the git repository you want to edit, start a client | `aider`, or `eval "$(ai-session env)"` then `opencode` | Login node or Local machine |
| 4 | Stop the session, free the node, print the tokens consumed | `ai-session stop` | Login node |

## Step 1: Start the session and gateway

Run this on the login node, inside `tmux` or `screen`, so that a dropped SSH
connection does not stop the gateway:

```bash
ai-session code
```

The command submits the model to a GPU node, prints a "PLEASE WAIT" banner and a
progress line for each loading stage, and after several minutes ends with a READY
box. Leave this terminal running, and do not start a client or open a tunnel before
the READY box appears.

| Option | What it does |
|---|---|
| `--account NAME`, `--partition NAME` | The Slurm account and GPU partition. Required on your first session, then remembered in `~/.ai-session/config` (see [Getting Started](../getting-started.md#step-1-start-the-session)). |
| `--time HH:MM:SS` | The session time limit, default `02:00:00`. The session ends at this limit even if you forget to stop it. |
| `--model KEY` | Runs a different model (see [Choosing a model](#choosing-a-model)). |
| `--agent` | Lets the model call tools. [opencode and Cline](opencode.md) and [Claude Code](claude-code.md) require it; aider and Continue do not. |
| `--cpu` | Runs the session on a node with no GPU (see [CPU sessions](#cpu-sessions)). |

### Is it ready? `ai-session status`

Run `ai-session status` from any terminal on the same login node. It reports
`session: STARTING` with the current stage, `session: READY -- open the tunnel
now.`, or `session: FAILED` with the path of the server log (see the
[Command Reference](../reference.md#start-up-progress-and-ai-session-status)).

The READY box prints the `eval "$(ai-session env)"` line, the SSH tunnel command for
your laptop, and the access key; `ai-session connect` shows them again. If the
command exits with an error instead, see [Troubleshooting](../troubleshooting.md).

## Step 2: Run the coding tool

In a second terminal, change into the git repository you want to edit and start a
client. aider and opencode need no configuration file:

```bash
cd /path/to/your/repo
aider                                   # reads the running session's settings itself
```

```bash
module load opencode                    # opencode needs a session started with --agent
cd /path/to/your/repo
eval "$(ai-session env)"
opencode
```

aider must run inside a git repository; run `git init` first if necessary.

| Client | What it is |
|---|---|
| [aider](aider.md) | The default. A terminal program that edits files as text changes. |
| [Continue (VS Code and JetBrains)](continue.md) | Chat and editing inside your editor. |
| [opencode and Cline (Tool-Calling Agents)](opencode.md) | Agents that act on their own. They require `ai-session code --agent`. |
| [Claude Code](claude-code.md) | `ai-session claude` runs Claude Code against the session's model. |

Before you run an agent, read [Agent responsibilities and risks](agents.md): it acts
with your full cluster permissions. To run a tool on your laptop, first open the
tunnel under [Remote access from your laptop](#remote-access-from-your-laptop).

To check the gateway first, run this on the login node with the port printed at
start. It exits 0 when the gateway is healthy:

```bash
curl -sf "http://127.0.0.1:<GW_PORT>/__gateway/health"
```

## Step 3: Stop the session

Run this on the login node as soon as you stop working:

```bash
ai-session stop
```

It releases the node, stops the gateway, deletes the access key, and prints a TOKEN
USAGE box: the model, tokens in and out, the number of requests, the job id, and the
path of the receipt file. No service unit figure is printed. `ai-session receipt`
prints the newest box again.

## Connection parameters

One command loads the values every client needs into your shell:

```bash
eval "$(ai-session env)"
```

It sets `AISESSION_BASE_URL`, `AISESSION_API_KEY`, `AISESSION_MODEL`, and
`AISESSION_DEVICE` (`gpu` or `cpu`); `OPENCODE_CONFIG_CONTENT`, a complete opencode
configuration; and `OPENAI_API_BASE`, `OPENAI_API_KEY`, and `AIDER_*` settings for
aider (listed in the
[Command Reference](../reference.md#client-settings-ai-session-env)). The same lines
are written to `~/.ai-session/env` (mode 600).

**The command replaces any `OPENAI_API_KEY` you had in that shell with the session
key.** Run it again after each new session, because the key changes every time.
`ai-session connect` prints the literal values, ready to paste into any client.

| Parameter | Value |
|---|---|
| Base URL | `$AISESSION_BASE_URL`, which is `http://localhost:<GW_PORT>/v1`. The port differs per user (`8400 + UID % 90`). |
| API key | `$AISESSION_API_KEY`, the session access key (see below) |
| Model name | `qwen3.8_27B` (default), or `gemma4_31B` / `qwen3.6_35B` / `qwen2.5_72B` / `qwen3_4b`, or `qwen2.5_0.5B` on a CPU session; must equal the model you started. aider and Continue put `openai/` in front, for example `openai/qwen3.8_27B`. |

### The session access key

Each session creates a random access key, and a request without it is refused with
HTTP 401. Use it as the API key in every client. The READY box and
`ai-session connect` print it, and `ai-session status` shows its first six
characters. It is saved at `<state-dir>/logs/gateway/session_key` (mode 600); aider
and `ai-session claude` load it themselves.

To share your session, give a labmate the key. They open their own tunnel to your
`GW_PORT` and set the key in their client. All of their usage is recorded under you.
`ai-session stop` deletes the key, and the next session creates a new one. One
exception: a gateway that RCC staff start by hand with no key configured does not
check the key (`ai-session/gateway.py`).

## Remote access from your laptop

The gateway listens only on the login node where you started the session, so a
client on your laptop reaches it through an SSH tunnel. Once the session is READY,
run this on your local machine and leave it running:

```bash
ssh -N -L <GW_PORT>:localhost:<GW_PORT> <cnetid>@<login-node>.rcc.uchicago.edu
```

`<login-node>` must be the node named in the READY box, which prints this command
filled in (with `-f`, which sends the tunnel to the background). Then copy the
client settings from `ai-session connect`; the base URL is
`http://localhost:<GW_PORT>/v1`.

If your network cannot reach that login node directly, go through the general login
address, which asks you to authenticate twice:

```bash
ssh -N -L <GW_PORT>:localhost:<GW_PORT> -J <cnetid>@midway3.rcc.uchicago.edu <cnetid>@<login-node>
```

A client on the login node needs no tunnel. For a tunnel that does not connect, see
[Troubleshooting](../troubleshooting.md#the-client-on-your-laptop-cannot-connect).

## Choosing a model

`ai-session code` runs `qwen3.8_27B` (Qwen3.8-27B) unless you pass `--model`. The
service picks the GPU configuration for each model.

| Model key | When to use it | GPUs | Floor (service units per hour) |
|---|---|---:|---:|
| `qwen3.8_27B` | The default. Thinks before answering; accepts images. | 2 x A100 | 2.0 |
| `gemma4_31B` | The second coding model and the cheapest capable one. See [below](#choosing-between-the-two-coding-models). | 2 x A40 (or 2 x A100 at 2.0) | 1.0 |
| `qwen3.6_35B` | A coding model that fits on one GPU. A 4-bit copy of Qwen3.6-35B-A3B; the full-precision original solved 43.3% of our 60 coding problems, and the 4-bit copy is not yet measured. Thinks before answering. | 1 x A100 | 1.0 |
| `qwen3_4b` | The small model: debugging, quick questions, simple edits. The cheapest choice for `--agent` clients and [tool servers](mcp.md). | 1 x A100-80GB | 1.0 |
| `qwen2.5_72B` | The general 72B model behind the web chat page, for mixed code and prose. | 4 x A100-80GB | 4.0 |

The floor is the minimum charge for holding the GPUs.
[Billing and Service Units](../billing.md) has the formula and the measured rates,
and the [Command Reference](../reference.md#models) the full model list.

### Choosing between the two coding models

Both models carry the Apache-2.0 licence, call tools, and accept images. They differ
in how they spend your GPU time.

| | `qwen3.8_27B` (default) | `gemma4_31B` |
|---|---|---|
| Size | 27.8B, 51.8 GiB | 30.7B, 58.3 GiB |
| Thinking before answering | on by default (`reasoning_effort` low/medium/xhigh) | off by default, on request |
| Runs on | A100, H100 | A40, A100 |
| Cheapest floor (service units per hour) | 2.0 (2 × A100) | 1.0 (2 × A40) |
| Our coding benchmark | 50.0% | 66.7% |

Start with `qwen3.8_27B`, which reasons before it answers and suits hard problems.
Choose `gemma4_31B` for cheaper, faster replies: it scored higher on our coding
benchmark, and on A40 cards it is the least expensive capable coding model here.

!!! warning "The two benchmark figures are not like-for-like"
    Both models answered the same 60 problems with thinking turned off. That is
    Gemma's default but not Qwen's, which defaults to `reasoning_effort: xhigh`. So
    50.0% is a lower bound for `qwen3.8_27B`, and the 16.7-point gap favours Gemma.
    Read the two numbers with this caveat wherever they appear (`CHANGELOG.md`; Gemma
    scored in job 53554777, Qwen in job 53496745).

!!! tip "For `gemma4_31B`, prefer A40 over A100 — it is faster *and* cheaper"
    This is the reverse of the usual ordering (jobs 53710675 and 53707470,
    `billing/rate_table.json`):

    | | 2 × A40 | 2 × A100 40GB |
    |---|---|---|
    | Reply writing | 349 tokens per second | 336 tokens per second |
    | Memory left for requests in progress | 9.17 GiB (51,325 tokens) | 4.71 GiB (26,342 tokens) |
    | Cost per 1k output tokens | 0.000797 service units | 0.001652 service units |
    | Reservation floor | 1.0 service units per hour | 2.0 service units per hour |

    The A40 has 46 GiB of memory against 40 GiB, so it serves more requests at
    once. Pass `CONSTRAINT=a40` to require it. On any GPU type other than A40 and A100, a
    Gemma session is charged the floor only.

```bash
ai-session code --model gemma4_31B
```

Gemma thinks only if you ask it to, per request:

```json
{"chat_template_kwargs": {"enable_thinking": true}}
```

**Thinking costs 5–12× the tokens and 5–12× the wall time**, with no improvement on
the two problems we tried (job 53587542). A session is charged for the time it holds
its GPUs, so that is 5–12× the cost. Leave thinking off unless a problem needs it.

!!! note "`qwen3.8_27B`: floor billing, and a word about thinking"
    The default model has no measured rate on A100, where it runs by default
    (`billing/rate_table.json`). Its sessions are charged the floor, 2.0 service
    units per hour, with no charge per token. Budget by the clock, not by tokens.

    It thinks at `reasoning_effort: xhigh` by default, which can hold the GPUs
    longer than you expect. Pass `low` or `medium` for routine edits and keep
    `xhigh` for hard problems.

## CPU sessions

`--cpu` runs a session on a node with no GPU. It runs one model only, the 0.5B
`qwen2.5_0.5B` (Qwen2.5-0.5B-Instruct); any other `--model` is refused, and so is
`--lora`. Name a partition without GPUs (`amd` or `caslake`) with `--partition` the
first time. It is remembered in `~/.ai-session/config` separately from your GPU
partition.

```bash
ai-session code --cpu --partition amd            # for aider
ai-session code --cpu --agent --partition amd    # for opencode or Claude Code
```

The model is ready about 2 to 3 minutes after the job starts (`amd`, 16 cores), and
clients connect exactly as on a GPU session. Use a CPU session to try the service
and check that a client is set up correctly, not for coding work: a 0.5B model
produces poor edits and cannot use tools reliably. opencode and Claude Code run
there with their tools turned off, because a CPU node reads their tool descriptions
slowly:

| Client | Prompt with tools | Prompt without tools | Reply with tools | Reply without tools |
|---|---:|---:|---:|---:|
| opencode | 15,122 tokens | 2,006 tokens | about 2.5 min | 4 s |
| Claude Code | 15,000–24,000 tokens | 5,859 tokens | 229 s | 32 s |

A CPU session also holds its node until you stop it.

## Context window and prompt sizing

The context window, your prompt plus the reply, is 32768 tokens on a coding session.
aider divides the window into 28000 input tokens and 4096 output
tokens (`ai-session/aider_model_metadata.json`). If the files you add exceed the
input share, see
[Troubleshooting](../troubleshooting.md#prompt-reported-as-too-long).

One person on a two-GPU coding session sees roughly 15 to 30 tokens per second. The
rates on the billing page are higher because they total 64 simultaneous requests.

## Build your own agent

Every session accepts the OpenAI chat request format, and every model returns tool
calls in the `tool_calls` field (jobs 53534097 and 53544725), so any framework that
sends that format can drive an agent.
[Build your own agent](agents.md#build-your-own-agent) has a runnable example.
