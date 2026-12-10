# Fine-Tuning a Model on Your Own Data

This page shows how to train an adapter: a small set of extra weights that adjusts
a served text model toward your own task. The method is low-rank adaptation (LoRA).
Loading a finished adapter is covered on
[Using Your Own Fine-Tuned Model](lora.md).

!!! note "What the service provides, and what you run yourself"
    Serving is built and verified: `ai-session <preset> --lora NAME=PATH`. Training
    runs on your own allocation: Slurm bills your account and no service units are
    involved. The script here is a starting point to adapt, not a tested tool.

## Is a LoRA adapter the right tool?

An adapter is worth making when the same text-to-text mapping recurs across many
inputs and prompting alone does not hold the pattern: a fixed output layout, free
text mapped to structured fields, or a house coding or writing style. Nearby
problems call for something else.

| Problem | Use instead |
|---|---|
| Answering questions from a collection of papers or lab protocols | Search over the documents at question time. No training is needed. |
| Reading a finding from a whole-slide image or micrograph | The image-reading model `qwen3.5_122B` (once served), prompted directly. |
| Recovering a simulator's parameters | Simulation-based inference with a density estimator. |
| One translation of code you already have | A [coding session](coding/overview.md), where the tool reads your files. |

The last row is the common trap: porting one codebase is not a recurring pattern.

## Worked example: extracting structured data from a document corpus

You have thousands of unstructured documents, such as pathology reports or
clinical notes, and need each one turned into the same structured fields.
Protected text, such as patient health information covered by the United States
health privacy law (HIPAA), cannot be sent to a hosted model; an adapter runs
entirely inside the cluster. A well-prompted base model may handle a few reports.
An adapter pays off at volume, where prompt length, speed, and a consistent layout
matter. The reports shown are synthetic.

## What you need

1. **A dataset** with one chat conversation per line (`{"messages": [...]}`).
   Fifty to a few hundred hand-checked examples is a good range. The model learns
   to reproduce every assistant reply, so quality matters more than volume.
2. **Your own allocation** with graphics processors (GPUs): your principal
   investigator's Slurm account and partition.
3. **A training environment**: a Python virtual environment with `torch`,
   `transformers`, `peft`, `trl`, and `datasets`. Nothing for training is
   preinstalled.

## Step 1: Build the dataset

Each line pairs an input document with the exact structured output you want back.
The assistant replies turn varied wording into one layout: "Nottingham grade 2"
and "moderately differentiated" both become the integer 2, and centimetres become
millimetres.

```json title="train.jsonl (one object per line; shown pretty-printed)"
{"messages": [
  {"role": "user", "content": "Extract the fields from this pathology report as JSON: site, diagnosis, grade (1-3), tumor_size_mm, margins, nodes_positive, nodes_examined.\n\nSpecimen: left breast, lumpectomy. Invasive ductal carcinoma, Nottingham grade 2. Tumor size 1.8 cm. Margins negative, closest margin 3 mm. 2 of 3 sentinel lymph nodes positive."},
  {"role": "assistant", "content": "{\"site\": \"left breast\", \"diagnosis\": \"invasive ductal carcinoma\", \"grade\": 2, \"tumor_size_mm\": 18, \"margins\": \"negative\", \"nodes_positive\": 2, \"nodes_examined\": 3}"}
]}
```

The real file has one JSON object per line. Put it on project or scratch storage,
for example `/project/<pi>/pathology/train.jsonl`.

## Step 2: Build the training environment

Run this once, on a login node, which has internet access:

```bash
python -m venv ~/lora-train-env
source ~/lora-train-env/bin/activate
pip install torch transformers peft trl datasets
```

## Step 3: Write the training script

Two settings must be exactly right.

1. **The base model.** Load the same copy the service serves, from the shared model
   directory (paths are in `MODEL_REGISTRY` in `ai-session/server.py`). A fresh
   download may be a different snapshot.
2. **The chat template.** Apply it with the base model's own tokenizer, so training
   sees the same prompt framing the served model will see.

This example fine-tunes `Qwen3-4B`, which is cheap to train and enough for a
well-defined extraction task.

```python title="train_lora.py"
import torch
from transformers import AutoModelForCausalLM, AutoTokenizer
from peft import LoraConfig
from trl import SFTTrainer, SFTConfig
from datasets import load_dataset

# 1. SAME checkpoint the service serves -- not a fresh Hugging Face download.
BASE = "/project/rcc/mehta5/vllm/models/Qwen3-4B"
tok = AutoTokenizer.from_pretrained(BASE)
model = AutoModelForCausalLM.from_pretrained(
    BASE, torch_dtype=torch.bfloat16, device_map="auto")

# 2. Format each example with the base model's OWN chat template.
ds = load_dataset("json", data_files="/project/<pi>/pathology/train.jsonl", split="train")
ds = ds.map(lambda r: {"text": tok.apply_chat_template(r["messages"], tokenize=False)})

lora = LoraConfig(
    r=16, lora_alpha=32, lora_dropout=0.05, task_type="CAUSAL_LM",
    target_modules=["q_proj", "k_proj", "v_proj", "o_proj",
                    "gate_proj", "up_proj", "down_proj"])

trainer = SFTTrainer(
    model=model, train_dataset=ds, peft_config=lora,
    args=SFTConfig(
        output_dir="/project/<pi>/adapters/path-extract",
        num_train_epochs=3, per_device_train_batch_size=4,
        gradient_accumulation_steps=4, learning_rate=2e-4,
        bf16=True, dataset_text_field="text", max_seq_length=2048))
trainer.train()
trainer.save_model()   # writes adapter_config.json + the adapter weights
```

Rank 16 is well inside the serving limit of 256 (`bin/ai-session`). For harder
tasks, point `BASE` at `/project/rcc/mehta5/vllm/models/Qwen2.5-72B-Instruct`. It
needs more GPUs and a longer run, and you serve it with the matching preset.

## Step 4: Submit the training job

Submit with your own account and partition. A minimal job for the 4B base:

```bash title="train_lora.sbatch"
#!/bin/bash
#SBATCH --job-name=lora-path-extract
#SBATCH --account=<your-account>
#SBATCH --partition=<your-gpu-partition>
#SBATCH --gres=gpu:1
#SBATCH --cpus-per-task=8
#SBATCH --mem=64G
#SBATCH --time=02:00:00

source ~/lora-train-env/bin/activate
python train_lora.py
```

```bash
sbatch train_lora.sbatch
```

A three-epoch, rank-16 run on a few hundred examples takes well under an hour on
one A100-80GB. It leaves `adapter_config.json` and the adapter weights in
`/project/<pi>/adapters/path-extract`.

## Step 5: Serve your adapter

Start a session with the adapter loaded under a short name. The `fast` preset
serves the 4B model:

```bash
ai-session fast --lora pathextract=/project/<pi>/adapters/path-extract
```

Send documents with `model=pathextract`. Request `qwen3_4b` in the same session
to compare against the base model. Check that each response parses as JSON and
retry when it does not.
Usage per client, cost, and limits are on
[Using Your Own Fine-Tuned Model](lora.md).

## Training the base model to act as an agent in your domain

Neither an adapter nor document search changes how reliably the base model calls
tools over many turns and keeps to a strict output format. Changing that means
retraining the base weights, which costs orders of magnitude more than an adapter.

The reference point is the biomedical agent in
[Biomni (*Science* 2026)](https://www.science.org/doi/10.1126/science.adz4351).
Its main system needs no training: a strong general model drives the agent, with
search over curated data and code execution. Try that route first; see
[Agent responsibilities and risks](coding/agents.md). Its open-weights variant,
Biomni-R0, is trained from Qwen3 bases, because the unmodified models struggle
with multi-turn tool use and strict formats. The recipe below is that variant's,
from the paper's supplement. Use it only when the open model itself must be the
agent.

### The two-phase recipe

The numbers are sized to the paper's task.

| Phase | What it does | Data | Settings |
|---|---|---|---|
| 1 — Supervised fine-tuning on selected runs | Updates every weight on expert runs, to teach the tool loop and the output format | 834 runs: for each task, 8 attempts by a strong teacher, keeping the highest-scoring one | 4 epochs, batch size 16, learning rate 1e-5, cosine annealing |
| 2 — Reinforcement learning with Group Relative Policy Optimization (GRPO) | Improves the model on a group of attempts per prompt, scored by a task-correctness reward plus a formatting reward | 4447 samples | 1 epoch, batch size 32, 8 attempts per sample, learning rate 1e-6, cosine |

The paper's teacher is Claude-4-Sonnet, a hosted model. **Using it sends your task
prompts off the cluster.** If your runs contain protected or unpublished data,
generate them with a strong local model instead: the served `qwen2.5_72B`, or
`qwen3.5_122B` once it is served. A weaker teacher gives a weaker result.

### Compute

Training every weight of a 32-billion-parameter model needs roughly 16 bytes per
parameter, about 520 GB, before any working memory. The paper's allocation:

| Model | GPUs | Generating attempts | Updating weights |
|---|---|---|---|
| Biomni-R0-8b | 8 × A100 | Model split 2 ways across GPUs | PyTorch FSDP + 4-way sequence parallel |
| Biomni-R0-32b | 16 × A100 | Model split 4 ways across GPUs | PyTorch FSDP + 4-way sequence parallel |

16 × A100-80GB is two full GPU nodes for several days, billed by Slurm to your own
account with no service units. Without that budget, use an adapter or document
search.

### Tools

**Phase 1** is the [Step 3 script](#step-3-write-the-training-script) with the
`LoraConfig` removed, so every weight updates, plus a library that splits the model
across GPUs: DeepSpeed ZeRO-3 or PyTorch's Fully Sharded Data Parallel (FSDP).
Point `BASE` at a model you have staged yourself, or at a served one such as
`/project/rcc/mehta5/vllm/models/Qwen3.8-27B`, and format each run with that
model's own chat template.

**Phase 2** is implemented by [verl](https://github.com/volcengine/verl) and
[OpenRLHF](https://github.com/OpenRLHF/OpenRLHF). Configure one of them with the
base model, your reward function, and the settings above.

### Serving what you trained

A fully retrained model is a new base model, so it is **not** loaded with
`--lora`. The service serves only registered models (`PHASE1_SERVED` in
`ai-session/server.py`); RCC staff stage and register a model on request (see
[Available models](index.md#available-models)). Keep the tokenizer and chat
template with the model. Until then, serve it with your own vLLM on your own
allocation.

## Getting help

For questions such as which base to choose, how much data you need, or why an
adapter underperforms, and to ask for a packaged training command, contact RCC
staff; see [the FAQ](faq.md#who-runs-this-and-how-do-i-get-help).
