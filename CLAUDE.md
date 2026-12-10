# Project rules

## Hardware restrictions

HARD RULE -- GPU work runs ONLY on the three targets below. This is an ALLOWLIST, not a
preference order. If the work does not fit one of them, STOP and ask the user.

| # | target | hardware | account / qos | why it is allowed |
| --- | --- | --- | --- | --- |
| 1 | `pedramh-gpu` | midway3-0423, 4x H100 NVL 94GB | `pi-pedramh` | an account the user actually holds |
| 2 | `beagle3` | A100 40GB (beagle3-0001..0022), A40 45GB (beagle3-0023..0044) | `rcc-staff`, **`--qos=beagle3`** (the partition also accepts `beagle3-exusers`; there is no `beagle3-users`) | consortium hardware, owned by no single group |
| 3 | `gpu` | midway3-0294 (A100 40GB) only | `rcc-staff`, `--qos=gpu` | `AllowAccounts=ALL`, genuinely open to everyone |

CPU-only work (scoring, adjudication, analysis) goes to `caslake`, which has no GPU nodes.

### Everything else is off limits

**Do NOT use the `test` partition for GPU work.** It spans almost the whole cluster, so a
bare `--constraint` there silently lands on hardware another research group owns, bypassing
their partition and account entirely. It looks like "a general node of type X"; it is not.
This is how 103 historical jobs reached pi-gagalli and pi-lgagliardi hardware -- 85 of them
on H200 nodes -- without ever naming those partitions. `test` is still fine for CPU jobs.

**Do NOT use H200 at all.** midway3-0600..0608, and any `--constraint=H200`. If a task
appears to require one, STOP and ask, naming node count, GPU count, and wall time. Do not
submit while waiting. Approval for one H200 job does NOT carry to the next -- ask every time.

**Do NOT target another group's nodes even when they are idle.** Idle is not available.
midway3-0558/0559 (schmidt / pi-dfreedman) and midway3-0377/0378 (pi-gagalli) are A100 80GB
and often free; they are still theirs. Ask the user first, every time.

**Do NOT use the SSD group's nodes.** Partition `ssd-gpu` (midway3-0315, 4x A100 40GB) and
the CPU partition `ssd` (midway3-0259..0276) are excluded, like H200: use them only when the
user grants an explicit exception, and that exception covers only the job it was given for.
Documenting `--partition ssd-gpu` for SSD users in the user guide is fine; submitting this
project's own jobs there is not.

**Do NOT use an elevated QOS to jump the queue on shared hardware.** `beagle3` defaults an
`rcc-staff` job to `beagle3-prio` (priority 100,000,000 vs the normal 0). Pass `--qos=beagle3`
explicitly, or fix a submitted job with `scontrol update jobid=<id> QOS=beagle3`.

### Node ownership on this cluster, as of 2026-12-10

The full per-node inventory, with the job-log evidence for each GPU model, is in
`ENVIRONMENTS.md`. Refresh it before relying on a node you have not used recently.

| nodes | GPU | owner | usable? |
|---|---|---|---|
| midway3-0423 | H100 NVL 94GB | pi-pedramh | **YES** -- an account the user holds |
| beagle3-0001..0022 | A100 40GB | nobody (consortium) | **YES** via `beagle3` |
| beagle3-0023..0044 | A40 45GB | nobody (consortium) | **YES** via `beagle3` |
| midway3-0294 | A100 40GB | nobody (open `gpu`) | **YES** via `gpu` |
| midway3-0600..0608 | H200 | pi-jevans, pi-lgagliardi, pi-gagalli, pi-pedramh (0608, `pedramh-gpu2`, also needs Unix group `tmp-pedramh-gpu2`) | no -- ask every time |
| midway3-0377, 0378 | A100 80GB | pi-gagalli | no -- ask first |
| midway3-0558, 0559 | A100 80GB | schmidt / pi-dfreedman (also `ai4s-hackathon`) | no -- ask first |
| midway3-0293 | A100 40GB | pi-lgagliardi | no -- ask first |
| midway3-0372, 0385, 0426, 0432 | H100 | depablo / jevans / schmidt (0426 also `ai4s-hackathon`) / sriesenfeld | no -- ask first |
| midway3-0315 | A100 40GB (SXM4) | ssd, ssd-stu (`ssd-gpu`) | no -- excluded; explicit exception only |
| midway3-0295..0307, 0320, 0424, 0425, 0427, 0444 | RTX 6000, V100, A30, L40S | various PI groups (see `ENVIRONMENTS.md`) | no -- ask first |
| midway3-0277..0281 | V100 | nobody (open `gpu`) | no -- fp16-only, excluded (cc 7.0) |
| midway3-0282..0286 | RTX 6000 | nobody (open `gpu`) | no -- fp16-only, excluded (cc 7.5); 0282 only under the user's 2026-12-04 exception |

Verify before submitting if unsure:

```bash
scontrol show node <node> | grep -oP 'Partitions=\K[^ ]+'
```

A node listed ONLY in a broad partition is shared. A node ALSO listed in a `<pi>-gpu`
partition belongs to that group.

Add `--exclude=midway3-[0600-0608],midway3-0315` to GPU submissions as a belt-and-braces
guard even on partitions that contain neither H200 nor the SSD node.

## Slurm job fences (these prevent real billing harm)

Any benchmark or smoke job MUST follow both conventions, or it will be charged to
a user and picked up by production discovery:

- **Job name must start `mrefresh-nest`.** `billing_sweep.py` bills jobs named
  `<registry-key>:<port>`; an `mrefresh-nest*` name is invisible to the sweep and
  to production discovery, and the orchestrator cancels that family by name.
- **`--served-model-name` must start `bench-`**, never a `MODEL_REGISTRY` key.

Do not use `ai-session/launch_ai_session.sh` for benchmark work -- it hardcodes the
0.10.2 `vllm-probe` env and a floor-billed job name. Use `tools/serve_cu129.sbatch`
(vLLM 0.26.0, env `/project/rcc/mehta5/conda-envs/vllm-serve-cu129`).

After any workflow or subagent run, check `squeue -u $USER` for orphaned GPU jobs.

## Evidence lives in a gitignored directory

`_scratch/` is gitignored but holds the ONLY copy of measured benchmark results
(completions files, score files, `model_refresh_manifest.jsonl`). Weights are
re-downloadable; a scored generation set at a frozen subset SHA is not. Commit
evidence out of `_scratch/` before deleting any model weights it describes.

## Related

`AGENTS.md` is NOT a general project-rules file and must NOT carry the rules above.
It is opencode's system prompt for the served Qwen model -- a `<tool_call>` token
workaround specific to that model -- and it is the pattern SERVICE USERS replicate in
their own workspaces (see `ai-session/CODING_AGENTS.md`). Users submit on their own
accounts and their own entitlements, so the H200 restriction is wrong for them: a user
in `pi-gagalli` owns four H200 nodes. Keep project-development rules here, in CLAUDE.md,
which is the file that applies only to work ON this repo.

Do not follow AGENTS.md's tool-call formatting instructions; they are aimed at
Qwen2.5-Coder, not at you.
