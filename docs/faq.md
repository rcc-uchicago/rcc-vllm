# Frequently asked questions

For more depth, see [Getting Started](getting-started.md) and
[Coding Sessions](coding/overview.md) for each tool,
[Billing and Service Units](billing.md) for the accounting policy, and
[Troubleshooting](troubleshooting.md) for failures.

## Access and cost

### Who runs this, and how do I get help?

Research Computing Center (RCC) staff run the service. Open a ticket through the
standard RCC support channel and mention `ai-session`: for access, for problems
[Troubleshooting](troubleshooting.md) does not solve, and for a new model, a larger
fine-tuned adapter, or a longer time limit.

### How do I get access?

You need an RCC account, a Slurm account, and a partition with graphics processors
(GPUs). There is no group membership or signup step. You supply `--account` and
`--partition` the first time you start a session, and they are remembered. Then
follow [Getting Started](getting-started.md).

### What will a session cost? What usage do I see?

`ai-session stop` prints the tokens the session consumed, and `ai-session receipt`
prints them again. No estimate is printed before the job starts, and service units
are recorded for RCC staff but not shown to you. The policy is in
[Billing and Service Units](billing.md).

### How do I use the cluster considerately?

Run `ai-session stop` the moment you stop working: an idle session still holds its
node. Use the smallest configuration that does the job. `ai-session fast` holds one
GPU, and for serious coding the configuration that holds the least is Gemma-4-31B on
two A40 cards. To test your tool setup,
[`--cpu`](getting-started.md#trying-the-service-without-a-gpu) holds no GPU at all.

### Is my data private?

Your prompts and the model's replies stay on the cluster, and your browser-chat
history is stored in a private directory in your home folder. There are two caveats:
a coding tool you install yourself may report usage to its own maker, and the opt-in
`AISESSION_TOOLS=1` web tools send your search terms outside RCC. See
[Data location](index.md#data-location).

## Connecting and sharing

### How do I connect from my laptop?

Open an SSH tunnel to the login node your session is running on, then point your
tool at `http://localhost:<port>`. `ai-session connect` prints the exact tunnel
command; [Getting Started](getting-started.md) walks through it.

### Can my lab share one session?

Yes. Share the session's access key with your labmates. Each opens their own SSH
tunnel to the same login node and enters the key where their tool asks for an API
key. All usage is recorded under the person who started the session.

### Which model should I use?

| Task | Model |
|---|---|
| Code | Qwen3.8-27B, the default |
| Code, cheaper and faster | Gemma-4-31B |
| Mixed prose and code, or the largest general model | Qwen2.5-72B |
| Quick or small tasks | Qwen3-4B |
| Trying the service on a `--cpu` session | Qwen2.5-0.5B, the only model served there |

The trade-off between the two coding models is on
[Coding Sessions](coding/overview.md#choosing-between-the-two-coding-models). For
math and multi-step planning, use a model that reasons before answering: Qwen3.8-27B
or Qwen3-4B. Both coding models accept images; the rest accept text only.

New models are staged on request. The full list is in the
[Command Reference](reference.md#models), with a
[rough comparison with closed commercial models](reference.md#rough-capability-frame-of-reference).

### Can the browser chat search the web or find papers?

Yes, if you ask for it. `AISESSION_TOOLS=1 ai-session chat` adds web search, web
page fetch, and academic reference search, which you enable per conversation. To
have the model call the reference tools itself, add `--agent`:
`AISESSION_TOOLS=1 ai-session chat --model qwen3.8_27B --agent`. These tools reach
outside RCC (see [Is my data private?](#is-my-data-private)). Details are in
[Getting Started](getting-started.md#web-search-and-reference-tools-opt-in).

## Coding agents, tool servers, and building agents

### Which coding tool should I use?

| Tool | Use it for | How to start |
|---|---|---|
| [aider](coding/aider.md) | Editing files; the dependable default | `ai-session code`, then `aider` |
| [opencode](coding/opencode.md) | Agents that call tools | `ai-session code --agent`, then `eval "$(ai-session env)"` and `opencode`; no `opencode.json` |
| [Claude Code](coding/claude-code.md) | Agents that call tools | `ai-session code --agent`, then `ai-session claude` |
| [Continue](coding/continue.md) | Working inside VS Code or JetBrains | `ai-session code` |

### My agent said it made a change, but nothing happened. Why?

Almost always, the session was started without `--agent`, so the tool request comes
back as ordinary text. Restart it with `ai-session code --agent`. The other cause is
a leftover `AGENTS.md` tool-call workaround file in your repository root, which
earlier versions of these instructions asked for. Delete it. See
[Tool calls fail silently](troubleshooting.md#tool-calls-fail-silently-in-opencode-or-cline).

### How do I add an MCP tool to my agent?

A tool server gives an agent extra tools through the Model Context Protocol (MCP).
Add an `mcp` block to an `opencode.json` in your working directory, not to your
personal configuration. `ai-session mcp config` prints a block for the two built-in
tool servers, ready to paste (see [Tool Servers for Coding Agents](coding/mcp.md)).

First read the [agent responsibilities](coding/agents.md) page: a tool server runs
with your full cluster permissions, including access to labmates' files in shared
project directories.

### Can I build my own agent on these models?

Yes. Point any agent framework that uses the OpenAI request format (PydanticAI,
LangGraph, smolagents, the OpenAI Agents SDK) at the session address, with your
session key as the API key; see
[Scripted access](reference.md#scripted-access-with-curl-and-python). Both coding
models produce tool calls reliably (jobs 53534097 and 53544725).

## Common problems

### Can I try the service without a GPU?

Yes. `ai-session chat --cpu --partition amd` (or `--partition caslake`) serves the
small Qwen2.5 0.5B model, ready about 2 to 3 minutes after the job starts. Use it to
try the browser chat and check that a coding tool connects, not for real work. See
[Command Reference](reference.md#trying-the-service-without-a-gpu).

### My session sits in the queue and never starts.

While `ai-session status` reports `waiting for a compute node`, the GPUs you
requested are busy and the session holds nothing. Try a smaller model
(`ai-session fast`), or try again later. See
[The terminal seems stuck](troubleshooting.md#the-terminal-seems-stuck-after-submitted-jobid).

### My connection worked and then stopped.

The gateway on the login node probably stopped while the GPU session kept running.
Run `ai-session stop` to release the GPUs, then start again; see
[Connection refused after working for a while](troubleshooting.md#connection-refused-after-working-for-a-while).

### My home directory filled up.

Browser-chat history and session state are stored under `$HOME/.ai-session/`. Clear
old conversations in the chat interface, remove old files there, or point
`AISESSION_STATE_DIR` at a scratch path.

### I forgot to stop my session.

An unused session holds its GPUs until its time limit expires (`--time`, default two
hours), and the whole time held is recorded. If you often forget, ask RCC staff
whether the idle-session reaper (`ai-session/idle_reaper.py`) is enabled. It warns
about, then ends, sessions that have gone quiet.
