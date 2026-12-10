# Command Reference

Run every command on this page **on the login node**. The walk-throughs are
[Getting Started](getting-started.md) for browser chat and
[Coding Sessions](coding/overview.md) for coding tools. Sessions and the gateway are
explained on the [home page](index.md#how-it-works), and accounting on
[Billing and Service Units](billing.md).

## Setup

Once per shell:

```bash
module load ai-session
```

This puts `ai-session` on your PATH and sets `AISESSION_HOME` to the shared install.

## Command summary

| Task | Command |
|---|---|
| Browser chat; holds 4 GPUs (`qwen2.5_72B`) | `ai-session chat` |
| Coding session; holds 2 GPUs (`qwen3.8_27B`) | `ai-session code` |
| Small chat session; holds 1 GPU (`qwen3_4b`) | `ai-session fast` |
| Any of the three without a GPU (`qwen2.5_0.5B`) | add `--cpu` |
| Ready, loading, or stopped? | `ai-session status` |
| Print the address, key, and per-tool commands | `ai-session connect` |
| Load those settings into this shell | `eval "$(ai-session env)"` |
| Run Claude Code against the session | `ai-session claude` |
| List the model presets | `ai-session models` |
| Print the newest token-usage receipt | `ai-session receipt` |
| Print the tool-server configuration for agents | `ai-session mcp config` |
| Run a built-in tool server (agents call this) | `ai-session mcp run jobs` / `ai-session mcp run usage` |
| Stop, free the node, print the tokens consumed | `ai-session stop` |

The start commands (`chat`, `code`, `fast`) accept these arguments:

| Option | Default | Purpose |
|---|---|---|
| `--account NAME` | none | Your Slurm account. Required on the first session, then remembered in `~/.ai-session/config`. |
| `--partition NAME` | none | The GPU partition. Required on the first session, then remembered. |
| `--time HH:MM:SS` | `02:00:00` | Time limit. The session ends when it expires. |
| `--model KEY` | the preset's model | Serve another model from the [table below](#models). Its GPUs are chosen for you. |
| `--agent` | off | Let the model call tools. Required by [opencode and Cline](coding/opencode.md), not by aider or Continue. On `chat`, the model can call the opt-in [reference tools](getting-started.md#web-search-and-reference-tools-opt-in). |
| `--lora NAME=PATH` | none | Also serve your own fine-tuned adapter as `NAME`. Repeatable. See [Your Own Fine-Tuned Model](lora.md). |
| `--cpu` | off | Run on a partition without GPUs. See [Trying the service without a GPU](#trying-the-service-without-a-gpu). |

!!! warning "A running session holds its node whether or not you send requests"
    The GPUs (or, with `--cpu`, the node) stay reserved, busy or idle, until you run
    `ai-session stop` or `--time` expires.

## Start-up progress and `ai-session status`

A start command waits a few minutes until the session is usable. It prints a
"PLEASE WAIT ... NOT ready yet" banner, a progress line per stage, and finally a
READY box with the connection settings. Do not open the tunnel or start a tool
before the READY box. The stages are listed under
[The terminal seems stuck](troubleshooting.md#the-terminal-seems-stuck-after-submitted-jobid).

`ai-session status` works from any shell on the same login node:

| Output | Meaning |
|---|---|
| `session: STARTING -- <stage> (m:ss elapsed).` | Still starting. Check again in a minute. |
| `session: READY -- open the tunnel now.` | Usable. For `chat` it also prints the `ssh -N -f -L ...` command and the browser address; for `code` it points to `ai-session connect`. |
| `session: FAILED -- <reason>.` then `log: <path>` | Start-up failed; the path is the model server's log. See [Troubleshooting](troubleshooting.md). |

Otherwise it reports what the gateway sees (for example `session: none running`),
the first six characters of the access key, and your session jobs in the queue.

## Where session state lives

The shared install is read-only. Everything a session writes goes to a directory
of your own.

- `AISESSION_STATE_DIR`, `~/.ai-session/state` by default, holds session and usage
  records, receipts, and server logs. Set it to a scratch path if your home quota
  is tight.
- `~/.ai-session/env` (mode 600) holds the current session's
  [client settings](#client-settings-ai-session-env). The start commands write it,
  and `ai-session env` and `ai-session connect` refresh it.
- Receipts are written as
  `$AISESSION_STATE_DIR/logs/usage/<user>_<jobid>_<timestamp>_summary.json`.
- Ports are derived from your numeric user ID: the gateway listens on
  `GW_PORT = 8400 + UID % 90` and the browser interface on `3000 + UID % 90`. Print
  yours with
  `echo $((8400 + $(id -u) % 90)) $((3000 + $(id -u) % 90))`.

## Trying the service without a GPU

`--cpu` starts the same session on a node without a GPU. Use it to try the browser
chat or check that a coding tool connects before you start a GPU session.

- It serves `qwen2.5_0.5B` only. Any other `--model` is refused, and so is `--lora`.
- The partition must be `amd` or `caslake`. Give it with `--partition` the first
  time; it is remembered as `CPU_PARTITION` in `~/.ai-session/config`, separately
  from your GPU partition.
- The model is ready about 2-3 minutes after the job starts (`amd`, 16 cores,
  2026-10-01). It answers simple prompts in seconds but does no useful coding work.

Browser chat (the first time, also give `--account`):

```bash
ai-session chat --cpu --account <acct> --partition amd
```

A coding session, then a tool in the same shell:

```bash
ai-session code --cpu --agent --partition amd
eval "$(ai-session env)"
opencode            # first: module load opencode
aider
ai-session claude
```

On a `--cpu` session, `ai-session env` and `ai-session claude` turn tools off for
opencode and Claude Code, whose tool definitions take minutes to read without a
GPU. With tools off, opencode replies in 4 s (about 2.5 min with them on) and
Claude Code in 32 s (229 s). The measurements are under
[opencode or Claude Code is slow on a `--cpu` session](troubleshooting.md#opencode-or-claude-code-is-slow-on-a-cpu-session).

## Models

`--model` takes one of these keys. License terms are on
[Model licenses](licenses.md); no model requires a per-user acknowledgment.

| Key | Model | Start with | Default GPUs | License |
|---|---|---|---|---|
| `qwen2.5_72B` | Qwen2.5-72B-Instruct | `chat` | 4 × A100 | Qwen (Tongyi) community license |
| `qwen3.8_27B` | Qwen3.8-27B | `code` | 2 × A100 | Apache-2.0 |
| `gemma4_31B` | Gemma-4-31B-it | `code --model gemma4_31B` | 2 × A40 or A100 | Apache-2.0 |
| `qwen3.6_35B` | Qwen3.6-35B-A3B, 4-bit | `code --model qwen3.6_35B` | 1 × A100 | Apache-2.0 |
| `qwen3_4b` | Qwen3-4B | `fast`, or `code --model qwen3_4b` for low-cost coding | 1 × A100 | Apache-2.0 |
| `qwen2.5_0.5B` | Qwen2.5-0.5B-Instruct | `--cpu` (the only model it serves) | none | Apache-2.0 |
| `qwen3.5_122B` | Qwen3.5-122B-A10B (FP8) | not yet offered | 2 × H100 or H200, [nothing else](#which-gpus-each-model-needs) | Apache-2.0 |

To serve a model you fine-tuned yourself alongside its base model, add
`--lora NAME=PATH`; see [Your Own Fine-Tuned Model](lora.md).

### The coding models

`qwen3.8_27B` is the default for `ai-session code`. It solved 50.0% of a fixed set
of 60 LiveCodeBench problems on the first attempt (score job 53531932), the best of
six candidates and ahead of the much larger `qwen3.5_122B` (45.0%), though a 5-point
gap on 60 problems is within the noise. It thinks before answering, and you set how
much per request with `reasoning_effort`: `low`, `medium`, or `xhigh`, the default.
It accepts images and video. The launcher selects vLLM 0.26.0 and the `qwen3_coder`
tool-call parser for it (tool calling verified in job 53534097).

It is split across two A100 cards. On 80 GB cards each holds 25.7 GiB of weights,
leaving 44 GiB, room for over a million tokens of conversation (job 53540552). H100
is faster, but H100 nodes here belong to individual research groups; pass
`CONSTRAINT=H100` if you have access to them. Two caveats apply.

1. Its measured billing rate is for H100 only (`billing/rate_table.json`), so an
   A100 session is billed the reservation floor with no per-token part. The A100
   floor is half the H100 floor, so this is not a penalty.
2. The 50.0% was measured with thinking turned off, which is not this model's
   default. Treat it as a lower bound.

`gemma4_31B` is the second coding option. It solved 66.7% of the same 60 problems
(score job 53554777), accepts images, and is split across two cards. Its thinking is
off unless you turn it on per request. Prefer A40, where it is both faster and half
the price of A100 (`billing/rate_table.json`, jobs 53710675 and 53707470). On any
tier other than a40 and a100 it is billed the reservation floor.

The 66.7% and the 50.0% are not like-for-like: both were measured with thinking off,
which is Gemma's default but not Qwen's. See
[Choosing between the two coding models](coding/overview.md#choosing-between-the-two-coding-models).

!!! warning "Delete any `AGENTS.md` tool-call workaround file you still have"
    Earlier instructions asked for an `AGENTS.md` in your repository root telling
    the model to spell out `<tool_call>` tags. That file now makes tool calling
    worse. Delete it. `AGENTS.md` remains fine for ordinary project instructions.

### Which GPUs each model needs

Every model except one stores its weights as 16-bit numbers (BF16) and runs on any
GPU the cluster offers. A100 is available through the `beagle3` partition and the
open `gpu` partition, and needs no special access.

`qwen3.5_122B` stores its weights as 8-bit numbers (FP8), and **only H100 and H200
cards can compute with them**. This is a hardware limit, not a setting: on A100 or
A40 the model fails while loading, however it is split.

H100 and H200 nodes here belong to individual research groups. You can start
`qwen3.5_122B` only if your group owns such nodes and you submit under that account
and partition. If you are not sure whether you have that access, you almost
certainly do not, and `qwen3.8_27B` is the model you want. It scored higher on our
coding test anyway (50.0% against 45.0%).

It has been tested on two cards of each kind. Each card holds 58.24 GiB of weights,
leaving 62.89 GiB for conversations on H200 (job 53069683) and 20.85 GiB, slightly over
a million tokens, on H100 NVL (job 53538328). It is not offered until its billing
rate is measured.

### Rough capability frame of reference

These comparisons are approximate. They come from public 2026 leaderboards and
third-party comparisons, not from a controlled test on this hardware. The closed
models score higher on most tasks.

| Model | Rough closed-model equivalent | Basis |
|---|---|---|
| `qwen3_4b` | GPT-4o-mini class (light tasks) | 4B thinking model; strong on math for its size |
| `qwen3.8_27B` | among the best 2026 open models of its size | 50.0% on our 60 problems, a lower bound. The publisher reports SWE-bench Pro 61.7 and Terminal-Bench 2.1 73.0 (`<models>/Qwen3.8-27B/README.md`, where `<models>` is `$AISESSION_HOME/models`), with no independent evaluation yet. |
| `gemma4_31B` | among the best 2026 open models of its size | 66.7% on the same 60 problems; not like-for-like with Qwen's figure, as [above](#the-coding-models) |
| `qwen2.5_72B` | GPT-4-turbo / GPT-4o-mini (general) | strong 2024 general model, a generation behind |
| `qwen3.5_122B` *(not yet offered)* | ≈ Claude Sonnet 4.5 / GPT-5-mini tier | accepts images; BFCL-V4 tool-use benchmark 72.2 against GPT-5-mini's 55.5 (`<models>/Qwen3.5-122B-A10B-FP8/README.md`) |

### Thinking, and where the reasoning text goes

`qwen3.8_27B` and `qwen3_4b` think before answering. The server returns the
reasoning in `reasoning_content` and the answer in `content`, with no raw
`<think>…</think>` block in the reply. `gemma4_31B` thinks only when
you turn it on per request, which costs 5 to 12 times the tokens and time; see the
[coding overview](coding/overview.md#choosing-between-the-two-coding-models). The
Qwen2.5 models do not think.

opencode displays `reasoning_content` as a Thinking block (`opencode run --thinking`,
or in its terminal interface); aider shows only the answer. See
[opencode](coding/opencode.md#seeing-the-models-reasoning).

## The session access key

Each session start creates a random access key, and the gateway refuses requests
without it (HTTP 401). The READY box prints it, `ai-session connect` prints it
again, `ai-session env` exports it as `AISESSION_API_KEY`, and `ai-session status`
shows its first six characters. Share it with your lab to let them use your session
over their own tunnel; their tokens are counted in your session's usage. `ai-session stop` deletes the key, and
the next start creates a new one.

## Client settings (`ai-session env`)

`eval "$(ai-session env)"` loads the running session's settings into the current
shell, after which opencode and aider need no configuration file or flags. It
exports:

| Variable | Value | Used by |
|---|---|---|
| `AISESSION_BASE_URL` | `http://localhost:<GW_PORT>/v1` | scripts, curl, Python |
| `AISESSION_API_KEY` | the session access key | scripts, curl, Python |
| `AISESSION_MODEL` | the served model key, e.g. `qwen3.8_27B` | scripts, curl, Python |
| `AISESSION_DEVICE` | `gpu` or `cpu` | `ai-session claude` (tools off on `cpu`) |
| `OPENCODE_CONFIG_CONTENT` | an inline opencode configuration for the session (tools off on `--cpu`) | opencode |
| `OPENAI_API_BASE`, `OPENAI_API_KEY` | the session address and access key | aider |
| `AIDER_MODEL`, `AIDER_WEAK_MODEL` | `openai/<model>` | aider |
| `AIDER_MODEL_METADATA_FILE` | the shared model-metadata file | aider |
| `AIDER_EDIT_FORMAT` | `diff` | aider |
| `AIDER_ANALYTICS_DISABLE` | `true` | aider |

Three consequences follow.

1. `OPENAI_API_KEY` is overwritten in that shell. If you also use OpenAI's own
   service, open a new shell or export your own key again afterwards.
2. `OPENCODE_CONFIG_CONTENT` takes precedence over an `opencode.json` in your
   repository. opencode needs a session started with `--agent`.
3. aider does not need the `eval`. The `aider` from `module load ai-session` reads
   the running session's settings each time it starts. Flags on its command line
   still win (for example `--edit-format whole`).

On your laptop, open the tunnel printed in the READY box, then copy the settings
that `ai-session connect` prints.

## Claude Code (`ai-session claude`)

`ai-session claude` runs Claude Code against the running session's model, through
the gateway and with the session key, so its tokens are recorded as usual. The full
walk-through is on the [Claude Code](coding/claude-code.md) page.

```bash
ai-session code --agent      # start a session with tool calling
ai-session claude            # once it is READY
```

Extra arguments are passed through, for example
`ai-session claude -p "Explain this repository's build"`.

The settings apply to that one run. Each reply is capped at 4,096 output tokens,
non-essential network traffic is off, and Claude Code uses its own configuration
directory, `~/.ai-session/claude`, so your normal login, history, plugins, and
hooks are untouched and a later plain `claude` talks to Anthropic as usual. On a
`--cpu` session it runs without tools.

Claude Code must be installed, with `claude` on your PATH:

```bash
curl -fsSL https://claude.ai/install.sh | bash
```

## Scripted access with curl and Python

Any program that uses the OpenAI request format works against
`$AISESSION_BASE_URL` on the login node where you started the session. From your
laptop, open a tunnel first and use the values `ai-session connect` prints:

```bash
ssh -N -L <GW_PORT>:localhost:<GW_PORT> <cnetid>@<login-node>.rcc.uchicago.edu
```

`<GW_PORT>` is your session port (`echo $((8400 + $(id -u) % 90))`), and
`<login-node>` is the node where you started the session (`hostname -s` there).

List the served model:

```bash
curl -s "$AISESSION_BASE_URL/models" -H "Authorization: Bearer $AISESSION_API_KEY"
```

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

The gateway records the token usage of every request, streamed or not, so your
scripts do not need to. Agent frameworks that call tools require
`ai-session code --agent`; see the [coding agents guide](coding/opencode.md).

??? question "What does the gateway do with paths other than /v1?"
    It forwards `/v1`, `/metrics`, `/health`, `/version`, `/ping`, `/tokenize`,
    `/detokenize`, and `/pooling` (`ai-session/gateway.py`). Other paths return 404.
    Two routes need no key: `GET /__gateway/health` reports
    `{"gateway":"ok","backend_active":true|false}`, and `GET /status` answers
    `ready` / `loading` / `no_backend`. With no session active, forwarded requests
    return 503 with `"type": "no_backend"`; see
    [Troubleshooting](troubleshooting.md).

## Checking token usage

`ai-session stop` prints a TOKEN USAGE box last: the model and where it ran, the
input, output, and total tokens, the number of requests, the job id, and the receipt
path. `ai-session receipt` prints the newest receipt again, and
`ai-session receipt <file>` an older one. No service-unit figure is printed. The
receipt fields are described under
[Reading your usage summary](billing.md#reading-your-usage-summary).

## For administrators

The staff guide is `ai-session/README.md` in the service repository. Users never
need it; if a preset does not fit your case, ask RCC staff.
