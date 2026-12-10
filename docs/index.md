# AI Sessions on RCC

ai-session lets faculty and students run open language models on the University of
Chicago Research Computing Center (RCC) cluster, instead of sending data to a
commercial provider. Your prompts, code, and data stay on university systems. The
model weights are published openly, so you can name the exact model behind a result
and run it again.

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

ai-session status    # STARTING, READY, or FAILED?
ai-session stop      # done -- free the node and print the tokens consumed
```

The model takes a few minutes to load. The terminal shows a
"PLEASE WAIT ... NOT ready yet" banner, then a READY box with the web address, the
session access key, and the SSH tunnel command for your laptop. Do not open the
tunnel or start a tool before the READY box appears. The steps for each tool are
under [Choose your path](#choose-your-path).

To try the service without a GPU, `ai-session chat --cpu --partition amd` serves the
small Qwen2.5-0.5B-Instruct model (`qwen2.5_0.5B`), which is for checking your tool
setup, not for real work; see
[Trying the service without a GPU](getting-started.md#trying-the-service-without-a-gpu).

## How it works

```
client                     gateway (login node)           model server (GPU node)
your laptop/login     ->   http://localhost:<port>/v1  -> moves every session
(browser/aider/...)        stable URL, relay              GPU-backed (or CPU)
```

The model server runs on a GPU node and answers requests in the OpenAI request
format, which most tools can use. Its address changes every session, and it cannot
be reached from outside the cluster.

The gateway is a small relay that stays running on a login node at a fixed port. It
forwards each request to the current model server, so you see one address that never
changes, and it records the tokens each request uses.

The client is a browser chat window or a coding tool. It reaches the gateway at
`localhost` on the login node, or through an SSH tunnel from your laptop. You write
no configuration file: the browser chat is started for you, `aider` and
`ai-session claude` (Claude Code) find the running session themselves, and
`eval "$(ai-session env)"` sets up opencode and other tools.

## Data location

Between your client, the gateway, and the model server, no prompt, file content, or
reply is sent to any service outside RCC, which is why the service suits unpublished
or restricted code and data.

There is one exception, and you have to ask for it. Starting browser chat with
`AISESSION_TOOLS=1` adds web and reference tools, and the search terms you give them
leave RCC; see
[Getting Started](getting-started.md#web-search-and-reference-tools-opt-in).

!!! note "Usage reporting by your coding tool is separate, and you control it"
    A coding tool may report usage to its own maker. Where the service sets the tool
    up, that is turned off: `aider` runs with `AIDER_ANALYTICS_DISABLE`,
    `ai-session claude` disables Claude Code's non-essential traffic, the documented
    Continue configuration sets `allowAnonymousTelemetry: false`, and Open WebUI has
    `ANONYMIZED_TELEMETRY=False`, `DO_NOT_TRACK`, and `SCARF_NO_ANALYTICS` set
    (`ai-session/run_openwebui.sh`). Check any tool you install yourself.

## Available models

Each preset picks a model and the right GPUs for it. Pass a model key to `--model`
when you want something other than the preset's default.

| Preset | Model key | Model | Use | Context (tokens) | GPUs |
|---|---|---|---|---:|---|
| `code` | `qwen3.8_27B` | Qwen3.8-27B | Coding (default) | 32768 | 2 x A100 |
| `code --model gemma4_31B` | `gemma4_31B` | Gemma-4-31B-it | Coding (alternative) | 32768 | 2 x A40 or A100 |
| `code --model qwen3.6_35B` | `qwen3.6_35B` | Qwen3.6-35B-A3B, 4-bit | Coding on one GPU | 32768 | 1 x A100 |
| `chat` | `qwen2.5_72B` | Qwen2.5-72B-Instruct | General chat | 8192 | 4 x A100-80GB |
| `fast` | `qwen3_4b` | Qwen3-4B | Small and fast; lowest cost | 8192 | 1 x A100 |

Start small. Work out your prompts, scripts, or agent setup against
`ai-session fast`, which loads quickest and holds one GPU. Switching to a larger
model needs no change on the client side.

The default coding model thinks before it answers. Gemma-4-31B does not unless you
ask it to, which makes it cheaper and faster for routine work, and it runs on A40,
the least expensive GPU type here. Both accept images. See
[Choosing between the two coding models](coding/overview.md#choosing-between-the-two-coding-models).
`qwen3.6_35B` is a 4-bit copy of Qwen3.6-35B-A3B that fits on one A100, so it holds
half the GPUs of the default; its coding score is not yet measured.

The [Command Reference](reference.md#models) has the full model list, a
[rough comparison with closed commercial models](reference.md#rough-capability-frame-of-reference),
and the one staged model that
[runs only on H100 and H200 cards](reference.md#which-gpus-each-model-needs). Every
model is under Apache-2.0 except Qwen2.5-72B; see [model licenses](licenses.md).

!!! note "GPU nodes have no internet access"
    A session cannot download weights, so only models already on the cluster can be
    served. RCC staff stage new models on request.

## What it costs, in one line

`ai-session stop` reports the tokens and requests a session consumed. No
service-unit figure is shown to you; service units are recorded for RCC staff under
the policy on the [billing page](billing.md), and they are this service's own
accounting, not deducted from any RCC allocation.

!!! warning "A running session holds its node whether or not you send requests"
    No one else can use the GPUs while the session runs. Run `ai-session stop` as
    soon as you finish working.

## Choose your path

| You want | Start here |
|---|---|
| Chat with a model in the browser (Open WebUI) | [Getting Started: Browser Chat](getting-started.md) |
| Use a coding tool (aider, Continue, opencode, Claude Code) on your own repository | [Coding Sessions](coding/overview.md) |
| Serve a model you fine-tuned yourself | [Your Own Fine-Tuned Model](lora.md) |

The [command reference](reference.md) lists every command, and
[Troubleshooting](troubleshooting.md) lists the known failures and their fixes.

## Getting help

Open a ticket through the standard RCC support channel and mention `ai-session`, so
it reaches the staff who maintain the service. Check the
[troubleshooting page](troubleshooting.md) first. Questions about accounts, SSH
access, or RCC allocations follow the normal help-desk path.
