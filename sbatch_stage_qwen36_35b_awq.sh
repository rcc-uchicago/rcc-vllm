#!/bin/bash
#SBATCH --job-name=hf-stage-qwen36-35b-awq
#SBATCH --partition=build
#SBATCH --account=rcc-staff
#SBATCH --qos=build
#SBATCH --time=04:00:00
#SBATCH --cpus-per-task=8
#SBATCH --mem=32G
#SBATCH --output=/project/rcc/mehta5/vllm/models/.stage-qwen36-35b-awq-%j.log

# Stage QuantTrio/Qwen3.6-35B-A3B-AWQ (25.5 GB, AWQ int4, group size 128) so that
# Qwen3.6-35B-A3B fits on ONE A100 40GB. Attention, linear attention, shared expert,
# router gate, layer 0 and the vision tower are left in bf16 by the quantizer.
# No official 4-bit checkpoint exists (Qwen publishes FP8 only, 37.5 GB, which does
# not leave room for a KV cache on 40 GB). NVFP4 builds are excluded: Ampere has no
# FP4 units and the NVFP4 Marlin path failed on driver 535 (job 53069684).
# Build partition, CPU only, no billing.

set -u
cd /project/rcc/mehta5/vllm
echo "=== $(date '+%F %T') staging QuantTrio/Qwen3.6-35B-A3B-AWQ ==="
tools/stage_model_bg.sh QuantTrio/Qwen3.6-35B-A3B-AWQ /project/rcc/mehta5/vllm/models/Qwen3.6-35B-A3B-AWQ
rc=$?
echo "=== $(date '+%F %T') stage finished rc=$rc ==="
exit $rc
