# shellcheck shell=bash
# gpu_stack.sh -- pick the serving stack from the node actually allocated (source inside a job).
#
#   source tools/gpu_stack.sh            # exports GPU_STACK_* and prints one summary line
#   source tools/gpu_stack.sh --apply    # also exports VLLM_USE_DEEP_GEMM/VLLM_MOE_USE_DEEP_GEMM
#
# Why: the env used to be fixed at SUBMIT time (vllm-serve-cu129 everywhere) because driver
# 535 (CUDA 12.2) cannot run CUDA-13 wheels ("driver too old, found 12020", jobs 52973706 /
# 52973737). With an R580 / CUDA 13.0 driver on some nodes (midway3-0282 first, 2026-12-04)
# the stock PyPI vLLM 0.26.0 cu130 wheel runs natively, so the choice has to be made on the
# node, where the driver and GPU are known. The launcher cannot know them on the login node.
#
# Decisions (each from a measured or documented constraint):
#   GPU_STACK_ENV     cu130 if driver CUDA >= 13.0 AND cc >= 7.5, else cu129.
#                     cc >= 7.5 because neither 0.26.0 wheel ships sm_70 SASS and CUDA 13 dropped
#                     sm_70 compilation, so a V100 on R580 must still not get cu130.
#   GPU_STACK_DTYPE   half on cc < 8.0 (no bf16 on Turing/Volta), auto otherwise.
#   GPU_STACK_DEEP_GEMM_OK
#                     1 only on driver CUDA >= 13.0 AND cc >= 9.0. DeepGEMM is an sm90/sm100 FP8
#                     JIT, disabled since it failed on 535 with "Failed to load CUDA driver API".
#                     --apply still keeps it OFF unless GPU_STACK_ALLOW_DEEP_GEMM=1, because
#                     re-enabling it on an R580 Hopper node has not been measured yet.
#
# Override with GPU_STACK_FORCE_ENV=cu129|cu130.

_gs_q() { nvidia-smi --query-gpu="$1" --format=csv,noheader -i 0 2>/dev/null | head -1 | tr -d ' '; }

GPU_STACK_DRIVER="$(_gs_q driver_version)"
GPU_STACK_CC="$(_gs_q compute_cap)"
# CUDA version the driver supports, from the nvidia-smi banner ("CUDA Version: 13.0").
GPU_STACK_DRIVER_CUDA="$(nvidia-smi 2>/dev/null | grep -oP 'CUDA Version:\s*\K[0-9.]+' | head -1)"

_gs_ge() { [ -n "$1" ] && awk -v a="$1" -v b="$2" 'BEGIN{split(a,x,".");split(b,y,".");exit !((x[1]>y[1])||(x[1]==y[1]&&x[2]>=y[2]))}'; }

if _gs_ge "$GPU_STACK_DRIVER_CUDA" 13.0 && _gs_ge "$GPU_STACK_CC" 7.5; then
  GPU_STACK_ENV=cu130
else
  GPU_STACK_ENV=cu129
fi
[ -n "${GPU_STACK_FORCE_ENV:-}" ] && GPU_STACK_ENV="$GPU_STACK_FORCE_ENV"

if _gs_ge "$GPU_STACK_CC" 8.0; then GPU_STACK_DTYPE=auto; else GPU_STACK_DTYPE=half; fi
if _gs_ge "$GPU_STACK_DRIVER_CUDA" 13.0 && _gs_ge "$GPU_STACK_CC" 9.0; then
  GPU_STACK_DEEP_GEMM_OK=1
else
  GPU_STACK_DEEP_GEMM_OK=0
fi

case "$GPU_STACK_ENV" in
  cu130) GPU_STACK_ENV_PATH=/project/rcc/mehta5/conda-envs/vllm-serve-cu130 ;;
  *)     GPU_STACK_ENV_PATH=/project/rcc/mehta5/conda-envs/vllm-serve-cu129 ;;
esac

export GPU_STACK_DRIVER GPU_STACK_DRIVER_CUDA GPU_STACK_CC GPU_STACK_ENV GPU_STACK_ENV_PATH \
       GPU_STACK_DTYPE GPU_STACK_DEEP_GEMM_OK

if [ "${1:-}" = "--apply" ]; then
  if [ "$GPU_STACK_DEEP_GEMM_OK" = 1 ] && [ "${GPU_STACK_ALLOW_DEEP_GEMM:-0}" = 1 ]; then
    export VLLM_USE_DEEP_GEMM=1 VLLM_MOE_USE_DEEP_GEMM=1
  else
    export VLLM_USE_DEEP_GEMM=0 VLLM_MOE_USE_DEEP_GEMM=0
  fi
fi

echo "[gpu_stack] driver=${GPU_STACK_DRIVER:-?} (CUDA ${GPU_STACK_DRIVER_CUDA:-?}) cc=${GPU_STACK_CC:-?} -> env=${GPU_STACK_ENV} dtype=${GPU_STACK_DTYPE} deep_gemm_ok=${GPU_STACK_DEEP_GEMM_OK}" >&2
unset -f _gs_q _gs_ge
