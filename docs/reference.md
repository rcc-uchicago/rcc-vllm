# Command Reference

This page lists the `ai-session` command and its arguments in one place. The two
walk-throughs are [Getting Started](getting-started.md) for browser chat and
[Coding Sessions](coding/overview.md) for coding tools.

Run every command on this page **on the login node**. A session serves one model on
the cluster's graphics processors (GPUs). A small relay on the login node, called the
gateway, forwards your requests to wherever the current session is running, so your
tools keep one address. When you stop a session, `ai-session stop` reports the tokens
it consumed. How Research Computing Center (RCC) staff account for sessions is on
[Billing and Service Units](billing.md).

## Setup

Once per shell:

```bash
module load ai-session
```

This puts `ai-session` on your PATH and sets `AISESSION_HOME` to the shared install.

## Command summary

| Task | Command | Holds |
|---|---|---|
| Start a general chat session in the browser | `ai-session chat` | 4 GPUs (`qwen2.5_72B`) until stopped |
| Start a coding session (aider, Continue, opencode, Claude Code) | `ai-session code` | 2 GPUs (`qwen3.8_27B`) until stopped |
| Start a small chat session | `ai-session fast` | 1 GPU (`qwen3_4b`) until stopped |
| Any of the three on a node without a GPU | add `--cpu` | one node (`qwen2.5_0.5B`) until stopped |
| Is the session ready, loading, or stopped? | `ai-session status` | nothing |
| Print the address, key, and per-tool commands | `ai-session connect` | nothing |
| Load those settings into this shell | `eval "$(ai-session env)"` | nothing |
| Run Claude Code against the session's model | `ai-session claude` | nothing |
| List the model presets | `ai-session models` | nothing |
| Print the newest token-usage receipt again | `ai-session receipt` | nothing |
| Print the tool-server configuration block for agents | `ai-session mcp config` | nothing |
| Run a built-in tool server (agents call this) | `ai-session mcp run jobs` / `ai-session mcp run usage` | nothing |
| Stop the session, free the node, print the tokens consumed | `ai-session stop` | releases the node |

The start commands (`chat`, `code`, `fast`) accept these arguments:

| Option | Default | Purpose |
|---|---|---|
| `--account NAME` | none, required once | Your Slurm account. Required on the first session, then remembered in `~/.ai-session/config`. There is no default because each research group has its own account. |
| `--partition NAME` | none, required once | The GPU partition to run in. Required on the first session, then remembered. |
| `--time HH:MM:SS` | `02:00:00` | Session time limit. The session ends when it expires even if you forget `ai-session stop`, which caps how long a forgotten session holds its node. |
| `--model KEY` | the preset's model | Serve a different model from the [table below](#models). The GPU configuration is chosen for you. |
| `--agent` | off | Let the model call tools. Required by [opencode and Cline](coding/opencode.md), not by aider or Continue. On `chat` it lets the model call the opt-in [reference tools](getting-started.md#web-search-and-reference-tools-opt-in) itself. |
| `--lora NAME=PATH` | none | Also serve your own fine-tuned adapter under the name `NAME`. Repeatable. Checked before anything is reserved. See [Your Own Fine-Tuned Model](lora.md). |
| `--cpu` | off | Run on a partition without GPUs; no GPU is reserved. Serves `qwen2.5_0.5B` only; any other `--model` is refused, and so is `--lora`. Give the partition with `--partition` (`amd` or `caslake`); it is remembered separately from your GPU partition. See [Trying the service without a GPU](#trying-the-service-without-a-gpu). |

!!! warning "A running session holds its node whether or not you send requests"
    Every start command reserves its GPUs (or, with `--cpu`, its node) and holds them,
    busy or idle, until you run `ai-session stop` or `--time` expires. No one else can
    use them meanwhile.

## Start-up progress and `ai-session status`

A start command waits on the login node until the session is usable, which takes a
few minutes. While it waits, `chat` and `fast` print this banner:

```text
vLLM is starting -- PLEASE WAIT. The web page is NOT ready yet. Do not open the SSH
tunnel or the browser until you see the READY box with the tunnel command.
```

For `code`, the banner says the session is not ready and tells you not to start
opencode or aider, or open an SSH tunnel, until the READY box with the connection
settings appears. Below the banner, each stage prints one progress line with the
elapsed time, for example `[1:40] compiling and warming up the model ...`. The stages,
in order:

1. waiting for a compute node
2. loading the model weights
3. compiling and warming up the model
4. starting the API server
5. finishing start-up

For `chat`, once the model is loaded the terminal adds "The model is loaded, but the
web page is still NOT ready -- please wait for the READY box." while the browser
interface starts. If the model server exits while loading, start-up stops at once and
prints the path to its log, without waiting for the time-out.

`ai-session status` tells you whether the session is ready. It works from any shell
on the same login node and prints one of three states:

| Output | Meaning |
|---|---|
| `session: STARTING -- <stage> (m:ss elapsed).` followed by `NOT ready yet: do not open the tunnel.` | Still starting. Run `ai-session status` again in a minute. |
| `session: READY -- open the tunnel now.` | Usable. For `chat` it also prints the exact `ssh -N -f -L ...` command and the browser address. For `code` it points to `ai-session connect` for the connection settings. |
| `session: FAILED -- <reason>.` followed by `log: <path>` | Start-up failed. The path is the model server's log. See [Troubleshooting](troubleshooting.md). |

When no start-up is in progress, it reports what the gateway sees (for example
`session: none running`), the first six characters of the access key, and your
session jobs in the queue.

## Where session state lives

The models, coding tools, and serving software are shared and read-only. Everything a
session writes goes to a directory of your own.

- `AISESSION_STATE_DIR` is that directory, `~/.ai-session/state` by default, so a
  session needs no write access to the shared install. It holds
  session records, the gateway's pointer to the current session, per-request usage
  records, token-usage receipts, and server logs. Set it to a scratch path if your
  home quota is tight.
- `~/.ai-session/env` (mode 600) holds the current session's connection settings. The
  start commands write it, and `ai-session env` and `ai-session connect` refresh it.
  Its contents are the variables listed under
  [Client settings](#client-settings-ai-session-env).
- Token-usage receipts are written as
  `~/.ai-session/state/logs/usage/<user>_<jobid>_<timestamp>_summary.json`, or under
  `AISESSION_STATE_DIR` if you moved it.
- Default ports are derived from your numeric user ID so that two users on one login
  node do not collide. The gateway listens on `GW_PORT = 8400 + UID % 90` and the
  browser interface on `3000 + UID % 90` (set in `bin/ai-session` and
  `ai-session/run_browser_demo.sh`). Print yours with
  `echo $((8400 + $(id -u) % 90)) $((3000 + $(id -u) % 90))`.

## Trying the service without a GPU

`--cpu` starts the same session on a node without a GPU, serving the small Qwen2.5
0.5B Instruct model. You get the same gateway, access key, browser chat, and
`ai-session connect` settings. Use it to try the browser chat, or to check that
opencode, aider, or Claude Code is connected, before you start a GPU session.
`ai-session stop` reports input tokens, output tokens, and the number of requests, as
it does for a GPU session.

The partition must be `amd` or `caslake`. Give it with `--partition` the first time.
It is remembered as `CPU_PARTITION` in `~/.ai-session/config`, separately from your
GPU partition. Any `--model` other than `qwen2.5_0.5B` is refused, and so is `--lora`.

1. Start a browser chat on the `amd` partition (the first time, also give `--account`):

        ai-session chat --cpu --account <acct> --partition amd

2. Or start a coding session (`--agent` is needed for opencode and Claude Code), then
   in the same shell load the settings and run a tool:

        ai-session code --cpu --agent --partition amd
        eval "$(ai-session env)"
        opencode            # first: module load opencode
        aider
        ai-session claude

3. Stop it as usual with `ai-session stop`.

!!! note "On a `--cpu` session, opencode and Claude Code run without tools"
    Their tool definitions make up most of their prompt, and reading a long prompt
    takes minutes without a GPU. On a `--cpu` session, `ai-session env` gives opencode
    a configuration with tools turned off, and `ai-session claude` starts Claude Code
    with tools turned off. The 0.5B model cannot use tools reliably in any case.

These timings were measured on `amd` with 16 cores and the vLLM 0.26.0 build for
processors without a GPU, on 2026-10-01:

| Tool | Prompt per request | Reply time |
|---|---:|---:|
| Browser chat, short question | short | seconds |
| opencode, tools on | 15,122 tokens | about 2.5 min |
| opencode, tools off (what `--cpu` uses) | 2,006 tokens | 4 s |
| Claude Code, tools on | 15,000-24,000 tokens | 229 s |
| Claude Code, tools off (what `--cpu` uses) | 5,859 tokens | 32 s |

The model is ready about 2-3 minutes after the job starts. It answers simple prompts
but does no useful coding work.

## Models

`--model` takes one of these keys. The license terms are on
[Model licenses](licenses.md); no model requires a per-user acknowledgment.

| Key | Model | Available | License |
|---|---|---|---|
| `qwen2.5_72B` | Qwen2.5-72B-Instruct | Yes (`chat` preset) | Qwen (Tongyi) community license |
| `qwen3.8_27B` | Qwen3.8-27B | Yes (`code` preset, default). Thinks before answering, with `reasoning_effort` low/medium/xhigh. Accepts images. Runs on two A100 cards; H100 also works, with `CONSTRAINT=H100` | Apache-2.0 |
| `gemma4_31B` | Gemma-4-31B-it | Yes (`code --model gemma4_31B`). Second coding option. Thinking is off unless you ask for it. Accepts images. Runs on two A40 or A100 cards | Apache-2.0 |
| `qwen3_4b` | Qwen3-4B | Yes (`fast` preset; also `code --model qwen3_4b` for low-cost coding) | Apache-2.0 |
| `qwen3.5_122B` | Qwen3.5-122B-A10B (FP8) | **Requires H100 or H200.** See [Which GPUs each model needs](#which-gpus-each-model-needs). Tested on two cards of either kind (jobs 53538328 and 53069683), but not offered until its billing rate is measured | Apache-2.0 |
| `qwen2.5_0.5B` | Qwen2.5-0.5B-Instruct | Yes; the only model `--cpu` serves. Answers are basic. Use it to try the service and connect tools, not for real work | Apache-2.0 |

### The coding models

`qwen3.8_27B` (Qwen3.8-27B) is the default for `ai-session code`. We tested it on a
fixed set of 60 LiveCodeBench problems and it solved 50.0% on the first attempt
(score job 53531932, recorded in `CHANGELOG.md`). It was the best of six candidates
run through the same test. It also beat the much larger `qwen3.5_122B` (45.0%) at
under half the size, though with 60 problems a 5-point gap is within the noise. It
thinks before answering, and you set how much per request with `reasoning_effort`:
`low`, `medium`, or `xhigh`, which is its default. It accepts images and video
alongside text (model card, `<models>/Qwen3.8-27B/README.md`, where `<models>` is
`$AISESSION_HOME/models`). The launcher (`ai-session/launch_ai_session.sh`) selects vLLM 0.26.0
and the `qwen3_coder` tool-call parser for it automatically; tool calling with that
parser was verified in job 53534097.

It runs on A100 by default, split across two cards. Measured on 80 GB A100 cards in
job 53540552 (recorded in `bin/ai-session`), each card holds 25.7 GiB of weights,
which leaves 44 GiB for the key-value cache, the memory that holds conversations in
progress. That is room for over a million tokens.
A100 is the default, although H100 is faster, because H100 nodes on this cluster
belong to individual research groups and most users could not start a session on
them. Pass `CONSTRAINT=H100` if you have access to H100 nodes and want them.

Two caveats apply to this model.

1. Its measured billing rate is for H100 only (`billing/rate_table.json`). An A100
   session is therefore billed the reservation floor, the charge for the GPU time
   held, with no per-token part, until an A100 rate is measured. The A100 floor is
   half the H100 floor, so this is not a penalty.
2. The 50.0% was measured with thinking turned off, which is not how this model runs
   by default. Treat it as a lower bound.

`gemma4_31B` (Gemma-4-31B-it) is the second coding option, started with
`ai-session code --model gemma4_31B`. It solved 66.7% of the same 60 problems (score
job 53554777), accepts images, and is also split across two cards. Its thinking is
off by default and you turn it on per request. It runs on A40, where it is both
faster and half the price of the same model on A100 (rates in
`billing/rate_table.json`, measured in jobs 53710675 and 53707470, recorded in
`CHANGELOG.md`). The 66.7% and the 50.0% above are not like-for-like: both were measured with thinking off, which is Gemma's default but not
Qwen's. The full comparison is on
[Choosing between the two coding models](coding/overview.md#choosing-between-the-two-coding-models).
Gemma has measured rates for the a40 and a100 tiers on two cards. On any other tier it
is billed the reservation floor.

!!! warning "Delete any `AGENTS.md` tool-call workaround file you still have"
    Earlier versions of these instructions asked for an `AGENTS.md` file in your
    repository root that told the model to spell out `<tool_call>` tags character by
    character. Both coding models now produce tool calls on their own, so that file
    tells the model to hand-write a format that is not its own, which makes tool
    calling worse. Delete it. `AGENTS.md` remains fine for ordinary project
    instructions.

### Which GPUs each model needs

Most models here store their weights as 16-bit numbers (BF16) and run on any GPU the
cluster offers. The service picks a default for you. One model is different.

| Model key | Weights | Runs on | Default | Who can start it |
|---|---|---|---|---|
| `qwen3.8_27B` | BF16 | any bf16 GPU | 2 × A100 | anyone with GPU access |
| `qwen2.5_72B` | BF16 | any bf16 GPU | 4 × A100 | anyone with GPU access |
| `qwen3_4b` | BF16 | any bf16 GPU | 1 × A100 | anyone with GPU access |
| `gemma4_31B` | BF16 | any bf16 GPU | 2 × A40 or A100 | anyone with GPU access |
| `qwen3.5_122B` | **FP8** | **H100 or H200 only** | 2 × H100 or H200 | **only users with H100/H200 access** |

`qwen3.5_122B` stores its weights as 8-bit numbers (FP8), and only the H100 and H200
generation of cards can compute with them. A100 and A40 cards are an older
generation and cannot, however the model is split. This is a hardware limit, not a
setting. Starting it on A100 or A40 fails while the model loads.

On this cluster, H100 and H200 nodes belong to individual research groups. You can
start `qwen3.5_122B` only if your group owns such nodes and you submit under that
account and partition. If you are not sure whether you have that access, you almost
certainly do not, and `qwen3.8_27B` is the model you want. It scored higher on our
coding test anyway (50.0% against 45.0%).

Everything else runs on A100, which is available through the `beagle3` partition and
the open `gpu` partition. No special access is needed.

`qwen3.5_122B` has been tested on two cards of each kind. On two H200 cards each holds
58.24 GiB of weights and 62.89 GiB of key-value cache (job 53069683). On two H100 NVL
cards the weights are the same and the cache is 20.85 GiB, just over a million tokens
(job 53538328). Both are recorded in `bin/ai-session`. It is not offered because it has no measured billing rate.

### Rough capability frame of reference

These comparisons are approximate. They come from public 2026 leaderboards and
third-party comparisons, not from a controlled test on this hardware, and capability
differs by task. Use them to pick a model, not as a claim that two models are equal.

| Served / staged model | Rough closed-model equivalent | Basis (approximate) |
|---|---|---|
| `qwen3_4b` | GPT-4o-mini class (light tasks) | 4B thinking model; strong on math for its size |
| `qwen3.8_27B` *(coding default)* | among the best 2026 open models of its size | 50.0% solved on the first attempt on our 60 LiveCodeBench problems, measured with thinking off and so a lower bound. The publisher reports SWE-bench Pro 61.7 and Terminal-Bench 2.1 73.0, above the much larger Qwen3.7-Plus on both (model card, `<models>/Qwen3.8-27B/README.md`). Those figures are self-reported and no independent coding evaluation exists yet. |
| `gemma4_31B` *(second coding option)* | among the best 2026 open models of its size | 66.7% solved on the first attempt on the same 60 problems, measured with thinking off. That is this model's default but not Qwen's, so the two figures are not like-for-like |
| `qwen2.5_72B` | GPT-4-turbo / GPT-4o-mini (general) | strong 2024 general model, a generation behind the best 2026 models |
| `qwen3.5_122B` *(tested; not yet offered)* | ≈ Claude Sonnet 4.5 / GPT-5-mini tier | accepts images; scores higher than GPT-5-mini on the BFCL-V4 tool-use benchmark (72.2 vs 55.5, model card, `<models>/Qwen3.5-122B-A10B-FP8/README.md`), lower than Claude Opus |

The closed models above score
higher on most tasks. These models run entirely on RCC hardware, so no data leaves
the cluster, and usage is accounted in service units instead of paid per token.

To serve a model you fine-tuned yourself alongside its base model, add
`--lora NAME=PATH`. Requests that name the model `NAME` are answered by your
fine-tune. Requirements and examples are on
[Your Own Fine-Tuned Model](lora.md).

### Thinking, and where the reasoning text goes

`qwen3.8_27B` and `qwen3_4b` think before answering. The server separates the two
parts of the reply: the reasoning is returned in a field named `reasoning_content`
and the answer stays in `content`, so the raw `<think>…</think>` block is not mixed
into the reply. `gemma4_31B` can think but does not by default. You turn it on per
request, and the
[coding overview](coding/overview.md#choosing-between-the-two-coding-models) records
what that costs. The Qwen2.5 models do not think.

Tools differ in whether they show `reasoning_content`. opencode displays it as a
Thinking block (`opencode run --thinking`, or in its terminal interface). aider shows
only the answer. See [opencode](coding/opencode.md#seeing-the-models-reasoning).

## The session access key

Each session start creates a random access key. The gateway requires it on every
request and refuses requests without it (HTTP 401, set in `ai-session/gateway.py`).
The start commands print the key in the READY box and save it readable only by you.
`ai-session connect` prints it again, `ai-session env` exports it as
`AISESSION_API_KEY`, and `ai-session status` shows its first six characters. Share it
with your lab to let them use your session over their own tunnel. Their tokens are
counted in your session's usage. `ai-session stop` deletes the key, and the next start
creates a new one.

## Client settings (`ai-session env`)

`eval "$(ai-session env)"` loads the running session's settings into the current
shell. After it, opencode and aider need no configuration file and no flags. It
exports:

| Variable | Value | Used by |
|---|---|---|
| `AISESSION_BASE_URL` | `http://localhost:<GW_PORT>/v1` | scripts, curl, Python |
| `AISESSION_API_KEY` | the session access key | scripts, curl, Python |
| `AISESSION_MODEL` | the served model key, e.g. `qwen3.8_27B` | scripts, curl, Python |
| `AISESSION_DEVICE` | `gpu` or `cpu` | `ai-session claude` (tools off on `cpu`) |
| `OPENCODE_CONFIG_CONTENT` | an inline opencode configuration that points at the session (tools off on a `--cpu` session) | opencode |
| `OPENAI_API_BASE`, `OPENAI_API_KEY` | the session address and access key | aider |
| `AIDER_MODEL`, `AIDER_WEAK_MODEL` | `openai/<model>` | aider |
| `AIDER_MODEL_METADATA_FILE` | the shared model-metadata file | aider |
| `AIDER_EDIT_FORMAT` | `diff` | aider |
| `AIDER_ANALYTICS_DISABLE` | `true` | aider |

Three consequences follow.

1. `OPENAI_API_KEY` is overwritten in that shell. If you also use OpenAI's own
   service from the same shell, open a new one or export your own key again
   afterwards.
2. `OPENCODE_CONFIG_CONTENT` takes precedence over an `opencode.json` in your
   repository, so a repository file that names another model does not redirect
   opencode away from the session. opencode shows the model under its real name
   (e.g. `qwen2.5_0.5B`). opencode needs a session started with `--agent`.
3. aider does not need the `eval` at all. The `aider` that `module load ai-session`
   provides reads the running session's settings each time it starts, and says so if
   no session is running. Flags on its command line still win (for example
   `--edit-format whole`).

On your laptop, open the tunnel printed in the READY box, then copy the settings that
`ai-session connect` prints.

## Claude Code (`ai-session claude`)

`ai-session claude` runs Claude Code against the running session's model. The model
server answers Anthropic's request format at `/v1/messages`, and the gateway forwards
it with the same access key, so token usage is recorded like any other request.

1. Start a coding session with tool calling (on a GPU for real work):

        ai-session code --agent

2. When it is READY, run Claude Code against it:

        ai-session claude

    Extra arguments are passed to Claude Code, for example
    `ai-session claude -p "Explain this repository's build"`.

The settings apply to that one run only. `ai-session claude` points Claude Code at the
gateway with the session key and model, caps each reply at 4,096 output tokens, turns
off non-essential network traffic (both set in `bin/ai-session`), shows the model as
`<model> (ai-session)` in `/model` and the status line, and uses its own configuration
directory, `~/.ai-session/claude`. Your normal Claude Code login, history, plugins,
and hooks are not touched, and a later plain `claude` talks to Anthropic as usual. The
first interactive run shows Claude Code's one-time setup screens.

Claude Code must be installed, with `claude` on your PATH. If it is not,
`ai-session claude` prints the install command:

```bash
curl -fsSL https://claude.ai/install.sh | bash
```

On a GPU session Claude Code has its tools. On a `--cpu` session it runs without
tools (see [Trying the service without a GPU](#trying-the-service-without-a-gpu)),
which is enough to check the connection but not to do coding work.

## Scripted access with curl and Python

Any program that uses the OpenAI request format works against the session address.
After `eval "$(ai-session env)"`, that address is `$AISESSION_BASE_URL`
(`http://localhost:<GW_PORT>/v1`) on the login node where you started the session.
From your laptop, open a tunnel to the port first:

```bash
ssh -N -L <GW_PORT>:localhost:<GW_PORT> <cnetid>@<login-node>.rcc.uchicago.edu
```

- Replace `<GW_PORT>` with your session port (`echo $((8400 + $(id -u) % 90))`).
- Replace `<cnetid>` with your CNetID.
- Replace `<login-node>` with the login node where you started the session. The start
  commands print it, and `hostname -s` on that node shows it.

List the served model. Run this on the login node, or on your laptop through the
tunnel with the two variables set to the values `ai-session connect` prints:

```bash
curl -s "$AISESSION_BASE_URL/models" -H "Authorization: Bearer $AISESSION_API_KEY"
```

Expected output (trimmed):

```
{"object": "list", "data": [{"id": "qwen3.8_27B", "object": "model", ...}]}
```

A minimal chat request with the `openai` Python package, installed in your own
environment:

```python title="chat_example.py"
import os
from openai import OpenAI

client = OpenAI(base_url=os.environ["AISESSION_BASE_URL"],
                api_key=os.environ["AISESSION_API_KEY"])
resp = client.chat.completions.create(
    model=os.environ["AISESSION_MODEL"],
    messages=[{"role": "user", "content": "Write a one-line docstring for a matrix transpose function."}],
)
print(resp.choices[0].message.content)
print(resp.usage)
```

The gateway records token usage for every request, so your scripts do not need to.
It appends the `usage` object of each chat/completions response to a per-day log
under your state directory. For streaming requests it asks the model server to report
usage in the final chunk (set in `ai-session/gateway.py`). `ai-session stop` totals
this log for the token-usage receipt. Agent frameworks that need the model to call
tools require a session started with `ai-session code --agent`; see the
[coding agents guide](coding/opencode.md).

??? question "What does the gateway do with paths other than /v1?"
    The gateway forwards `/v1`, `/metrics`, `/health`, `/version`, `/ping`,
    `/tokenize`, `/detokenize`, and `/pooling` to the current session (the list is in
    `ai-session/gateway.py`). Other paths return 404, and the bare `/` returns a JSON
    hint. Its own health check is `GET /__gateway/health`, which reports whether the
    gateway is running and whether a session is attached
    (`{"gateway":"ok","backend_active":true|false}`). That check needs no key, so it
    does not reveal the session's internal address. A second route that needs no key,
    `GET /status`, answers `ready` / `loading` / `no_backend`, which is what
    `ai-session status` shows. When no session is active, forwarded requests return
    503 with `"type": "no_backend"`; see [Troubleshooting](troubleshooting.md).

## Checking token usage

`ai-session stop` ends the session and prints its token usage last:

```text
==============================================================
  TOKEN USAGE -- this session
    model  : <model_key> (<n> x <gpu type> GPU | cpu)
    tokens : in=<T_in> out=<T_out> total=<T_in + T_out> (<n> requests)
    session: <job id>
    receipt: <path to the summary JSON>
==============================================================
```

`ai-session receipt` prints the newest receipt again, and `ai-session receipt <file>`
prints an older one. The receipt file is the per-session summary,
`~/.ai-session/state/logs/usage/<user>_<jobid>_<timestamp>_summary.json`. No
service-unit figure is printed. The accounting RCC staff keep is described on
[Billing and Service Units](billing.md).

## For administrators

The staff guide, `ai-session/README.md` in the service repository, documents the
advanced launcher (per-flag control of the serving configuration, GPU type, context
length, memory use, and alternative accounts and partitions), the underlying scripts
and their environment variables, the gateway's internals, the billing benchmark, and
maintenance of the rate table. Only RCC staff can edit the billing policy and rate
table. Users never need these. If a preset does not fit your case, ask RCC staff.
