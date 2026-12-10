# Fine-Tuning a Model on Your Own Data

This page shows how to make an adapter and then serve it. An adapter is a small set
of extra weights that adjusts one of the served text models toward your own task or
style. The method is called low-rank adaptation, or LoRA, which is where the
`--lora` flag gets its name. Loading a finished adapter into a session is covered on
[Using Your Own Fine-Tuned Model](lora.md). This page is the step before that.

!!! note "What the service provides, and what you run yourself"
    Serving is built and verified: `ai-session <preset> --lora NAME=PATH` loads a
    finished adapter (see [Using Your Own Fine-Tuned Model](lora.md)). Training is
    a recipe you run on your own allocation. Slurm bills your account directly
    and no service units are involved. The service has no packaged training
    command yet, so treat the script here as a starting point to adapt, not a
    tested tool. The two settings it must get right, the base model and the chat
    template, are explained in [Step 3](#step-3-write-the-training-script).

## Is a LoRA adapter the right tool?

The served models are text models, so this page trains text adapters. An adapter
is worth making when the same text-to-text mapping recurs across many inputs and
prompting alone does not hold the pattern. Examples are a fixed output layout,
free text mapped to structured fields, or a house coding or writing style.

Several nearby problems call for something else.

| Problem | Use instead |
|---|---|
| Answering questions from a collection of papers or lab protocols | Search over the documents at question time. No training is needed. |
| Reading a finding from a whole-slide image or micrograph | The image-reading model `qwen3.5_122B` (once served), prompted directly. |
| Recovering a simulator's parameters | Simulation-based inference with a density estimator. A language model is the wrong tool. |
| One translation of code you already have | A [coding session](coding/overview.md), where the tool reads your files. |

The last row is the common trap. "I have a statistical-genetics codebase that
computes true effect sizes from noisy genome-wide association estimates and I want
to port it to PyTorch" is one translation, not a recurring pattern. Fine-tune only
when the pattern recurs across many inputs.

## Worked example: extracting structured data from a document corpus

You have thousands of unstructured documents, such as pathology or radiology
reports, clinical notes, interview transcripts, or curated literature. You need
each one turned into the same set of structured fields. Mapping varied free text to
one fixed layout is a recurring pattern, which an adapter learns well.

The cluster suits this task. Protected text, such as patient health information
covered by the United States health privacy law (HIPAA), cannot be sent to a hosted
model. An adapter that runs entirely inside the cluster makes the work possible. A
base model with a good prompt may extract a few reports acceptably. An adapter pays
off at volume, where prompt length per call, speed, and a consistent layout across
every document matter.

The example extracts a small set of fields from pathology reports. The reports
shown are synthetic, not real patient data.

## What you need

1. **A dataset of examples** of the mapping you want, as a file with one chat
   conversation per line (`{"messages": [...]}`). Fifty to a few hundred
   hand-checked examples is a good range. Quality matters far more than volume,
   because the model learns to reproduce every assistant reply.
2. **Your own allocation** with graphics processors (GPUs): your principal
   investigator's Slurm account and partition. Training runs as an ordinary batch
   job on your account, not under the service.
3. **A training environment**: a Python virtual environment with `torch`,
   `transformers`, `peft`, `trl`, and `datasets`. Build it once on a login node,
   which has internet access. Nothing for training is preinstalled.

## Step 1: Build the dataset

Each line pairs an input document with the exact structured output you want back.
The assistant replies turn varied source wording into one layout: "Nottingham
grade 2", "moderately differentiated", and "poorly differentiated" all map to an
integer grade, and centimetres become millimetres. That consistency across a whole
corpus is the reason to train instead of prompt.

```json title="train.jsonl (one object per line; shown pretty-printed)"
{"messages": [
  {"role": "user", "content": "Extract the fields from this pathology report as JSON: site, diagnosis, grade (1-3), tumor_size_mm, margins, nodes_positive, nodes_examined.\n\nSpecimen: left breast, lumpectomy. Invasive ductal carcinoma, Nottingham grade 2. Tumor size 1.8 cm. Margins negative, closest margin 3 mm. 2 of 3 sentinel lymph nodes positive."},
  {"role": "assistant", "content": "{\"site\": \"left breast\", \"diagnosis\": \"invasive ductal carcinoma\", \"grade\": 2, \"tumor_size_mm\": 18, \"margins\": \"negative\", \"nodes_positive\": 2, \"nodes_examined\": 3}"}
]}
{"messages": [
  {"role": "user", "content": "Extract the fields from this pathology report as JSON: site, diagnosis, grade (1-3), tumor_size_mm, margins, nodes_positive, nodes_examined.\n\nSpecimen: sigmoid colon, segmental resection. Moderately differentiated adenocarcinoma invading through the muscularis propria into pericolic fat. Largest dimension 4.2 cm. Resection margins uninvolved. 0 of 14 lymph nodes involved."},
  {"role": "assistant", "content": "{\"site\": \"sigmoid colon\", \"diagnosis\": \"adenocarcinoma\", \"grade\": 2, \"tumor_size_mm\": 42, \"margins\": \"negative\", \"nodes_positive\": 0, \"nodes_examined\": 14}"}
]}
{"messages": [
  {"role": "user", "content": "Extract the fields from this pathology report as JSON: site, diagnosis, grade (1-3), tumor_size_mm, margins, nodes_positive, nodes_examined.\n\nSpecimen: stomach, distal gastrectomy. Poorly differentiated adenocarcinoma, greatest dimension 5.5 cm. Margins negative. 6 of 21 regional lymph nodes positive for metastatic carcinoma."},
  {"role": "assistant", "content": "{\"site\": \"stomach\", \"diagnosis\": \"adenocarcinoma\", \"grade\": 3, \"tumor_size_mm\": 55, \"margins\": \"negative\", \"nodes_positive\": 6, \"nodes_examined\": 21}"}
]}
```

The real file has one JSON object per line. The blocks above are spread over
several lines only for reading. Put the file on project or scratch storage, for
example `/project/<pi>/pathology/train.jsonl`.

## Step 2: Build the training environment

Run this once, on a login node:

```bash
python -m venv ~/lora-train-env
source ~/lora-train-env/bin/activate
pip install torch transformers peft trl datasets
```

Keep this environment separate from anything the service provides. It is yours to
manage.

## Step 3: Write the training script

Two settings must be exactly right.

1. **The base model.** Load the same copy the service serves, from the shared model
   directory (the paths are listed in `MODEL_REGISTRY` in `ai-session/server.py`).
   A fresh download may be a different snapshot.
2. **The chat template.** Apply it with the base model's own tokenizer, so training
   sees the same prompt framing the served model will see.

This example fine-tunes the small model (`Qwen3-4B`), which is cheap to train and
enough for a well-defined extraction task. Save this as `train_lora.py`:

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

Rank 16 is well inside the serving limit of 256 (enforced in `bin/ai-session`). For
harder tasks, fine-tune the general 72B model by pointing `BASE` at
`/project/rcc/mehta5/vllm/models/Qwen2.5-72B-Instruct`. It needs more GPUs and a
longer run, and you serve it later with the matching preset.

## Step 4: Submit the training job

Submit the job with your own account and partition. A minimal `train_lora.sbatch`
for the 4B base:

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

A three-epoch, rank-16 run on a few hundred examples with the 4B base takes well
under an hour on one A100-80GB. Slurm bills your account for that time.

When the job finishes, `/project/<pi>/adapters/path-extract` contains
`adapter_config.json` and the adapter weights, which are what the service checks
for before it loads an adapter.

## Step 5: Serve your adapter

Start a session with the adapter loaded and give it a short name. You will type
that name in your client. The `fast` preset serves the 4B model:

```bash
ai-session fast --lora pathextract=/project/<pi>/adapters/path-extract
```

Send documents with `model=pathextract` and the model returns the fields you
taught it. Request the base model (`qwen3_4b`) in the same session to compare, at
no extra cost. The model can still drift out of format, so check that each
response parses as JSON and retry when it does not. A server-enforced JSON mode is
planned. Usage per client, cost, and limits are on
[Using Your Own Fine-Tuned Model](lora.md).

## Training the base model to act as an agent in your domain

An adapter teaches a fixed base model a text-to-text pattern (see
[above](#is-a-lora-adapter-the-right-tool)). Document search puts domain facts in
front of a general model at question time. Neither changes how well the base model
works as an agent: how reliably it calls tools over many turns and keeps to a
strict output format. To change that in an open model you can serve entirely on
the cluster, the base weights themselves must be retrained. That costs orders of
magnitude more than an adapter.

The biomedical agent in
[Biomni (*Science* 2026)](https://www.science.org/doi/10.1126/science.adz4351) is
the reference point. It supports two different conclusions.

Its main system needs no training at all. A strong general model (the paper
uses Claude without task-specific examples) drives the agent, with search over a
large curated biomedical data collection and code execution. If you want an agent
that is capable in your field, try this route first; see
[Agent responsibilities and risks](coding/agents.md). It is cheaper and keeps
improving as your data changes.

Its open-weights variant, Biomni-R0, is trained, from Qwen3-8B and a
Qwen3-family base, because the unmodified Qwen3 models struggle with multi-turn
tool use and strict formats. The recipe below is that variant's. It comes from the
supplement of the published *Science* paper and is not in the earlier bioRxiv
preprint. Use it when the open model itself must be the agent, with no outside
service involved.

### The two-phase recipe

Biomni-R0 is trained in two phases. The first imitates the best runs of a stronger
teacher model. The second is reinforcement learning. The numbers are from the
paper's supplement and are sized to its task; treat them as a starting point.

| Phase | What it does | Data | Settings (from the paper) |
|---|---|---|---|
| 1 — Supervised fine-tuning on selected runs | Updates every weight on expert runs, to teach the tool loop and the output format | 834 runs: for each task, generate 8 attempts with a strong teacher and keep the highest-scoring one | 4 epochs, batch size 16, learning rate 1e-5, cosine annealing |
| 2 — Reinforcement learning with Group Relative Policy Optimization (GRPO) | Improves the model on a group of attempts per prompt, scored by a task-correctness reward plus a formatting reward | 4447 samples | 1 epoch, batch size 32, 8 attempts per sample, learning rate 1e-6, cosine |

The paper's teacher is Claude-4-Sonnet, a hosted model. **Using it sends your task
prompts off the cluster**, which gives up the reason for keeping data on this
service. If your runs contain protected or unpublished data, generate them with a
strong local model instead: the served `qwen2.5_72B`, or `qwen3.5_122B` once it is
served. A weaker teacher gives a weaker result. If the data is public, an outside
teacher is fine.

### Compute

Training every weight of a 32-billion-parameter model does not fit on one GPU. The
weights, gradients, and Adam optimizer state together need roughly 16 bytes per
parameter, about 520 GB for a 32B model, before any working memory. The model is
therefore split across many GPUs. The paper's allocation, from its supplement:

| Model | GPUs | Parallelism when generating attempts | Parallelism when updating weights |
|---|---|---|---|
| Biomni-R0-8b | 8 × A100 | Model split 2 ways across GPUs | PyTorch FSDP + 4-way sequence parallel |
| Biomni-R0-32b | 16 × A100 | Model split 4 ways across GPUs | PyTorch FSDP + 4-way sequence parallel |

16 × A100-80GB is two full GPU nodes. This is a multi-node, multi-day job on your
own allocation. It does not run under ai-session and costs no service units;
Slurm bills your account directly, as with adapter training. Full reinforcement
learning on a 32B model has no cheap version. Without that budget, use an adapter
or document search.

### Tools

**Phase 1** is the [Step 3 script](#step-3-write-the-training-script) with the
`LoraConfig` removed, so every weight updates, and a library added that splits the
model across GPUs: DeepSpeed ZeRO-3 or PyTorch's Fully Sharded Data Parallel
(FSDP). Point `BASE` at a model you
have staged yourself, or at a served one such as
`/project/rcc/mehta5/vllm/models/Qwen3.8-27B`. Format each run with that model's
own chat template, as in the adapter example.

**Phase 2** needs groups of attempts per prompt, with separate parallelism for
generating attempts and for updating weights.
[verl](https://github.com/volcengine/verl) and
[OpenRLHF](https://github.com/OpenRLHF/OpenRLHF) implement this. They generate
attempts through vLLM with the model split across GPUs and update weights through
FSDP, which is the division in the compute table. Configure one of them with the
base model, your reward function, and the settings above. Do not write the
reinforcement-learning loop yourself.

### Serving what you trained

A fully retrained model is a new base model, not an adapter, so it is **not**
loaded with `--lora`. The service serves only models that are already on disk and
registered (`PHASE1_SERVED` in `ai-session/server.py`), and GPU nodes have no
internet access. To serve your model through ai-session, RCC staff must copy it
into the model store and register it, which they do on request (see the staging
note on the [home page](index.md#available-models)). Keep the tokenizer and chat
template with the model so it serves like the model it was trained from. Until it
is staged, you can serve it with your own vLLM on your own allocation.

## Getting help

Some questions cannot be answered in advance: which base to choose, how much data
you need, why an adapter underperforms. For those, and to ask for a packaged
training command, contact RCC staff; see
[the FAQ](faq.md#who-runs-this-and-how-do-i-get-help).
