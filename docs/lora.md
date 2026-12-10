# Using Your Own Fine-Tuned Model

If you have fine-tuned one of the served models with low-rank adaptation (LoRA), a
session can serve your adapter, the small set of extra weights that method produces,
alongside the base model. Each request chooses which one answers by the model name it
gives. The commands, address, key, and token-usage report stay the same.

The service does not run the fine-tuning. For a worked example, see
[Fine-Tuning a Model on Your Own Data](fine-tuning.md).

## What you need

1. An adapter directory containing `adapter_config.json` and the adapter weights
   (`adapter_model.safetensors` or `adapter_model.bin`), as written by a PEFT
   `save_pretrained` call. A full fine-tune (multi-gigabyte `model-*.safetensors`
   files without `adapter_config.json`) cannot be loaded this way.
2. An absolute path on project or scratch storage, readable from the compute nodes.
3. An adapter trained on the base model the session serves: Qwen3.8-27B for a `code`
   session, Qwen2.5-72B-Instruct for a `chat` session. The start command warns on a
   mismatch but does not refuse, and a mismatched adapter usually produces poor
   output, not an error.

## Start a session with your adapter

Add `--lora NAME=PATH` to any start command. `NAME` is the model name you will type
in your client.

```bash
ai-session code --lora myft=/project/<pi>/adapters/my-coder-adapter
```

The option is repeatable:

```bash
ai-session code \
  --lora run3=/project/<pi>/adapters/run3 \
  --lora run4=/project/<pi>/adapters/run4
```

Every adapter is checked before anything is reserved, so a mistyped path fails
immediately. The set is fixed for the life of the session; stop and start again to
change it.

## Use it

Wherever a client asks for a model name, give the adapter's `NAME`. In browser chat
it appears in the model picker. In aider, run `aider --model openai/myft`; the rest
is loaded automatically, as on the [aider page](coding/aider.md). In a script:

```bash
eval "$(ai-session env)"
curl -s "$AISESSION_BASE_URL/chat/completions" \
  -H "Authorization: Bearer $AISESSION_API_KEY" -H "Content-Type: application/json" \
  -d '{"model": "myft", "messages": [{"role": "user", "content": "Hello"}]}'
```

Requests that keep the base model's name (for example `qwen3.8_27B`) are answered by
the unmodified base model in the same session, so you can compare the two side by
side.

## Cost

A session with adapters holds the same graphics processors (GPUs) as one without, and
`ai-session stop` counts adapter and base-model requests together. An adapter adds a
small overhead to each request. See [Billing and Service Units](billing.md).

## Limits

These are enforced by the adapter check in `bin/ai-session`.

| Limit | Value |
|---|---|
| Adapter format | LoRA (PEFT-style directory with `adapter_config.json`) |
| LoRA rank (`r`) | up to 256 |
| Path | absolute, on project/scratch storage, no spaces |
| Sessions without a GPU | `--lora` is refused with `--cpu` |

For anything beyond these limits, contact Research Computing Center staff; see
[Who runs this, and how do I get help?](faq.md#who-runs-this-and-how-do-i-get-help).
