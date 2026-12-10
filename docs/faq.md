# Frequently asked questions

These are the questions new users ask most often. For more depth, see
[Coding Sessions](coding/overview.md) and [Getting Started](getting-started.md) for
each tool, [Billing and Service Units](billing.md) for the accounting policy, and
[Troubleshooting](troubleshooting.md) for failures.

## Access and cost

### Who runs this, and how do I get help?

Research Computing Center (RCC) staff run the service. Open a ticket through the
standard RCC support channel and mention `ai-session`. Use it for access requests,
problems the [Troubleshooting](troubleshooting.md) page does not solve, and requests
that need staff: a new model, a larger fine-tuned adapter, or a longer time limit.

### How do I get access?

You need an RCC account, a Slurm account, and a partition with graphics processors
(GPUs) to run the job in. No special group membership is required. The Slurm account
and partition belong to you and your research group, so you supply them the first
time you start a session (`--account` and `--partition`), and they are remembered.
Then load the module and start a session as described in
[Getting Started](getting-started.md). There is no separate signup step.

### What will a session cost? What usage do I see?

Usage is reported to you as tokens. No estimate is printed before the job starts.
When you run `ai-session stop`, a TOKEN USAGE box shows the model, where it ran (for
example `2 x a100 GPU`, or `cpu`), the input, output, and total tokens, the number of
requests, the job id, and the receipt file path. `ai-session receipt` prints the
newest receipt again. Service units are still computed and recorded in the receipt
file and the RCC staff ledger, but they are not shown to you. The policy is in
[Billing and Service Units](billing.md).

### How do I use the cluster considerately?

Run `ai-session stop` the moment you stop working. An idle session still holds its
GPUs, or its node on a `--cpu` session, and no one else can use them until the session ends. Use the smallest
configuration that does the job. `ai-session fast` holds one GPU. For serious coding,
the configuration that holds the least is Gemma-4-31B on two A40 cards. To try the
service or test your tool setup, `--cpu` holds no GPU at all (see
[Getting Started](getting-started.md#trying-the-service-without-a-gpu)).

### Is my data private?

Your prompts and the model's replies stay on the cluster and are not sent to any
outside provider. Your browser-chat history is stored in a private directory in your
home folder that other users cannot read.

There are two caveats. First, a coding tool can report usage to its own maker,
separately from this service. The service turns that off where it sets the tool up,
but check the settings of any tool you install yourself. Second, if you start browser
chat with `AISESSION_TOOLS=1` (web search, web page fetch, and reference lookup,
described below), those tool requests send your search terms to services outside RCC.
They are off unless you set that flag.

## Connecting and sharing

### How do I connect from my laptop?

Open an SSH tunnel from your laptop to the login node your session is running on,
then point your tool at `http://localhost:<port>`. `ai-session connect` prints the
exact tunnel command with the right port and login node filled in. It is also shown in
[Getting Started](getting-started.md).

### Can my lab share one session?

Yes. The person who starts the session receives an access key. Share that key with
your labmates. Each of them opens their own SSH tunnel to the same login node and
enters the key where their tool asks for an API key. Anyone without the key is
refused. All usage is recorded under the person who started the session, so agree
within the group on who runs it.

### Which model should I use?

| Task | Model |
|---|---|
| Code | Qwen3.8-27B, the default |
| Code, cheaper and faster | Gemma-4-31B |
| Mixed prose and code, or the largest general model | Qwen2.5-72B |
| Quick or small tasks | Qwen3-4B |
| Trying the service on a `--cpu` session | Qwen2.5-0.5B, the only model served there |

The trade-off between the two coding models is set out on
[Coding Sessions](coding/overview.md#choosing-between-the-two-coding-models). For
math and multi-step planning, use a model that reasons before answering: Qwen3.8-27B
and the small Qwen3-4B both do. Both coding models accept images alongside text. The
rest accept text only.

Start small and scale up. Get your prompts or agent setup working against the small
model first: it loads faster, waits less for free GPUs, and holds one GPU. Then
switch to a larger model without changing anything on the client side. If you need
something larger, ask; new models are staged on request. For a rough comparison with
closed commercial models, see the
[capability frame of reference](reference.md#rough-capability-frame-of-reference).

### Can the browser chat search the web or find papers?

Yes, if you ask for it. Start browser chat with `AISESSION_TOOLS=1 ai-session chat`
to add three tools, which you enable per conversation in Open WebUI: web search, web
page fetch, and academic reference search (arXiv, bioRxiv, medRxiv, PubMed, Semantic
Scholar; set up in `ai-session/run_openwebui.sh`). All three work with any served
model, because the chat interface runs them. To have the model call the reference
tools itself, start a model with the `--agent` flag:
`AISESSION_TOOLS=1 ai-session chat --model qwen3.8_27B --agent`. These tools reach
outside RCC (see [Is my data private?](#is-my-data-private) and
[Getting Started](getting-started.md#web-search-and-reference-tools-opt-in)). They are
off by default.

## Coding agents, tool servers, and building agents

### Which coding tool should I use?

aider is the dependable default for editing files. It does not need the model to
call tools and needs no configuration: start `ai-session code` and run plain `aider`
(see [aider](coding/aider.md)).

opencode is supported for agents that call tools. It needs a session started with
`--agent`, and `eval "$(ai-session env)"` in your shell before you run `opencode`. No
`opencode.json` is needed (see [opencode and Cline](coding/opencode.md)).

Claude Code runs against the session with `ai-session claude` (see
[Claude Code](coding/claude-code.md)). Continue is the choice for working inside
VS Code or JetBrains.

### My agent said it made a change, but nothing happened. Why?

Almost always, the session was started without `--agent`. Such a session does not
accept tool calls, so the agent's tool request comes back as ordinary text and
nothing acts on it. Stop the session and restart it with `ai-session code --agent`.

The other cause is a leftover `AGENTS.md` tool-call workaround file in your
repository root, which earlier versions of these instructions asked for. Delete it.
See the [troubleshooting page](troubleshooting.md).

### How do I add an MCP tool to my agent?

A tool server gives an agent extra tools through the Model Context Protocol, which is
what `mcp` stands for in the commands. Add an `mcp` block to an `opencode.json` in
your working directory, not to your personal configuration. `ai-session mcp config`
prints a block for the two built-in tool servers, ready to paste (see
[MCP Servers](coding/mcp.md)).

Before you enable a tool server, read the
[agent responsibilities](coding/agents.md) page. A tool server runs with your full
cluster permissions. It can reach any file you can reach, including a labmate's files
in shared project directories.

### Can I build my own agent on these models?

Yes. Point any agent framework that uses the OpenAI request format at the session
address, and give it your session key as the API key. Examples are PydanticAI,
LangGraph, smolagents, and the OpenAI Agents SDK. Every served model produces tool
calls reliably (verified for `qwen3.8_27B` in job 53534097 and for `gemma4_31B` in
job 53544725, recorded in `ai-session/server.py`), so choose on capability and cost.

## Common problems

### Can I try the service without a GPU?

Yes. `ai-session chat --cpu --partition amd` (or `--partition caslake`) serves the
small Qwen2.5 0.5B model on a node without a GPU. That partition is remembered
separately from your GPU partition. Measured on `amd`, the model is ready about 2 to
3 minutes after the job starts, and a short chat reply returns in seconds. Only that
model is served, and `--lora` is refused. Use it to try the browser chat and to check
that aider, opencode, or Claude Code is connected, not for real coding work. See
[Command Reference](reference.md#trying-the-service-without-a-gpu).

### My session sits in the queue and never starts.

The GPUs you requested may be busy. A session waits for cards to free up, and the
start command gives up if it waits too long. While it waits, the terminal prints
`waiting for a compute node` with the elapsed time, and `ai-session status` reports
the same stage. Try a smaller model (`ai-session fast`), or try again later.

### My connection worked and then stopped.

If the login node was rebooted or your SSH session dropped, the gateway (the relay on
the login node that your tools connect to) can stop while the GPU session keeps
running. Check with `ai-session status`. If the gateway is gone but a model server is
still listed, run `ai-session stop` to release the GPUs, then start again.

### My home directory filled up.

Browser-chat history is stored in your home directory, which has a smaller quota than
project space. Clear old conversations in the chat interface, or remove old files
under `$HOME/.ai-session/`.

### I forgot to stop my session.

An unused session holds its GPUs until its time limit expires (`--time`, default two
hours), and the whole time held is recorded. Always run `ai-session stop` when you
finish. If you often forget, ask RCC staff whether the idle-session reaper
(`ai-session/idle_reaper.py`) is enabled. It warns about, then ends, sessions that
have gone quiet.
