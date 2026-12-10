# Getting Started: Browser Chat

This page takes you from a login-node shell to chatting with a model in your browser.
One command, `ai-session chat`, starts the model server on a compute node and, on the
login node, the gateway and the Open WebUI chat page; `ai-session stop` stops all
three. How the pieces fit together is on the [front page](index.md).

Only the model server holds cluster resources, from the moment it starts until you
stop it, whether or not you send requests. Stopping prints the tokens consumed; the
service unit policy is on [Billing and Service Units](billing.md).

For coding tools, see [Coding Sessions](coding/overview.md). In brief: start
`ai-session code`, then run plain `aider` ([aider](coding/aider.md)), or
`eval "$(ai-session env)"` followed by `opencode` ([opencode](coding/opencode.md)), or
`ai-session claude` ([Claude Code](coding/claude-code.md)). None needs a
configuration file.

## Quick start

| Step | Command | Run on |
|---|---|---|
| [0](#step-0-load-the-module) | `module load ai-session` | Login node |
| [1](#step-1-start-the-session) | `ai-session chat` (first run: add `--account <acct> --partition <part>`), then wait for the READY box | Login node |
| [2](#step-2-open-the-ssh-tunnel) | `ssh -N -f -L <UI_PORT>:localhost:<UI_PORT> <user>@<login-node>.rcc.uchicago.edu` | Local machine |
| [3](#step-3-chat-in-the-browser) | Browse `http://localhost:<UI_PORT>` | Local machine |
| [4](#step-4-check-status) | `ai-session status` | Login node |
| [5](#step-5-stop-and-read-the-token-usage) | `ai-session stop` | Login node |

## Prerequisites

1. An account with the Research Computing Center (RCC); no special group membership
   is required. You can
   [request an account here](https://rcc.uchicago.edu/accounts-allocations/request-account).
2. A Slurm account and a partition with graphics processors (GPUs), or a partition
   without them for a [trial without a GPU](#trying-the-service-without-a-gpu). You
   pass them once and they are remembered.
3. `tmux` or `screen` for the login-node commands. Otherwise a dropped SSH connection
   kills the gateway and the chat page.

Your ports are computed from your numeric user ID: the gateway port is
`8400 + UID % 90` and the chat page port is `3000 + UID % 90`
(`ai-session/run_browser_demo.sh`).

## Step 0: load the module

Once per shell, on the login node:

```bash
module load ai-session
```

## Step 1: start the session

The first time, name your Slurm account and GPU partition. Run this on the login
node, inside `tmux` or `screen`:

```bash
ai-session chat --account <your-account> --partition <your-partition>
```

The two values are saved to `~/.ai-session/config`. After that, `ai-session chat` (or
`code`, or `fast`) needs no flags; pass either one again to change it. Without a saved account and partition, the command
stops before reserving anything and tells you what to set.

!!! warning "A running session holds its node whether or not you send requests"
    The `chat` preset holds four A100 GPUs until you run `ai-session stop` or the
    `--time` limit ends it. **Always stop the session when you finish.** For casual
    use, `ai-session fast` serves a small model on one GPU.

The command starts the model server and waits until the model answers, which takes a
few minutes. It then starts the gateway on `127.0.0.1:<GW_PORT>` and Open WebUI on
`127.0.0.1:<UI_PORT>` (roughly 30 to 60 seconds), and prints the SSH tunnel command,
the address to browse, and the session access key.

| Option | Default | Meaning |
|---|---|---|
| `--account NAME` | none, required once | Your Slurm account. |
| `--partition NAME` | none, required once | The GPU partition to run in. |
| `--time HH:MM:SS` | `02:00:00` | Time limit; the session ends then even if you forget to stop it. |
| `--model KEY` | preset's model | Serve a different model, e.g. `qwen3.8_27B`, `gemma4_31B`, or `qwen3_4b`; see [Command Reference](reference.md#models). |
| `--agent` | off | Let the model call the opt-in [reference tools](#web-search-and-reference-tools-opt-in) itself. |
| `--lora NAME=PATH` | none | Also serve your own adapter; see [Your Own Fine-Tuned Model](lora.md). |
| `--cpu` | off | Run [without a GPU](#trying-the-service-without-a-gpu). |

The presets (`bin/ai-session`):

| Command | Model | Resources held |
|---|---|---|
| `ai-session chat` | Qwen2.5 72B Instruct | 4 x A100-80GB |
| `ai-session fast` | Qwen3 4B | 1 x A100 |
| `ai-session chat --cpu` | Qwen2.5 0.5B Instruct | one CPU node, no GPU |

No cost estimate is printed before the job is submitted.

### What you see while it starts

A banner beginning `vLLM is starting -- PLEASE WAIT. The web page is NOT ready yet.`
appears, followed by progress lines with the elapsed time, for example
`[1:40] compiling and warming up the model ...`. The command is not stuck; the stages
are listed under
[The terminal seems stuck](troubleshooting.md#the-terminal-seems-stuck-after-submitted-jobid).
For a chat session, the line "The model is loaded, but the web page is still NOT
ready" means Open WebUI is still starting. The command ends with a READY block with
your port, user, login node, and model filled in:

```
================ READY -- chat in your browser ================

  SESSION ACCESS KEY:  <32-hex-character key>

  ssh -N -f -L <UI_PORT>:localhost:<UI_PORT> <user>@<login-node>.rcc.uchicago.edu

then browse:   http://localhost:<UI_PORT>      (pick model '<model>')
==============================================================
```

Do not open the tunnel before it appears. If it does not appear, see
[Troubleshooting](troubleshooting.md). `ai-session connect` shows these settings
again.

## Step 2: open the SSH tunnel

The chat page listens on `127.0.0.1` of the login node, so your browser reaches it
through an SSH tunnel, which forwards a port on your machine to that port on the
login node. After the READY block has appeared, run the tunnel command it printed on
your local machine. Its general form is:

```bash
ssh -N -f -L <UI_PORT>:localhost:<UI_PORT> <user>@<login-node>.rcc.uchicago.edu
```

`<user>` is your CNetID. `<login-node>` is the node where you started the session
(e.g. `midway3-login4`), not the `midway3.rcc.uchicago.edu` alias, which may put you
on a different login node. `-N` forwards ports without running a remote command and
`-f` puts the tunnel in the background. Stop it later with
`pkill -f "ssh -N -f -L <UI_PORT>"`.

A browser running on the login node itself (for example under a remote desktop)
needs no tunnel.

To check the tunnel, run this on your local machine; it should print `200`:

```bash
curl -s -o /dev/null -w '%{http_code}\n' http://localhost:<UI_PORT>
```

## Step 3: chat in the browser

Browse `http://localhost:<UI_PORT>` on your local machine. No login is required: the
chat page is reachable only through your own tunnel. Select the model you started in
the picker at the top of the chat pane and send a message.

Chat sessions accept up to 8192 tokens of conversation at a time, and coding sessions
32768 (`ai-session/launch_ai_session.sh`, `ai-session/run_coding_agent.sh`).

Your chat history, uploads, and settings persist between sessions in
`$HOME/.ai-session/openwebui-data`, which only you can read (mode 700).

## The session access key

Each session start creates a random access key, and the gateway refuses any request
without it (status 401). The READY block prints it, and it is saved at
`<state-dir>/logs/gateway/session_key` with mode 600. The Open WebUI started for you
already carries the key. `ai-session stop` deletes it; `ai-session status` shows only
its first six characters.

To share one session with a labmate, give them the key and have them:

1. Open their own SSH tunnel to your session's port (`ssh -N -f -L
   <GW_PORT>:localhost:<GW_PORT> <them>@<login-node>.rcc.uchicago.edu`).
2. Set the key as the OpenAI access key in their client (in Open WebUI,
   Settings > Connections > API Key; for aider or a script, `OPENAI_API_KEY`).

All of their usage is recorded under you; there is no per-person split.

## Step 4: check status

Run this on the login node at any time, from any terminal:

```bash
ai-session status
```

It prints one of:

```
session: STARTING -- compiling and warming up the model (1:40 elapsed).
session: READY -- open the tunnel now.
session: FAILED -- <reason>.
```

`READY` is followed by the tunnel command and address (for a coding session, by
`client settings: ai-session connect`), and `FAILED` by the path of the server log.
To check the gateway directly, see
[First checks](troubleshooting.md#first-checks).

## Step 5: stop and read the token usage

Run this on the login node as soon as you finish:

```bash
ai-session stop
```

It releases the node, stops the gateway and Open WebUI, and prints the token usage
last:

```
  TOKEN USAGE -- this session
    model  : <model> (<n> x <GPU type> GPU, or cpu)
    tokens : in=<in> out=<out> total=<total> (<requests> requests)
    session: <job id>
    receipt: <path to summary JSON>
```

The receipt is written under `~/.ai-session/state/logs/usage/`, and
`ai-session receipt` prints the newest one again. It also records the service units
computed for RCC staff, which are not printed; see
[Billing and Service Units](billing.md). To confirm the stop, run `ai-session status`
again.

## Web search and reference tools (opt-in)

By default, nothing you type in the browser chat leaves RCC. Starting the session
with `AISESSION_TOOLS=1` adds three tools that reach the internet:

```bash
AISESSION_TOOLS=1 ai-session chat
```

Each is a per-chat toggle inside Open WebUI:

1. Web search. Turn on the search toggle (globe icon) in a message. Open WebUI runs
   the search on the login node itself, so it works with any model. The default
   engine is DuckDuckGo, which needs no key (`ai-session/run_openwebui.sh`). For
   another provider, set `WEB_SEARCH_ENGINE` (e.g. `searxng`, `tavily`) and its key
   or address.
2. Page fetch. Paste a link in a message and the page is loaded and summarized, with
   any model.
3. Reference search. A paper search (arXiv, bioRxiv, medRxiv, PubMed, Semantic
   Scholar) appears under the message Tools menu. For the model to call it itself,
   start with a model that can and the `--agent` flag:
   `AISESSION_TOOLS=1 ai-session chat --model qwen3.8_27B --agent`. The 72B `chat`
   preset does not call tools reliably.

!!! warning "These tools send data outside RCC, which is why they are off by default"
    They send your query terms, and for page fetch the requested address, to the
    search engine, the fetched site, or the paper databases. The model still runs on
    the cluster and your prompts are not sent whole. **Use these tools only for
    non-sensitive queries.** Hosting your own SearXNG (`WEB_SEARCH_ENGINE=searxng`)
    or using only the paper databases reduces what is exposed.

## Trying the service without a GPU

To try the browser chat, or check that a coding client connects, without holding a
GPU, add `--cpu` and, the first time, name a CPU-only partition (`amd` or `caslake`):

```bash
ai-session chat --cpu --account <your-account> --partition amd
```

The partition is remembered as `CPU_PARTITION` in `~/.ai-session/config`, separately
from your GPU partition. The same flag works on `code` and `fast` (e.g.
`ai-session code --cpu --agent`).

A CPU session serves only Qwen2.5 0.5B Instruct (`qwen2.5_0.5B`); any other `--model`
is refused, and so is `--lora`. Measured on `amd` with 16 cores, it is ready about 2
to 3 minutes after the job starts and a short chat reply takes a few seconds.
opencode and Claude Code run with their tools turned off. Use it to try the service,
and a GPU session for real work. Details are in the
[Command Reference](reference.md#trying-the-service-without-a-gpu).

If a step fails, see [Troubleshooting](troubleshooting.md).
