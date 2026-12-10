# Getting Started: Browser Chat

This page takes you from a login-node shell to chatting with a model in your browser.
The model runs on the cluster, and the chat page is Open WebUI.

One command, `ai-session chat`, starts three things. The model server runs on a
compute node and accepts requests in the OpenAI request format, which most tools
understand. The gateway is a small relay on the login node. It gives your session the
same address every time and records the token counts of every request. Open WebUI is
the chat page, also on the login node. `ai-session stop` stops all three.

Only the model server holds cluster resources. It occupies its node from the moment it
starts until you run `ai-session stop`, whether or not you send requests. When you
stop, the session prints the tokens it consumed. Service units are recorded for
Research Computing Center (RCC) staff but are not shown to you; the policy is on
[Billing and Service Units](billing.md).

This page covers browser chat only. For coding tools (aider, Continue, opencode,
Claude Code), see [Coding Sessions](coding/overview.md). In brief: start `ai-session code`, then run
plain `aider` ([aider](coding/aider.md)), or `eval "$(ai-session env)"` followed by
`opencode` ([opencode](coding/opencode.md)), or `ai-session claude`
([Claude Code](coding/claude-code.md)). None of them needs a configuration file.

## Quick start

| Step | Description | Command | Run on |
|---|---|---|---|
| [0](#step-0-load-the-module) | Put `ai-session` on your `PATH` | `module load ai-session` | Login node |
| [1](#step-1-start-the-session) | Start the session and the chat page (first run: add `--account <acct> --partition <part>`); wait for the READY box | `ai-session chat` | Login node |
| [2](#step-2-open-the-ssh-tunnel) | Only after READY: forward the chat page's port to your machine | `ssh -N -f -L <UI_PORT>:localhost:<UI_PORT> <user>@<login-node>.rcc.uchicago.edu` | Local machine |
| [3](#step-3-chat-in-the-browser) | Chat | Browse `http://localhost:<UI_PORT>` | Local machine |
| [4](#step-4-check-status) | Check whether the session is starting, ready, or stopped | `ai-session status` | Login node |
| [5](#step-5-stop-and-read-the-token-usage) | Stop everything and print the tokens consumed | `ai-session stop` | Login node |

## Prerequisites

You need an RCC account; no special group membership is required. You can
[request an account here](https://rcc.uchicago.edu/accounts-allocations/request-account).

You also need a Slurm account and a partition with graphics processors (GPUs) to run
the job under, or a partition with only central processors (CPUs) for a
[trial without a GPU](#trying-the-service-without-a-gpu). These belong to you and your
principal investigator. You pass them once with `--account` and `--partition`, and
they are remembered (see [Step 1](#step-1-start-the-session)).

Run the login-node commands inside `tmux` or `screen`. Otherwise a dropped SSH
connection kills the gateway and the chat page that the start command leaves running.

Your chat history, session files, and usage logs are kept in a directory of your own.
Your ports are computed from your numeric user ID: the gateway port is
`8400 + UID % 90` and the chat page port is `3000 + UID % 90` (set in
`ai-session/run_browser_demo.sh`).

## Step 0: load the module

Once per shell, on the login node:

```bash
module load ai-session
```

This puts the `ai-session` command on your `PATH`.

## Step 1: start the session

The first time you start any session, name your Slurm account and GPU partition. Run
this on the login node, inside `tmux` or `screen`:

```bash
ai-session chat --account <your-account> --partition <your-partition>
```

The two values are saved to `~/.ai-session/config`. After that, `ai-session chat` (or
`code`, or `fast`) needs no flags; pass `--account` or `--partition` again only to
change them. Without a saved account and partition, the command stops before reserving
anything and tells you what to set.

!!! warning "A running session holds its node whether or not you send requests"
    From the moment the job starts, the `chat` preset holds four A100 GPUs until you
    run `ai-session stop` or the `--time` limit ends it. **Always stop the session
    when you finish.** For casual use, `ai-session fast` serves a small model on one
    GPU.

`ai-session chat` does four things, in order:

1. It starts the model server on a compute node and waits until the model answers.
   Loading takes a few minutes, and the command prints its progress (see
   [What you see while it starts](#what-you-see-while-it-starts)).
2. It starts the gateway on `127.0.0.1:<GW_PORT>` and waits for its health check
   address to return status 200.
3. It starts Open WebUI on `127.0.0.1:<UI_PORT>`. Expect roughly 30 to 60 seconds.
4. It prints the SSH tunnel command for the login node it ran on, the address to
   browse, and the session access key.

Options and their defaults:

| Option | Default | Meaning |
|---|---|---|
| `--account NAME` | none, required once | Your Slurm account. Required on the first run, then remembered in `~/.ai-session/config`. |
| `--partition NAME` | none, required once | The GPU partition to run in. Required on the first run, then remembered. |
| `--time HH:MM:SS` | `02:00:00` | Session time limit. The session ends after this even if you forget `ai-session stop`. |
| `--model KEY` | preset's model | Serve a different registered model (e.g. `qwen3.8_27B` or `gemma4_31B` for coding, `qwen3_4b` for the cheapest option). The matching GPU configuration is chosen for you. See [Command Reference](reference.md#models). |
| `--agent` | off | Let the model call the opt-in [reference tools](#web-search-and-reference-tools-opt-in) itself. Not needed for web search or page fetch. |
| `--lora NAME=PATH` | none | Also serve your own fine-tuned adapter; see [Your Own Fine-Tuned Model](lora.md). Repeatable. Not available with `--cpu`. |
| `--cpu` | off | Run on a CPU-only partition with the small Qwen2.5 0.5B model; see [Trying the service without a GPU](#trying-the-service-without-a-gpu). |

The presets, as defined in `bin/ai-session`:

| Command | Model | Resources held |
|---|---|---|
| `ai-session chat` | Qwen2.5 72B Instruct | 4 x A100-80GB |
| `ai-session fast` | Qwen3 4B | 1 x A100 |
| `ai-session chat --cpu` | Qwen2.5 0.5B Instruct | one CPU node, no GPU |

At start the command prints "usage is reported as the tokens this session consumes
(shown when you stop it)." There is no cost estimate before the job is submitted.

### What you see while it starts

Right after the job is submitted, the terminal prints a banner:

```
==================================================================
  vLLM is starting -- PLEASE WAIT. The web page is NOT ready yet.
  Do not open the SSH tunnel or the browser until you see the
  READY box with the tunnel command. Progress is shown below;
  from another terminal, `ai-session status` shows it too.
==================================================================
```

The command is not stuck; it is waiting for the model. Progress lines follow, each
with the elapsed time, for example `[1:40] compiling and warming up the model ...`.
The stages, in order, are: waiting for a compute node; loading the model weights;
compiling and warming up the model; starting the API server; finishing start-up.

Once the model is loaded, Open WebUI still has to start, and the terminal says "The
model is loaded, but the web page is still NOT ready -- please wait for the READY
box." If the model server stops while loading, start-up ends at once and prints the
path of the server log.

The command ends with a READY block, with your port, user, login node, and model
filled in. Do not open the tunnel before it appears. If it does not appear, see
[Troubleshooting](troubleshooting.md).

```
================ READY -- chat in your browser ================

  SESSION ACCESS KEY:  <32-hex-character key>

  The gateway now REQUIRES this key. The Open WebUI started here already uses it,
  so YOUR browser tab works out of the box. ...

On your LAPTOP, open the tunnel to THIS login node (<login-node>) -- one login, -f backgrounds it:

  ssh -N -f -L <UI_PORT>:localhost:<UI_PORT> <user>@<login-node>.rcc.uchicago.edu

then browse:   http://localhost:<UI_PORT>      (pick model '<model>')
==============================================================

`ai-session connect` shows these settings again; `ai-session stop` ends the session.
```

## Step 2: open the SSH tunnel

The chat page listens on `127.0.0.1` of the login node, so your browser cannot reach
it directly. An SSH tunnel forwards a port on your machine to that port on the login
node.

Open the tunnel only after the READY block has appeared or `ai-session status`
reports `READY`. Before that, nothing is listening on the port and the page does not
load. On your local machine, run the tunnel command that the READY block printed. It
is already filled in there; the general form is:

```bash
ssh -N -f -L <UI_PORT>:localhost:<UI_PORT> <user>@<login-node>.rcc.uchicago.edu
```

Replace `<UI_PORT>` with the port printed in the READY block, `<user>` with your
CNetID, and `<login-node>` with the login node where you started the session (e.g.
`midway3-login4`), which the READY block names.

`-N` forwards ports without running a remote command. `-f` puts the tunnel in the
background once it connects, so you can close the terminal. Stop it later by killing
the ssh process, e.g. `pkill -f "ssh -N -f -L <UI_PORT>"`.

Connect to the specific node the READY block names, not the
`midway3.rcc.uchicago.edu` alias. The alias may put you on a different login node from
the one running your chat page. The login nodes are directly reachable, so this is a
single connection with one login prompt. If your network cannot reach that node
directly, jump through the alias instead, which asks you to log in twice:
`ssh -N -f -L <UI_PORT>:localhost:<UI_PORT> -J <user>@midway3.rcc.uchicago.edu <user>@<login-node>`.

??? question "What is an SSH tunnel?"
    `ssh -L <port>:localhost:<port> ...` makes your local machine listen on
    `localhost:<port>` and relay every connection through the encrypted SSH
    session to `localhost:<port>` on the remote host. Your browser talks to a
    local port, and SSH carries the traffic to the login node where Open WebUI is
    listening. Nothing is exposed on a public interface at either end.

!!! note "Working on a login node? Skip the tunnel"
    A browser running on the login node itself (for example under a remote
    desktop) reaches `http://localhost:<UI_PORT>` directly.

To check the tunnel, run this on your local machine in a second terminal:

```bash
curl -s -o /dev/null -w '%{http_code}\n' http://localhost:<UI_PORT>
```

Expected output:

```
200
```

## Step 3: chat in the browser

Browse `http://localhost:<UI_PORT>` on your local machine. No account or login is
required: the chat page runs with authentication disabled and is reachable only
through your own tunnel. The model you started appears in the model picker at the top
of the chat pane. Select it and send a message; the reply should stream in.

Chat sessions accept up to 8192 tokens of conversation at a time, and coding sessions
32768 (the defaults in `ai-session/launch_ai_session.sh` and
`ai-session/run_coding_agent.sh`; see [Coding Sessions](coding/overview.md)).

Your chat history, uploads, and settings persist between sessions in
`$HOME/.ai-session/openwebui-data`. The directory is created with mode 700, so only
you can read it (set in `ai-session/run_openwebui.sh`). Because your session address
does not change, the same history is there the next time you start a session.

## The session access key

Each session start creates a random access key, and the gateway refuses any request
without it. The READY block prints the key. It is also saved at
`<state-dir>/logs/gateway/session_key` with mode 600, readable only by you (set in
`ai-session/run_browser_demo.sh`). The Open
WebUI started for you already carries the key, so your own browser tab needs no extra
step.

Several people may be on the same login node. The gateway therefore listens only on
`127.0.0.1` and accepts only requests that carry the key, so no one else on the node
can use your session by accident.

The key also lets you share one session with your lab. Give a labmate the key and
have them do two things:

1. Open their own SSH tunnel to your session's port (`ssh -N -f -L
   <GW_PORT>:localhost:<GW_PORT> <them>@<login-node>.rcc.uchicago.edu`).
2. Set the key as the OpenAI access key in their client (in Open WebUI,
   Settings > Connections > API Key; for aider or a script, `OPENAI_API_KEY`).

All of their usage is recorded under you. There is one key per session and no
per-person split. A request without the key is refused with status 401 (set in
`ai-session/gateway.py`).

`ai-session stop` deletes the key, so it stops working when you end the session. The
next start creates a new one. `ai-session status` shows only the first six
characters, to confirm a key is set without printing it.

## Step 4: check status

Run this on the login node at any time, from any terminal. It only reads state:

```bash
ai-session status
```

It reports whether the session is starting, ready, or failed, and whether an access
key is set. It prints one of:

```
session: STARTING -- compiling and warming up the model (1:40 elapsed).
  NOT ready yet: do not open the tunnel. Run `ai-session status` again in a minute.

session: READY -- open the tunnel now.
  on your laptop:  ssh -N -f -L <UI_PORT>:localhost:<UI_PORT> <user>@<login-node>.rcc.uchicago.edu
  then browse:     http://localhost:<UI_PORT>

session: FAILED -- <reason>.
  log: <path to the server log>
```

For a coding session, the `READY` line is followed by `client settings: ai-session
connect` instead of the tunnel command. Connection errors in a client while the
status is `STARTING` mean the model is still loading.

To check the gateway directly, query its health check address on the login node:

```bash
curl -sf http://127.0.0.1:<GW_PORT>/__gateway/health
```

Replace `<GW_PORT>` with your port. `ai-session status` prints it when a session is
running, and `ai-session connect` always prints it. A healthy reply is status 200
with the body `{"gateway": "ok", "backend_active": true}`; the value is `false` when
no session is connected to the gateway. This address answers without the access key,
so it reports only whether the gateway is alive and never the model server's internal
address (see `ai-session/gateway.py`).

## Step 5: stop and read the token usage

Run this on the login node as soon as you finish:

```bash
ai-session stop
```

`ai-session stop` collects the session's token counts, releases the node, and stops
the gateway and Open WebUI. It prints the token usage last, so it cannot scroll away:

```
  TOKEN USAGE -- this session
    model  : <model> (<n> x <GPU type> GPU, or cpu)
    tokens : in=<in> out=<out> total=<total> (<requests> requests)
    session: <job id>
    receipt: <path to summary JSON>
```

The same summary is written to a receipt file under
`~/.ai-session/state/logs/usage/`, and `ai-session receipt` prints the newest one
again. No service unit figure is printed. The receipt file also records the service
units computed for RCC staff; see [Billing and Service Units](billing.md).

To confirm, run `ai-session status` again. It should report no session running and no
access key set.

## Web search and reference tools (opt-in)

By default, nothing you type in the browser chat leaves RCC. You can give the chat
three tools that reach the internet by starting the session with `AISESSION_TOOLS=1`:

```bash
AISESSION_TOOLS=1 ai-session chat
```

Each tool is then a per-chat toggle inside Open WebUI:

1. Web search. Turn on the search toggle (globe icon) in a message. Open WebUI runs
   the search on the login node, fetches the top results, and gives them to the
   model. Open WebUI does this itself, so it works with any model, including the 72B
   `chat` preset. The default search engine is DuckDuckGo, which needs no key (set in
   `ai-session/run_openwebui.sh`). For another provider, set `WEB_SEARCH_ENGINE`
   (e.g. `searxng`, `tavily`) and its key or address.
2. Page fetch. Paste a link in a message and the page is loaded and summarized. This
   also works with any model.
3. Reference search. A paper search (arXiv, bioRxiv, medRxiv, PubMed, Semantic
   Scholar) appears under the message Tools menu. Open WebUI can run it with any
   model. For the model to call the tool itself, start the session with a model that
   can and the `--agent` flag: `AISESSION_TOOLS=1 ai-session chat --model qwen3.8_27B
   --agent`. The 72B `chat` preset does not call tools reliably.

!!! warning "These tools send data outside RCC, which is why they are off by default"
    Web search, page fetch, and reference lookups send your query terms, and for page
    fetch the requested address, to services outside RCC: the search engine, the
    fetched site, or the paper databases. The model still runs on the cluster and
    your prompts are not sent whole. **Use these tools only for non-sensitive
    queries.** Hosting your own SearXNG (`WEB_SEARCH_ENGINE=searxng`) or using only
    the paper databases reduces what is exposed. Without `AISESSION_TOOLS=1`, none of
    this is active.

## Trying the service without a GPU

You can try the browser chat, or check that a coding client is connected, without
waiting for or holding a GPU. Add `--cpu` and, the first time, name a CPU-only
partition (`amd` or `caslake`):

```bash
ai-session chat --cpu --account <your-account> --partition amd
```

The CPU partition is remembered as `CPU_PARTITION` in `~/.ai-session/config`,
separately from your GPU partition, so later runs need only `ai-session chat --cpu`.
The same flag works on `code` and `fast` (e.g. `ai-session code --cpu --agent`).

| Property | Value |
|---|---|
| Model | Qwen2.5 0.5B Instruct (`qwen2.5_0.5B`) only; any other `--model` is refused |
| `--lora` | Refused |
| Time to READY (measured on `amd`, 16 cores) | about 2 to 3 minutes after the job starts |
| Short browser-chat reply | a few seconds |

The startup banner, `ai-session status`, and the token usage at `ai-session stop`
behave as on a GPU session. On a CPU session, opencode and Claude Code run with their
tools turned off. Tool definitions make up most of their prompt, and the 0.5B model
cannot use tools reliably. Use the CPU mode to try the service and a GPU session for
real work. Details are in the
[Command Reference](reference.md#trying-the-service-without-a-gpu).

## Where each piece runs

| Piece | Runs on | Holds cluster resources |
|---|---|---|
| Model server | GPU node (or CPU node with `--cpu`) | Yes, until `ai-session stop` |
| Gateway | Login node | No |
| Open WebUI | Login node | No |
| `ai-session status` / `stop` | Login node | No |

If a step fails, see [Troubleshooting](troubleshooting.md). It covers a READY block
that never appears, a port already in use, a browser that cannot connect, and a model
missing from the picker.
