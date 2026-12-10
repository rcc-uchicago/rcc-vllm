# GPU node inventory: Midway3 and Beagle3

This file lists every GPU node on the RCC Slurm cluster (Midway3 and Beagle3) by partition, with the GPU model each node actually carries, who may submit to it, and whether this project may use it. Its purpose is to stop the project guessing hardware from Slurm feature tags. A feature tag such as `a100` is a label typed in by an administrator; the GPU model below is taken from `nvidia-smi` output recorded in this project's job logs wherever such output exists, and is marked "feature only" where it does not.

Survey date: 2026-12-10. Read-only; no jobs were submitted to produce it.

Commands used:

```bash
sinfo -N -o "%N %P %f %G %c %m %t"            # GPU nodes: filter rows whose GRES contains gpu
sinfo -R -o "%N|%T|%E|%H"                     # down / drained reasons
scontrol show node <node>                     # features, Gres, State, Reason
scontrol show partition <p>                   # AllowAccounts, AllowQos, AllowGroups, Nodes
scontrol show reservation                     # node reservations
sacct -u mehta5 -S 2026-01-01 -X -o JobID,NodeList,Partition,Account,QOS,Start -P   # job id -> node
sacctmgr -nP show qos format=Name,Priority
grep -rE "NVIDIA (A100|A40|H100|H200|L40S)|Quadro RTX" \
    tools/.mrefresh-serve-*.log benchmark/ _scratch/ logs/ ai-session/logs/   # nvidia-smi evidence
```

Serve logs (`tools/.mrefresh-serve-<jobid>.log`) begin with `=== <date> node <host> serving ...` followed by `nvidia-smi --query-gpu=index,name,driver_version,memory.total` CSV, which is the source for model, driver and memory below. Benchmark logs (`benchmark/logs/bench_billing-<jobid>.out`) print the host and GPU name. Older May 2026 logs (`benchmark/bench-<tag>-<jobid>.log`) print only the GPU name; their node comes from `sacct`.

To refresh: rerun the commands above, update the State column and any node whose partition list changed, and add new evidence rows from any job logs newer than 2026-12-10. To verify a node with no evidence, use the job template in the last section.

## Summary by partition

Only partitions that contain GPU nodes are listed. The `test` partition spans nearly the whole cluster (including every node below); on 2026-12-10 it reported `State=DOWN AllowAccounts=none AllowQos=none Hidden=YES`, and CLAUDE.md forbids it for GPU work in any case.

| partition | nodes | GPU model | GPUs/node | memory/GPU | AllowAccounts (AllowQos) | this project |
|---|---|---|---|---|---|---|
| `pedramh-gpu` | midway3-0423 | H100 NVL (verified) | 4 | 94 GB (95830 MiB) | pi-pedramh (pedramh-gpu) | **yes** (default target) |
| `beagle3` | beagle3-0001..0022 | A100-PCIE-40GB (verified on 4 nodes) | 4 | 40 GB | 28 PI accounts incl. `rcc-staff`, `beagle3-exusers` (beagle3, beagle3-prio, ...) | **yes**, `--account=rcc-staff --qos=beagle3` |
| `beagle3` | beagle3-0023..0044 | A40 (verified on 7 nodes) | 4 | 45 GB (46068 MiB) | same | **yes**, same |
| `gpu` | midway3-0294 | A100-PCIE-40GB (verified) | 4 | 40 GB | ALL (gpu, debug) | **yes** |
| `gpu` | midway3-0277..0281 | V100 (feature only) | 4 | unknown | ALL (gpu, debug) | no (cc 7.0, excluded by CLAUDE.md) |
| `gpu` | midway3-0282..0286 | Quadro RTX 6000 (verified on 0282) | 4 | 24 GB | ALL (gpu, debug) | no (cc 7.5); 0282 only by the user's 2026-12-04 exception |
| `pedramh-gpu2` | midway3-0608 | H200 (feature only) | 4 | unknown | pi-pedramh, AllowGroups=tmp-pedramh-gpu2 (pedramh-gpu2) | no: H200, ask every time; mehta5 is not in `tmp-pedramh-gpu2` |
| `jevans-gpu` | midway3-0385, 0600, 0601 | H100 NVL; H200 | 4 | 94 GB; 141 GB | pi-jevans | no (ask first; H200 ask every time) |
| `lgagliardi-gpu` | midway3-0293 | A100 (feature only) | 4 | unknown | pi-lgagliardi | no (ask first) |
| `lgagliardi-gpu2` | midway3-0602, 0607 | H200 | 4 | 141 GB | pi-lgagliardi | no (H200, ask every time) |
| `gagalli-gpu` | midway3-0298, 0377, 0378 | V100 (0298, 2 GPUs); A100 80GB PCIe | 2 / 4 | unknown; 80 GB | pi-gagalli | no (ask first) |
| `gagalli-gpu2` | midway3-0603..0606 | H200 | 4 | 141 GB | pi-gagalli | no (H200, ask every time) |
| `schmidt-gpu` | midway3-0426, 0558, 0559 | H100 NVL; A100-SXM4-80GB | 4 | 94 GB; 80 GB | schmidt, pi-dfreedman | no (ask first) |
| `ai4s-hackathon` | midway3-0426, 0558, 0559 | as above | 4 | as above | ai4s-hackathon | no (ask first) |
| `depablo-gpu` | midway3-0295, 0299..0304, 0372 | Quadro RTX 6000; H100 | 4 | 24 GB; unknown | pi-depablo | no (ask first) |
| `sriesenfeld-gpu` | midway3-0432 | H100 (feature only) | 2 | unknown | pi-sriesenfeld | no (ask first) |
| `ssd-gpu` | midway3-0315 | A100-SXM4-40GB | 4 | 40 GB | ssd, ssd-stu | no (excluded; explicit exception only) |
| `andrewferguson-gpu` | midway3-0305, 0320, 0425 | RTX 6000; A30; L40S (feature only) | 4 | unknown | pi-andrewferguson | no (ask first) |
| `aettinger-gpu` | midway3-0296, 0306 | RTX 6000 (feature only) | 4 | unknown | pi-aettinger | no (ask first) |
| `vitelli-gpu` | midway3-0307 | RTX 6000 (feature only) | 4 | unknown | pi-vitelli | no (ask first) |
| `kicp-gpu` | midway3-0297 | V100 (feature only) | 4 | unknown | kicp | no (ask first) |
| `cd4dc-gpu` | midway3-0424 | L40S | 4 | unknown (48 GB nominal) | cd4dc | no (ask first) |
| `hcn1-gpu` | midway3-0427 | L40S (feature only) | 4 | unknown | pi-hcn1 | no (ask first) |
| `wilma-gpu` | midway3-0444 | L40S (feature only) | 2 | unknown | pi-wilma | no (ask first) |

`beagle3-bigmem[1-4]` carry no GPU GRES and are not listed.

## Per-node table

"Evidence" is the job id and date of the log that recorded `nvidia-smi` (or the GPU name printed by vLLM/the benchmark) on that node. Driver is the value in that log. Memory per GPU is `memory.total` from `nvidia-smi`. Several evidence jobs ran in the `test` partition before the 2026-08-20 rule change; they are cited as evidence only, not as precedent.

### Midway3

| node | partitions | feature | GPU model (evidence) | GPUs | mem/GPU | CPUs | RAM (MB) | driver | state 2026-12-10 | evidence |
|---|---|---|---|---|---|---|---|---|---|---|
| midway3-0277 | gpu, test | v100 | V100 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0278 | gpu, test | v100 | V100 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0279 | gpu, test | v100 | V100 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0280 | gpu, test | v100 | V100 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0281 | gpu, test | v100 | V100 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0282 | gpu, test | rtx6000 | Quadro RTX 6000, cc 7.5 | 4 | 24576 MiB | 48 | 184320 | 535.216.03 at probe; CUDA 13.0 driver installed 2026-12-04 (version not yet logged) | down$ "Not responding" since 2026-12-10 09:55; reservation `mehta5_206` (MAINT, to 2027-12-04) | job 53544135 `rtx-probe`, 2026-08-19 (`_scratch/.rtx-probe-53544135.log`) |
| midway3-0283 | gpu, test | rtx6000 | RTX 6000 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0284 | gpu, test | rtx6000 | RTX 6000 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0285 | gpu, test | rtx6000 | RTX 6000 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0286 | gpu, test | rtx6000 | RTX 6000 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0293 | lgagliardi-gpu, test | a100 | A100 | 4 | ? | 48 | 384000 | ? | drained: "DIMM 24 UE, disabled at POST - pending replacement (SYSOPS-1106)", 2026-12-10 12:40 | feature only, not verified |
| midway3-0294 | gpu, test | a100 | NVIDIA A100-PCIE-40GB, cc 8.0 | 4 | 40960 MiB | 48 | 384000 | 535.216.03 | mix | jobs 50383949 (2026-06-02), 53030556 and 53041215 (2026-08-04), 53542132 (2026-08-20) |
| midway3-0295 | depablo-gpu, test | rtx6000 | Quadro RTX 6000, cc 7.5 | 4 | ? | 48 | 184320 | ? | mix | jobs 49994303, 49996186 (2026-05-21), `benchmark/bench-rtx6000-*.log` |
| midway3-0296 | aettinger-gpu, test | rtx6000 | RTX 6000 | 4 | ? | 48 | 184320 | ? | idle | feature only, not verified |
| midway3-0297 | kicp-gpu, test | v100 (gold-5218) | V100 | 4 | ? | 32 | 184320 | ? | idle | feature only, not verified |
| midway3-0298 | gagalli-gpu, test | v100 | V100 | 2 | ? | 48 | 384000 | ? | idle | feature only, not verified |
| midway3-0299 | depablo-gpu, test | rtx6000 | RTX 6000 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0300 | depablo-gpu, test | rtx6000 | RTX 6000 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0301 | depablo-gpu, test | rtx6000 | RTX 6000 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0302 | depablo-gpu, test | rtx6000 | RTX 6000 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0303 | depablo-gpu, test | rtx6000 | RTX 6000 | 4 | ? | 48 | 184320 | ? | idle | feature only, not verified |
| midway3-0304 | depablo-gpu, test | rtx6000 | RTX 6000 | 4 | ? | 48 | 184320 | ? | idle | feature only, not verified |
| midway3-0305 | andrewferguson-gpu, test | rtx6000 | RTX 6000 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0306 | aettinger-gpu, test | rtx6000 | RTX 6000 | 4 | ? | 48 | 184320 | ? | idle | feature only, not verified |
| midway3-0307 | vitelli-gpu, test | rtx6000 | RTX 6000 | 4 | ? | 48 | 184320 | ? | mix | feature only, not verified |
| midway3-0315 | ssd-gpu, test | a100 | NVIDIA A100-SXM4-40GB, cc 8.0 | 4 | 40960 MiB | 32 | 256000 | 535.216.03 | alloc | jobs 53057093, 53057094, 53083190 (2026-08-05) |
| midway3-0320 | andrewferguson-gpu, test | a30 (GRES `gpu:a30:4`) | A30 | 4 | ? | 32 | 257464 | ? | mix | feature only, not verified |
| midway3-0372 | depablo-gpu, test | H100 | H100 | 4 | ? | 32 | 515633 | ? | idle | feature only, not verified (13 jobs ran there in 2026; no log retained) |
| midway3-0377 | gagalli-gpu, test | A100 | NVIDIA A100 80GB PCIe, cc 8.0 | 4 | 81920 MiB | 32 | 515505 | 535.216.03 | mix | jobs 50384019 (2026-06-02), 53540552 (2026-08-19) |
| midway3-0378 | gagalli-gpu, test | A100 | NVIDIA A100 80GB PCIe, cc 8.0 | 4 | 81920 MiB | 32 | 515505 | 535.216.03 | mix | jobs 53539313, 53539504 (2026-08-19) |
| midway3-0385 | jevans-gpu, test | H100 | NVIDIA H100 NVL | 4 | ? | 32 | 515511 | ? | mix | jobs 49994295, 49996187 (2026-05-21), `benchmark/bench-h100-*.log` |
| midway3-0423 | pedramh-gpu, test | H100 | NVIDIA H100 NVL, cc 9.0 | 4 | 95830 MiB | 32 | 515633 | 535.216.03 | idle | jobs 53538328 (2026-08-19), 53742253 (2026-08-20), and 9 others |
| midway3-0424 | cd4dc-gpu, test | L40S | NVIDIA L40S | 4 | ? | 32 | 515639 | ? | mix | job 49994302 (2026-05-21), `benchmark/bench-l40s-49994302.log` |
| midway3-0425 | andrewferguson-gpu, test | L40S | L40S | 4 | ? | 32 | 515639 | ? | mix | feature only, not verified |
| midway3-0426 | schmidt-gpu, ai4s-hackathon, test | H100 | NVIDIA H100 NVL | 4 | ? | 32 | 515639 | ? | idle | job 50401160 (2026-06-02) |
| midway3-0427 | hcn1-gpu, test | L40S (1024g) | L40S | 4 | ? | 32 | 1031735 | ? | idle | feature only, not verified |
| midway3-0432 | sriesenfeld-gpu, test | H100 (Gold-6448Y) | H100 | 2 | ? | 48 | 1031807 | ? | idle | feature only, not verified |
| midway3-0444 | wilma-gpu, test | L40S (Gold-6442Y) | L40S | 2 | ? | 48 | 515711 | ? | idle | feature only, not verified |
| midway3-0558 | schmidt-gpu, ai4s-hackathon, test | A100 | NVIDIA A100-SXM4-80GB, cc 8.0 | 4 | 81920 MiB | 32 | 515633 | 535.216.03 | idle | job 53544339 (2026-08-19) |
| midway3-0559 | schmidt-gpu, ai4s-hackathon, test | A100 | A100 | 4 | ? | 32 | 515633 | ? | idle | feature only, not verified |
| midway3-0600 | jevans-gpu, test | H200 (epyc-9335) | NVIDIA H200, cc 9.0 | 4 | 143771 MiB | 64 | 773604 | 535.216.03 | mix | jobs 53107910, 53107911, 53108035 (2026-08-05) |
| midway3-0601 | jevans-gpu, test | H200 (epyc-9335) | NVIDIA H200 | 4 | 143771 MiB | 64 | 773618 | 535.216.03 | idle | jobs 53061901 (2026-08-05), 53080066 (2026-08-05) |
| midway3-0602 | lgagliardi-gpu2, test | H200 (gold-6542Y) | NVIDIA H200 | 4 | 143771 MiB | 48 | 1031795 | 535.216.03 | mix | jobs 53061850 (2026-08-05), 53496745 (2026-08-18) |
| midway3-0603 | gagalli-gpu2, test | H200 | H200 | 4 | ? | 48 | 1031795 | ? | mix | feature only, not verified |
| midway3-0604 | gagalli-gpu2, test | H200 | H200 | 4 | ? | 48 | 1031795 | ? | mix | feature only, not verified |
| midway3-0605 | gagalli-gpu2, test | H200 | NVIDIA H200 | 4 | 143771 MiB | 48 | 1031795 | 535.216.03 | mix | jobs 50399550 (2026-06-02), 53446027 (2026-08-17), and 6 others |
| midway3-0606 | gagalli-gpu2, test | H200 | NVIDIA H200 | 4 | 143771 MiB | 48 | 1031795 | 535.216.03 | mix | jobs 53108099, 53117506 (2026-08-06) |
| midway3-0607 | lgagliardi-gpu2, test | H200 (epyc-9335, 1512g) | H200 | 4 | ? | 64 | 1547746 | ? | mix | feature only, not verified |
| midway3-0608 | pedramh-gpu2, test | H200 (epyc-9335, 1512g) | H200 | 4 | ? | 64 | 1547746 | ? | idle | feature only, not verified |

### Beagle3

All 44 nodes: features `gold-6346,256g,<gpu>`, GRES `gpu:4`, 32 CPUs, 256000 MB RAM, partitions `beagle3` and `test`. Nodes not listed individually are `alloc` or `mix` and have no evidence (feature only, not verified).

| node | feature | GPU model (evidence) | mem/GPU | driver | state 2026-12-10 | evidence |
|---|---|---|---|---|---|---|
| beagle3-0001 | a100 | NVIDIA A100-PCIE-40GB, cc 8.0 | 40960 MiB | 535.216.03 | alloc | jobs 53542133 (2026-08-19), 64943677 (2026-12-10) |
| beagle3-0007 | a100 | NVIDIA A100-PCIE-40GB | ? | ? | alloc | job 49994297 (2026-05-21) |
| beagle3-0010 | a100 | NVIDIA A100-PCIE-40GB | ? | ? | mix | job 53707470 (2026-08-20) |
| beagle3-0013 | a100 | NVIDIA A100-PCIE-40GB | ? | ? | alloc | job 49970989 (2026-05-21) |
| beagle3-0016 | a100 | NVIDIA A100-PCIE-40GB | 40960 MiB | 535.216.03 | alloc | job 53586878 (2026-08-19) |
| beagle3-0017 | a100 | A100 | ? | ? | draining: "Low RealMemory" since 2026-11-17 | feature only, not verified |
| beagle3-0002..0006, 0008, 0009, 0011, 0012, 0014, 0015, 0018..0022 | a100 | A100 | ? | ? | alloc / mix | feature only, not verified |
| beagle3-0024 | a40 | NVIDIA A40, cc 8.6 | 46068 MiB | 535.216.03 | alloc | job 53738460 (2026-08-20) |
| beagle3-0025 | a40 | A40 | ? | ? | down*+drain: "maintenance" since 2026-08-27 | feature only, not verified |
| beagle3-0026 | a40 | NVIDIA A40 | ? | ? | alloc | job 49994298 (2026-05-21) |
| beagle3-0027 | a40 | NVIDIA A40 | 46068 MiB | 535.216.03 | alloc | job 59847674 (2026-10-01) |
| beagle3-0029 | a40 | NVIDIA A40 | 46068 MiB | 535.216.03 | alloc | job 53539505 (2026-08-19) |
| beagle3-0031 | a40 | NVIDIA A40 | ? | ? | alloc | job 53710675 (2026-08-20) |
| beagle3-0035 | a40 | NVIDIA A40 | 46068 MiB | 535.216.03 | alloc | job 53742254 (2026-08-20) |
| beagle3-0038 | a40 | NVIDIA A40 | 46068 MiB | 535.216.03 | alloc | job 53586877 (2026-08-19) |
| beagle3-0041 | a40 | NVIDIA A40 | 46068 MiB | 535.216.03 | mix | job 53545332 (2026-08-19) |
| beagle3-0023, 0028, 0030, 0032..0034, 0036, 0037, 0039, 0040, 0042..0044 | a40 | A40 | ? | ? | alloc / mix | feature only, not verified |

Every driver recorded in any log is 535.216.03, the most recent being beagle3-0001 on 2026-12-10. The only node known to have moved off 535 is midway3-0282 (CUDA 13.0 driver, 2026-12-04, per the project notes; not yet confirmed by a logged `nvidia-smi`).

## Compute capability and what it means for this service

| GPU | architecture | compute capability | bf16 | Marlin 4-bit (AWQ/GPTQ) | FP8 |
|---|---|---|---|---|---|
| V100 | Volta | 7.0 | no | no | no |
| Quadro RTX 6000 | Turing | 7.5 | no (fp16 only; vLLM refuses bf16, `benchmark/vllm-server-49994303.log`) | no | no |
| A100 (all variants), A30 | Ampere | 8.0 | yes | yes | no native FP8 |
| A40 | Ampere | 8.6 | yes | yes | no native FP8 |
| L40S | Ada | 8.9 | yes | yes | FP8 tensor cores present; not used by this project |
| H100 NVL, H200 | Hopper | 9.0 | yes | yes | yes |

Consequences: bf16 checkpoints and the Marlin 4-bit kernels that serve the AWQ models need compute capability 8.0 or higher, so the V100 and RTX 6000 nodes cannot serve the registered models except in fp16 and without 4-bit Marlin. FP8 checkpoints (for example GLM-5.2-FP8) are planned for Hopper (9.0) only: within the allowlist that is midway3-0423. Any H200 run requires asking the user each time.

## Mismatches and open questions

Items 2, 3, 5, 6 and 9 were corrected in CLAUDE.md on 2026-12-10 (H100 NVL, H200 list and guard `[0600-0608]`, beagle3 accounts, V100/RTX 6000 split, missing nodes). They are kept here as the record of what was found.

1. **midway3-0294 (partition `gpu`): A40 or A100?** The user believes it has an A40. Slurm tags it `a100` (`gold-6248r,384g,a100`), and four jobs recorded `NVIDIA A100-PCIE-40GB, 535.216.03, 40960 MiB`, cc (8, 0): 50383949 (2026-06-02), 53030556 and 53041215 (2026-08-04), 53542132 (2026-08-20). Every piece of evidence says A100 40GB PCIe. The newest is 112 days old; hardware may have been swapped since. It needs a fresh check with the template below before anything depends on it.
2. **midway3-0423 is H100 NVL, 94 GB, not "H100 80GB".** CLAUDE.md calls it "4x H100 80GB". `nvidia-smi` reports `NVIDIA H100 NVL, 95830 MiB` in eleven logged jobs (for example 53742253, 2026-08-20). The same model was recorded on midway3-0385 and 0426.
3. **H200 node list in CLAUDE.md is incomplete.** CLAUDE.md named midway3-0600..0606 and the guard `--exclude=midway3-[0600-0606]`. Slurm also has H200 nodes midway3-0607 (`lgagliardi-gpu2`) and midway3-0608 (`pedramh-gpu2`), which that guard did not cover.
4. **midway3-0608 is an H200 node in a pi-pedramh partition.** `pedramh-gpu2` allows account pi-pedramh but also requires Unix group `tmp-pedramh-gpu2`, and mehta5 is not in that group (`id -Gn`). It is not usable today, and as an H200 it would need the user's per-job approval regardless.
5. **`beagle3-users` is not an allowed account on `beagle3`.** CLAUDE.md says "`rcc-staff` or `beagle3-users`". The partition's AllowAccounts lists `rcc-staff` and `beagle3-exusers` but not `beagle3-users`, although mehta5 holds a `beagle3-users` association. All 46 of this user's `beagle3` jobs since 2026-01-01 used `rcc-staff`; 41 of them ran under `beagle3-prio` (priority 100000000 vs 0 for `beagle3`, confirmed by `sacctmgr show qos`), which CLAUDE.md now forbids.
6. **CLAUDE.md groups 0277..0286 as "V100, RTX6000 ... (cc 7.5)".** Per Slurm, 0277..0281 are V100 (cc 7.0) and 0282..0286 are RTX 6000 (cc 7.5). Only 0282 is verified (Quadro RTX 6000, job 53544135).
7. **Feature tags do not distinguish A100 variants.** Under the same `a100`/`A100` tag the logs show A100-PCIE-40GB (beagle3, 0294), A100-SXM4-40GB (0315), A100 80GB PCIe (0377, 0378) and A100-SXM4-80GB (0558). Memory per GPU must be read from `nvidia-smi`, not inferred from the tag.
8. **Feature case and GRES typing are inconsistent.** Older nodes use lowercase (`a100`, `v100`, `rtx6000`), newer ones uppercase (`A100`, `H100`, `H200`, `L40S`). `--constraint` matching is case-sensitive. Only midway3-0320 has a typed GRES (`gpu:a30:4`); everywhere else `--gres=gpu:<type>:N` will not match.
9. **Ownership notes CLAUDE.md does not carry.** midway3-0426, 0558 and 0559 are also in the `ai4s-hackathon` partition. CLAUDE.md does not list the L40S nodes (0424, 0425, 0427, 0444), the A30 node (0320), the ssd A100 node (0315), or the group-owned RTX 6000/V100 nodes (0295..0307, 0297, 0298). All of these are group-owned and fall under "ask first".
10. **Node states that affect planning.** midway3-0282 is `down$`, "Not responding" since 2026-12-10 09:55, inside the MAINT reservation `mehta5_206`; jobs 64539361, 64539533 and 64541022 are pending for it. midway3-0293 is drained for a failed DIMM (SYSOPS-1106). beagle3-0017 is draining ("Low RealMemory"); beagle3-0025 has been down for maintenance since 2026-08-27.
11. **Not determined.** The memory per GPU and driver for every "feature only" node; V100 memory (16 GB or 32 GB); whether midway3-0282's new driver is R580 and its exact version; the GPU model of the H100 nodes 0372 and 0432, and of the L40S nodes other than 0424.

## How to verify a node's GPU

The job below takes about a minute and prints one `nvidia-smi` line per GPU. This is documentation only: it was not run for this survey. Use only the allowlisted targets: `gpu` (midway3-0294), `beagle3` with `--qos=beagle3`, or `pedramh-gpu` (midway3-0423). Never `test`.

```bash
# midway3-0294 on the open gpu partition (the open A40-vs-A100 question)
sbatch --job-name=mrefresh-nest-gpucheck \
       --partition=gpu --account=rcc-staff --qos=gpu \
       --nodelist=midway3-0294 --exclude=midway3-[0600-0608],midway3-0315 \
       --gres=gpu:1 --cpus-per-task=1 --mem=2G --time=00:02:00 \
       --output=/project/rcc/mehta5/vllm/_scratch/gpucheck-%j.out \
       --wrap='echo "node $(hostname) $(date -Is)"; nvidia-smi --query-gpu=index,name,driver_version,memory.total,compute_cap --format=csv,noheader'

# a beagle3 node: replace the partition line with
#   --partition=beagle3 --account=rcc-staff --qos=beagle3 --nodelist=beagle3-00NN
# midway3-0423: --partition=pedramh-gpu --account=pi-pedramh --qos=pedramh-gpu --nodelist=midway3-0423
```

After it finishes, record the output line, job id and date in the per-node table and check `squeue -u $USER` for leftovers. With `--gres=gpu:1` the job sees one GPU, which is enough to name the model; use `--gres=gpu:4` to confirm all four are identical.
