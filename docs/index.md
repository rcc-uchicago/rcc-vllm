# AI Sessions on RCC

ai-session lets faculty and students run open language models on the University of
Chicago Research Computing Center (RCC) cluster, instead of sending data to a
commercial provider. Your prompts, code, and data stay on university systems. Usage
is reported to you as the tokens each session consumes. The model weights are
published openly, so you can name the exact model behind a result when you publish, and run it again.

You start a session, which loads a model onto the cluster's graphics processors
(GPUs), and you reach it through an SSH tunnel. You can chat in a browser with Open
WebUI ([Getting Started](getting-started.md)) or use a coding tool from the command
line or your editor ([Coding Sessions](coding/overview.md)).

## Starting a session

From a login node:

```bash
module load ai-session

ai-session chat      # chat in your browser, or:
ai-session code      # a coding session for aider / Continue / opencode / Claude Code

ai-session status    # STARTING, READY, or FAILED? (the model takes a few minutes to load)
ai-session stop      # done -- free the node and print the tokens consumed
```

The model takes a few minutes to load. The terminal shows a
"PLEASE WAIT ... NOT ready yet" banner and a progress line for each stage. When the
model is up it prints a READY box with the web address, the session access key, and,
for laptops, the SSH command that makes the address reachable from your machine. Do
not open the tunnel or start a tool before the READY box appears. The details for
each tool are on the pages under [Choose your path](#choose-your-path).

To try the service without a GPU, `ai-session chat --cpu --partition amd` serves the
small Qwen2.5 0.5B model on a node that has none; see
[Getting Started](getting-started.md#trying-the-service-without-a-gpu).

## How it works

Three pieces are involved:

```
client                     gateway (login node)           model server (GPU node)
your laptop/login     ->   http://localhost:<port>/v1  -> moves every session
(browser/aider/...)        stable URL, relay              GPU-backed (or CPU)
```

The model server runs on a GPU node inside the cluster. It answers requests in
the OpenAI request format, which most tools can use. Its address changes every
session, and it cannot be reached from outside the cluster.

The gateway is a small relay that stays running on a login node at a fixed port.
It forwards each request to whichever model server the current session is using, so
you see one web address that never changes. It also records the tokens each request
uses.

The client is a browser chat window or a coding tool. It reaches the gateway at
`localhost` on the login node, or through an SSH tunnel from your laptop. You do not
write a configuration file: the browser chat is started for you, `aider` and
`ai-session claude` (Claude Code) find the running session themselves, and
`eval "$(ai-session env)"` sets up opencode and other tools.

## Data location

The model runs on an RCC GPU node and the gateway runs on an RCC login node. Between
your client, the gateway, and the model server, no prompt, file content, or reply is
sent to any service outside RCC. This is the main difference from a hosted assistant,
and it is why the service suits unpublished or restricted code and data.

There is one exception, and you have to ask for it. Starting browser chat with
`AISESSION_TOOLS=1` adds web and reference tools, and the search terms you give them
do leave RCC; see
[Getting Started](getting-started.md#web-search-and-reference-tools-opt-in).

!!! note "Usage reporting by your coding tool is separate, and you control it"
    The statement above covers traffic to and from the model. The coding tool you run
    (aider, Continue, opencode, Claude Code) is separate software that may report
    usage to its own maker, and this service does not control it. Where the service
    sets the tool up, that reporting is turned off: the `aider` provided by
    `module load ai-session` runs with `AIDER_ANALYTICS_DISABLE`, `ai-session claude`
    disables Claude Code's non-essential traffic (both set in `bin/ai-session`), the
    documented Continue configuration sets `allowAnonymousTelemetry: false`, and the
    Open WebUI that the browser chat starts has `ANONYMIZED_TELEMETRY=False`,
    `DO_NOT_TRACK`, and `SCARF_NO_ANALYTICS` set (in `ai-session/run_openwebui.sh`).
    Check the settings of any tool you install yourself.

## Available models

Each preset picks a model and the right number and type of GPUs for it. You never
configure GPUs yourself. The model key is the name the model is served under, and the
value you pass to `ai-session <preset> --model` when you want something other than the
preset's default.

| Preset | Model key | Weights | Use | Context (tokens) | GPUs it runs on | License |
|---|---|---|---|---:|---|---|
| `code` | `qwen3.8_27B` | Qwen3.8-27B | Coding (default) | 32768 | 2 x A100 | Apache-2.0 |
| `code --model gemma4_31B` | `gemma4_31B` | Gemma-4-31B-it | Coding (alternative) | 32768 | 2 x A40 or A100 | Apache-2.0 |
| `chat` | `qwen2.5_72B` | Qwen2.5-72B-Instruct | General chat | 8192 | 4 x A100-80GB | Qwen (Tongyi) community license |
| `fast` | `qwen3_4b` | Qwen3-4B | Small and fast; lowest cost | 8192 | 1 x A100 | Apache-2.0 |

Start small and scale up. Work out your prompts, scripts, or agent setup against
`ai-session fast`: the small model loads quickest, waits least for free GPUs, and
holds one GPU. Move to a coding model or the 72B, which are more capable, once the workflow works.
Switching models needs no change on the client side.

The default coding model thinks before it answers. Its reasoning is returned
separately from the answer, and you set how much it reasons per request with
`reasoning_effort` (`low`, `medium`, or `xhigh`, which is the default). The second
coding option, Gemma-4-31B, does not think unless you ask it to, which makes it
cheaper and faster for routine work. It also runs on A40, the least expensive GPU
type here. Both accept images. The
[coding overview](coding/overview.md#choosing-between-the-two-coding-models) explains
which to pick.

A fifth model, Qwen2.5-0.5B-Instruct (`qwen2.5_0.5B`, Apache-2.0), is served by
`--cpu` sessions on partitions without GPUs. It is for trying the service and checking
your tool setup, not for real work. See
[Trying the service without a GPU](getting-started.md#trying-the-service-without-a-gpu).

One larger model, Qwen3.5-122B-A10B, is staged but not yet offered. It has been
tested on two H100 cards and on two H200 cards (jobs 53538328 and 53069683, recorded
in `CHANGELOG.md`) and will be offered once its billing rate is measured. Its weights
are stored as 8-bit numbers (FP8), which only H100 and H200 cards can compute with,
so it cannot run on A100 or A40 at all. Those nodes belong to individual research
groups here, so only members of a group that owns them will be able to start this
model. Everything else runs on A100, which needs no special access.

For help choosing a model, see the [coding overview](coding/overview.md). For a rough
comparison with closed commercial models, see the
[Command Reference](reference.md#rough-capability-frame-of-reference). Every model
offered is under Apache-2.0 except Qwen2.5-72B, whose license requires an attribution
notice when you serve it to other people. The terms are on the
[model licenses](licenses.md) page.

!!! note "GPU nodes have no internet access"
    A session cannot download weights, so only models already on the cluster can be
    served. RCC staff stage new models on request.

## What it costs, in one line

A session holds its node from the moment it starts until you stop it: its GPUs, or
with `--cpu` a node without any. `ai-session stop` reports the input tokens, output
tokens, total, and number of requests. No service-unit figure is shown to you at
start or stop. Service units are still computed and recorded for RCC staff. The
policy, GPU weights, and rate table are on the [billing page](billing.md).

!!! warning "A running session holds its node whether or not you send requests"
    The GPUs stay reserved for as long as the session runs, and no one else can use
    them. Stop your session with `ai-session stop` as soon as you finish working.

!!! note "ai-session service units are not RCC allocation service units"
    The service units described here are this service's own fair-usage accounting,
    defined in its [billing policy](billing.md). They are not deducted from any RCC
    allocation.

## Choose your path

| You want | Start here |
|---|---|
| Chat with a model in the browser (Open WebUI) | [Getting Started: Browser Chat](getting-started.md) |
| Use a coding tool (aider, Continue, opencode, Claude Code) against your own repository | [Coding Sessions](coding/overview.md) |
| Serve a model you fine-tuned yourself | [Your Own Fine-Tuned Model](lora.md) |

The [command reference](reference.md) lists every command in one place.
[Troubleshooting](troubleshooting.md) lists the known failures and how to resolve
them.

## Getting help

Open a ticket through the standard RCC support channel. Mention `ai-session` if the
question is about the service itself, so it reaches the staff who maintain it. That
covers sessions, models, billing, and connection problems the
[troubleshooting page](troubleshooting.md) does not solve. Questions about accounts,
SSH access, or RCC allocations follow the normal help-desk path.
