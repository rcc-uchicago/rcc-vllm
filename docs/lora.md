# Using Your Own Fine-Tuned Model

If you have fine-tuned one of the served models with low-rank adaptation (LoRA), a
session can serve your adapter alongside the base model. An adapter is the small set
of extra weights that this method produces; Hugging Face PEFT, Axolotl, LLaMA-Factory,
and Unsloth all write one. You choose per request which model answers: a request that
names your adapter gets the fine-tuned model, and a request that names the base model
gets the original. The commands, address, key, and token-usage report stay the same.

The service does not run the fine-tuning. You train elsewhere, for example on your own
allocation, and bring the adapter directory. For a worked example with dataset format,
training script, and submission, see
[Fine-Tuning a Model on Your Own Data](fine-tuning.md).

## What you need

1. An adapter directory containing `adapter_config.json` and the adapter weights
   (`adapter_model.safetensors` or `adapter_model.bin`). This is what a PEFT
   `save_pretrained` call writes. A full fine-tune, which is a directory of
   multi-gigabyte `model-*.safetensors` files without `adapter_config.json`, is not
   an adapter and cannot be loaded this way.
2. The directory must be on project or scratch storage, readable by you from the
   compute nodes and not only from your laptop. An absolute path is required.
3. The adapter must have been trained on the same base model the session serves. An
   adapter trained on Qwen3.8-27B belongs in a `code` session; one trained on
   Qwen2.5-72B-Instruct belongs in a `chat` session. The start command warns if the
   base model recorded in the adapter does not match (checked in `bin/ai-session`).
   It cannot check quality: a mismatched adapter usually produces poor output rather
   than an error.

## Start a session with your adapter

Add `--lora NAME=PATH` to any start command. `NAME` is the model name you will type
in your client, so keep it short.

```bash
ai-session code --lora myft=/project/<pi>/adapters/my-coder-adapter
```

The option is repeatable, so one session can serve several colleagues' adapters or
several checkpoints of one training run:

```bash
ai-session code \
  --lora run3=/project/<pi>/adapters/run3 \
  --lora run4=/project/<pi>/adapters/run4
```

The set of adapters is fixed for the life of the session. To add or swap one, stop
and start again. Every adapter is checked before anything is reserved, so a mistyped
path fails immediately.

## Use it

Wherever a client asks for a model name, give the adapter's `NAME` instead of the
base model's.

In browser chat, the adapter appears in the model picker next to the base model.

In aider, run `aider --model openai/myft`. The flag overrides the session's base
model, and everything else is loaded automatically, as on the
[aider page](coding/aider.md).

In a script:

```bash
eval "$(ai-session env)"
curl -s "$AISESSION_BASE_URL/chat/completions" \
  -H "Authorization: Bearer $AISESSION_API_KEY" -H "Content-Type: application/json" \
  -d '{"model": "myft", "messages": [{"role": "user", "content": "Hello"}]}'
```

Requests that keep the base model's name (for example `qwen3.8_27B`) are answered by
the unmodified base model, in the same session, on the same hardware. This lets you
compare your fine-tune with the original side by side.

## Cost

A session with adapters holds the same graphics processors (GPUs) as one without.
`ai-session stop` reports its tokens in the same way, counting requests to the
adapter and to the base model together. Serving an adapter adds a small overhead to
each request. The service unit policy that Research Computing Center (RCC) staff
record is on [Billing and Service Units](billing.md).

## Limits

The adapter check in `bin/ai-session` enforces the format, rank, and path limits and
refuses `--lora` with `--cpu`. A base model that does not match produces a warning,
not a refusal.

| Limit | Value |
|---|---|
| Adapter format | LoRA (PEFT-style directory with `adapter_config.json`) |
| LoRA rank (`r`) | up to 256 |
| Base model | must match the model the session serves |
| Changing adapters | fixed per session; restart to change |
| Sessions without a GPU | not supported; `--lora` is refused with `--cpu` |
| Path | absolute, on project/scratch storage, no spaces |

If your adapter exceeds these limits (a higher rank, a full fine-tune, a different
base model), contact RCC staff; see
[Who runs this, and how do I get help?](faq.md#who-runs-this-and-how-do-i-get-help).
