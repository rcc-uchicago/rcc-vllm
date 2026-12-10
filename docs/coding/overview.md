# Coding Sessions

A coding session runs a language model on an RCC compute node and connects it to a
coding tool that reads and edits the code in your project folder. Prompts, file
contents, and replies stay on the cluster. The terminal tools (aider, opencode) run
over SSH where your code already lives, so you need no graphical display and no copy
of the repository on your laptop.

A session holds its node from start until you stop it, busy or idle. The node has
graphics processors (GPUs), or only processor cores (CPUs) for a
[CPU session](#cpu-sessions). When you stop the session it prints the tokens it
consumed; [Billing and Service Units](../billing.md) explains the policy.

The command is `ai-session code`. It is the coding counterpart of `ai-session chat`,
described on [Getting Started](../getting-started.md). It starts the model and the
gateway, a small program on the login node that gives your session one fixed web
address and counts tokens. It then prints a READY box that tells you how to start a
coding tool, which you run yourself in the repository you want to edit. The default
tool is aider, which needs the folder to be a git repository.
[Continue](continue.md), [opencode and Cline](opencode.md), and
[Claude Code](claude-code.md) connect to the same address. The gateway accepts the
OpenAI request format, which most coding tools can send.
[AI Sessions on RCC](../index.md) describes how the model, the gateway, and your
tool fit together.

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

The command submits the model to a GPU node, waits until the model is loaded, starts
the gateway, and prints a READY box. Loading the default 27B model typically takes
several minutes. Leave this terminal running.

Before the job is submitted the command prints `usage is reported as the tokens this
session consumes (shown when you stop it).` While the model loads, a banner says the
session is not ready:

```
==================================================================
  vLLM is starting -- PLEASE WAIT. The session is NOT ready yet.
  Do not start opencode or aider (or open an SSH tunnel) until
  you see the READY box with the connection settings. Progress
  is shown below; from another terminal, `ai-session status`
  shows it too.
==================================================================
```

Progress lines with the elapsed time follow, for example
`[1:40] compiling and warming up the model ...`. The stages are, in order: waiting
for a compute node; loading the model weights; compiling and warming up the model;
starting the API server; finishing start-up. If the model stops while loading,
start-up ends at once and prints the path of the server log.

| Option | What it does |
|---|---|
| `--account NAME`, `--partition NAME` | The Slurm account and GPU partition to run under. Required on your first session, then remembered in `~/.ai-session/config` (see [Getting Started](../getting-started.md#step-1-start-the-session)). |
| `--time HH:MM:SS` | The session time limit, default `02:00:00`. The session ends at this limit even if you forget to stop it. |
| `--model KEY` | Runs a different model (see [Choosing a model](#choosing-a-model)). |
| `--agent` | Lets the model call tools. [opencode and Cline](opencode.md) and [Claude Code](claude-code.md) require it; aider and Continue do not. |
| `--cpu` | Runs the session on a node with no GPU (see [CPU sessions](#cpu-sessions)). |

!!! warning "A running session holds its node whether or not you send requests"
    `ai-session code` reserves GPUs until the session ends. Stop it as soon as you
    finish: `ai-session stop`

### Is it ready? `ai-session status`

Run `ai-session status` from any terminal on the same login node. It costs nothing
and prints one of:

```
session: STARTING -- compiling and warming up the model (1:40 elapsed).
  NOT ready yet: do not open the tunnel. Run `ai-session status` again in a minute.
```

```
session: READY -- open the tunnel now.
  client settings: ai-session connect
```

```
session: FAILED -- the model server stopped while loading.
  log: <path to the server log>
```

When the session is ready, the start command ends with a READY box of this form:

```
================ READY -- coding session: qwen3.8_27B ================

  In your git repository on this login node (<login-node>):

    eval "$(ai-session env)"     # loads the URL, access key and model

  then start a client:

    opencode      (first: module load opencode)
    aider

  From your laptop instead, open a tunnel first, then copy the settings
  that `ai-session connect` prints:

    ssh -N -f -L <GW_PORT>:localhost:<GW_PORT> <cnetid>@<login-node>.rcc.uchicago.edu

  Access key: <key>
  (lab members may use it too; their usage is recorded under you, <cnetid>)
=======================================================================

`ai-session connect` shows these settings again; `ai-session stop` ends the session.
```

On a session started without `--agent`, the opencode line adds
`-- needs a session started with --agent`. If the command exits with an error
instead, see [Troubleshooting](../troubleshooting.md).

## Step 2: Run the coding tool

Open a second terminal, change into the git repository you want to edit, and start a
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

aider must run inside a git repository; run `git init` first if necessary. Each
client has its own page:

| Client | What it is |
|---|---|
| [aider](aider.md) | The default. A terminal program that edits files as text changes. |
| [Continue (VS Code and JetBrains)](continue.md) | Chat and editing inside your editor. |
| [opencode and Cline (Tool-Calling Agents)](opencode.md) | Agents that act on their own. They require a session started with `ai-session code --agent`. |
| [Claude Code](claude-code.md) | `ai-session claude` runs Claude Code against the session's model. |

Before you run an agent, read [Agent responsibilities and risks](agents.md). An agent
acts with your full cluster permissions and can read anything you can read, including
shared project directories. Its actions and the node time it uses are your
responsibility.

To run the tool on your laptop, first open the SSH tunnel described under
[Remote access from your laptop](#remote-access-from-your-laptop).

To check the gateway before you start a client, run this on the login node. It
exits 0 when the gateway is healthy. Replace `<GW_PORT>` with the port printed at
start:

```bash
curl -sf "http://127.0.0.1:<GW_PORT>/__gateway/health"
```

## Step 3: Stop the session

Run this on the login node as soon as you stop working:

```bash
ai-session stop
```

It counts the session's usage, releases the node, stops the gateway, and deletes the
access key. Its last output is a TOKEN USAGE box: the model and where it ran (for
example `4 x a100 GPU` or `cpu`), tokens in, out, and total, the number of requests,
the job id, and the path of the receipt file written under your state directory.
`ai-session receipt` prints the newest box again. No service unit figure is printed.
`ai-session stop` and `ai-session status` hold no node themselves.

Afterwards, `ai-session status` reports no session running and no access key set.

## Connection parameters

Every client uses the same four values. Once the session is up, one command loads
them into your shell:

```bash
eval "$(ai-session env)"
```

It sets `AISESSION_BASE_URL`, `AISESSION_API_KEY`, `AISESSION_MODEL`, and
`AISESSION_DEVICE` (`gpu` or `cpu`) for any client. For opencode it sets
`OPENCODE_CONFIG_CONTENT`, a complete configuration, so no `opencode.json` is
needed. For aider it sets `OPENAI_API_BASE`, `OPENAI_API_KEY`, and `AIDER_*`
settings. The same lines are written to `~/.ai-session/env` (mode 600). All of this
is defined in `bin/ai-session`.

**The command replaces any `OPENAI_API_KEY` you had in that shell with the session
key.** Run it again after each new session, because the key changes every time.
`ai-session connect` prints the literal values, ready to paste into any client.

| Parameter | Value |
|---|---|
| Base URL | `$AISESSION_BASE_URL` — `http://localhost:<GW_PORT>/v1`. The port is computed from your numeric user ID (`8400 + UID % 90`, set in `bin/ai-session`), so it differs per user. |
| API key | `$AISESSION_API_KEY` — the session access key (see below) |
| Model name | `qwen3.8_27B` (default), or `gemma4_31B` / `qwen2.5_72B` / `qwen3_4b`, or `qwen2.5_0.5B` on a CPU session; must equal the model you started |
| Context window | 32768 tokens for coding sessions (8192 for chat sessions) |

The model name is the name the session answers to. aider and Continue put `openai/`
in front of it to select the OpenAI request format, for example
`openai/qwen3.8_27B`.

### The session access key

Each session creates a random access key, and every request must carry it. A request
without the key is refused with HTTP 401 (set in `ai-session/gateway.py`). Use the
key as the API key in every client.

The READY box and `ai-session connect` print the key, and `ai-session status` shows
its first six characters. It is saved, readable only by you, at
`<state-dir>/logs/gateway/session_key` (mode 600). `eval "$(ai-session env)"` loads
it as `AISESSION_API_KEY`; aider and `ai-session claude` load it themselves.

The gateway listens only on `127.0.0.1` and requires the key, so nobody else on the
shared login node can use your session by accident. To share it on purpose, give a
labmate the key. They open their own tunnel to your `GW_PORT` and set the key as the
API key in their client. All of their usage is recorded under you: there is one key
per session and no split by person.

`ai-session stop` deletes the key file, so the key stops working when the session
ends. The next session creates a new one. One exception: a gateway that RCC staff
start by hand with no key configured accepts any non-empty string.

## Remote access from your laptop

The gateway listens on `127.0.0.1:<GW_PORT>` on the login node where you started the
session, so a client on your laptop reaches it through an SSH tunnel. Run this on
your local machine and leave it running:

```bash
ssh -N -L <GW_PORT>:localhost:<GW_PORT> <cnetid>@<login-node>.rcc.uchicago.edu
```

- Replace `<GW_PORT>` with the port printed at start (both occurrences).
- Replace `<cnetid>` with your CNetID.
- Replace `<login-node>` with the login node named in the start output. The tunnel
  must target that node, not any other.

The READY box prints this command with the node filled in and with `-f` added, which
sends the tunnel to the background once it connects. Open the tunnel only after the
READY box appears or `ai-session status` reports `READY`. Then copy the client
settings from `ai-session connect`. The client on your laptop uses
`http://localhost:<GW_PORT>/v1` as its base URL.

If your network cannot reach the named login node directly, go through the general
login address instead. This asks you to authenticate twice:

```bash
ssh -N -L <GW_PORT>:localhost:<GW_PORT> -J <cnetid>@midway3.rcc.uchicago.edu <cnetid>@<login-node>
```

A client that runs on the login node needs no tunnel and uses the same `localhost`
URL. [Getting Started](../getting-started.md) explains what an SSH tunnel is and how
to debug one.

## Choosing a model

`ai-session code` runs `qwen3.8_27B` (Qwen3.8-27B) unless you pass `--model`. Three
other models are available:

| Command | When to use it |
|---|---|
| `ai-session code --model gemma4_31B` | The second coding model and the cheapest capable one. See [Choosing between the two coding models](#choosing-between-the-two-coding-models). |
| `ai-session code --model qwen3_4b` | The small model, for debugging, quick questions, or simple edits. It holds one GPU at a floor of 1.0 service units per hour. It is the cheapest choice for `--agent` clients and Model Context Protocol tool servers (see [opencode and Cline](opencode.md) and [Agent responsibilities](agents.md)). |
| `ai-session code --model qwen2.5_72B` | The general 72B model, for mixed code and prose, or when you specifically want the larger general model. It is also the model behind the web chat page. |

The service picks the right GPU configuration for each model.

| Model key | Parameters | GPUs it runs on | Prompt reading (tokens per second) | Reply writing (tokens per second) | Reservation floor (service units per hour) |
|---|---|---:|---:|---:|---:|
| `qwen3_4b` (cheapest; debugging, simple edits, tool calling) | 4B | 1 x A100-80GB | 22167 | 5114 | 1.0 |
| `qwen3.8_27B` (default; thinking model, accepts images) | 27.8B | 2 x A100 | — | — | 2.0 |
| `gemma4_31B` (alternative; thinking off by default) | 30.7B | 2 x A40 | 2301 | 349 | 1.0 |
| `gemma4_31B` (on A100 40GB, slower and more expensive, see below) | 30.7B | 2 x A100 | 3337 | 336 | 2.0 |
| `qwen2.5_72B` | 72B | 4 x A100-80GB | 2914 | 1191 | 4.0 |

The speeds are the measured rates in `billing/rate_table.json`. Each is a total
across 64 simultaneous requests, over three request mixes: long prompts, long
replies, and balanced. They set the charge per token. They are not the speed one
person sees, which is given under
[Context window and prompt sizing](#context-window-and-prompt-sizing).

The reservation floor is the minimum charge for a session: the weight of the GPU
type, times the number of GPUs, times the hours held (weights set in
`billing/billing_policy.yaml`). A session is charged the larger of its token work and
this floor. On a GPU type with no measured rate for the model, a session is charged
the floor only. [Billing and Service Units](../billing.md) has the full rate table
and formula, and covers this case. RCC staff handle other serving settings; ask them, or see the staff
guide in the repository.

!!! warning "Each of these reserves GPUs until you stop the session"
    The session holds its GPUs from the moment it starts, busy or idle. Stop with
    `ai-session stop`.

### Choosing between the two coding models

Both models carry the Apache-2.0 licence, call tools, and accept images. They differ
in how they spend your GPU time.

| | `qwen3.8_27B` (default) | `gemma4_31B` |
|---|---|---|
| Size | 27.8B, 51.8 GiB | 30.7B, 58.3 GiB |
| Thinking before answering | on by default (`reasoning_effort` low/medium/xhigh) | off by default, on request |
| Runs on | A100, H100 | A40, A100 |
| Cheapest floor | 2.0 service units per hour (2 × A100) | 1.0 service units per hour (2 × A40) |
| Our coding benchmark | 50.0% | 66.7% |

Start with `qwen3.8_27B`. It reasons before it answers, which suits hard problems.

Choose `gemma4_31B` when you want cheaper, faster replies. It scored higher on our
coding benchmark, and on A40 cards it is the least expensive capable coding model
here.

!!! warning "The two benchmark figures are not like-for-like"
    Both models answered the same fixed set of 60 problems under the same settings,
    with thinking turned off. That is Gemma's default but not Qwen's, which
    defaults to `reasoning_effort: xhigh`. So 50.0% is a lower bound for
    `qwen3.8_27B`, and the 16.7-point gap favours Gemma. Read the two numbers
    together with this caveat wherever they appear. Source: `CHANGELOG.md`, entries
    of 2026-08-19 and 2026-08-20 (Gemma: jobs 53546905 and 53554776, scored in job
    53554777; Qwen: job 53496745).

!!! tip "For `gemma4_31B`, prefer A40 over A100 — it is faster *and* cheaper"
    This is the reverse of the usual ordering. Measured with the model split across
    two GPUs (A40 in job 53710675, A100 in job 53707470, recorded in `CHANGELOG.md`
    and `billing/rate_table.json`):

    | | 2 × A40 | 2 × A100 40GB |
    |---|---|---|
    | Reply writing | 349 tokens per second | 336 tokens per second |
    | Memory left for requests in progress | 9.17 GiB (51,325 tokens) | 4.71 GiB (26,342 tokens) |
    | Cost per 1k output tokens | 0.000797 service units | 0.001652 service units |
    | Reservation floor | 1.0 service units per hour | 2.0 service units per hour |

    An A40 card has 46 GiB of memory and this A100 has 40 GiB. The model needs
    30.4 GiB per GPU, so the A40 has about twice the memory left over. It can
    therefore work on more requests at once, which more than makes up for its
    slower chip. The A40 also carries half the GPU-type charge. Together these make
    the A40 2.1× cheaper per token. Pass `CONSTRAINT=a40` to require it.

```bash
ai-session code --model gemma4_31B
```

Gemma thinks only if you ask it to, per request:

```json
{"chat_template_kwargs": {"enable_thinking": true}}
```

**Thinking costs 5–12× the tokens and 5–12× the wall time**, with no improvement on
the two problems we tried (measured in job 53587542, recorded in `CHANGELOG.md`).
Because a session is charged for the time it holds its GPUs, that is a 5–12×
increase in cost. Leave thinking off unless a problem needs it.

!!! note "`qwen3.8_27B`: floor billing, and a word about thinking"
    The default model has a measured rate on H100 but not on A100, where it runs by
    default (`billing/rate_table.json` has no A100 row for it). Until that rate is
    measured, its sessions are charged the reservation floor for the GPUs held,
    2.0 service units per hour, with no charge per token. Budget by the clock, not
    by tokens.

    This model thinks by default at `reasoning_effort: xhigh`. That can produce many
    reasoning tokens and hold the GPUs longer than you expect. Pass `low` or
    `medium` for routine edits and keep `xhigh` for hard problems.

## CPU sessions

`--cpu` runs a session on a node with no GPU. It runs one model only, the
0.5-billion-parameter `qwen2.5_0.5B` (Qwen2.5-0.5B-Instruct). Any other `--model`
is refused, and so is `--lora`. Name a partition without GPUs (`amd` or `caslake`)
with `--partition` the first time. It is remembered in `~/.ai-session/config`
separately from your GPU partition.

```bash
ai-session code --cpu --partition amd            # for aider
ai-session code --cpu --agent --partition amd    # for opencode or Claude Code
```

Measured on `amd` (16 cores, vLLM 0.26.0 CPU build), the model is ready about 2 to
3 minutes after the job starts. Clients connect exactly as on a GPU session.

Use a CPU session to try the service and to check that a client is set up correctly,
not for coding work. A 0.5B model produces poor edits and cannot use tools reliably.
opencode and Claude Code therefore run on a CPU session with their tools turned off
(set in `bin/ai-session`). The tool descriptions make up most of their prompt, and a
CPU node reads prompts slowly:

| Client | Prompt with tools | Prompt without tools | Reply with tools | Reply without tools |
|---|---:|---:|---:|---:|
| opencode | 15,122 tokens | 2,006 tokens | about 2.5 min | 4 s |
| Claude Code | 15,000–24,000 tokens | 5,859 tokens | 229 s | 32 s |

A CPU session also holds its node until you stop it. `ai-session stop` prints the
same TOKEN USAGE box.

## Context window and prompt sizing

The context window is the most text, counted in tokens, that the model can hold at
once: your prompt plus its reply. Coding sessions provide 32768 tokens (set in
`ai-session/run_coding_agent.sh`), which every coding model offered supports. Chat
sessions default to 8192.

aider divides the window into 28000 input tokens and 4096 output tokens (set in
`ai-session/aider_model_metadata.json`), so that a prompt plus its reply cannot
exceed 32768. If the files you add exceed the input share, aider reports the prompt
as too long; see [Troubleshooting](../troubleshooting.md).

One person working alone on a two-GPU coding session sees roughly 15 to 30 tokens
per second, or tens of milliseconds per output token. The speeds in the model table
above are much higher because they add up 64 simultaneous requests.

## Build your own agent

Every session accepts the OpenAI chat request format, so you can write your own
agent in any framework that sends it: PydanticAI, LangGraph, smolagents, or the
OpenAI Agents SDK. Point the framework at `$AISESSION_BASE_URL`, pass
`$AISESSION_API_KEY` as the API key, and name the model the session runs.
[Build your own agent](agents.md#build-your-own-agent) walks through a runnable
PydanticAI example that ships with the service.

Every available model returns tool calls in the `tool_calls` field, so any of them
can drive such an agent. This was verified for `qwen3.8_27B` in job 53534097 and for
`gemma4_31B` in job 53544725, both noted in `ai-session/server.py`. Before you run
one, read [Agent responsibilities and risks](agents.md).
