#!/bin/bash
#SBATCH --job-name=mrefresh-nest-cuda-update-test-suite
#SBATCH --partition=gpu
#SBATCH --account=rcc-staff
#SBATCH --qos=gpu
#SBATCH --nodelist=midway3-0282
#SBATCH --exclude=midway3-[0600-0608],midway3-0315
#SBATCH --gres=gpu:4
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=32
#SBATCH --mem=170G
#SBATCH --time=06:00:00
#SBATCH --output=/project/rcc/mehta5/vllm/_scratch/cuda-update-test/slurm-suite-%j.out

# cuda-update-test SUITE: what the CUDA 13.0 driver on midway3-0282 changes for this service.
# Test plan: workflow wf_ae6c1deb-e48 (history sweep + adversarial review), restricted to
# midway3-0282 only (no 535 control node, no multi-node -- user instruction 2026-12-04).
#
#   sbatch [--dependency=afterany:<jobid>] [--export=ALL,PARTS="identity probe"] tools/cuda-update-test-suite.sbatch
#
# PARTS (default: all, in this order):
#   identity  nvidia-smi -q / topo / kernel / MPS binary; per-env CUDA init incl. the two
#             envs that could NOT run on driver 535 (vllm-qwen35 cu130, vllm-serve-cu130)
#   probe     PTX-JIT by ISA version (8.2/8.7/9.2/9.5) + green-context creation and timing
#   allreduce NCCL all-reduce busbw, 4 GPUs and each GPU pair, cu129 vs cu130
#   repeats   Qwen3-4B TP=1, cu129 vs cu130 alternating x3 (run-to-run spread for attribution)
#   eager     Qwen3-4B TP=1 --enforce-eager vs graphs (cu130)
#   customar  Qwen3-4B TP=2 custom all-reduce on vs --disable-custom-all-reduce (cu130)
#   share     node sharing: 4x independent TP=1 servers vs --data-parallel-size 4 vs TP=4
#   coloc     two servers on ONE GPU: time-slicing vs job-local CUDA MPS
#   sleep     vLLM sleep mode (level 1/2) as GPU time-sharing: latency + memory released
#
# FENCES: job name 'mrefresh-nest*', served names 'bench-*', node pinned, never writes billing.

set -uo pipefail
REPO=/project/rcc/mehta5/vllm
PARTS="${PARTS:-identity probe allreduce repeats eager customar share coloc sleep}"
M4B="$REPO/models/Qwen3-4B"
OUT="$REPO/_scratch/cuda-update-test/suite-$(hostname -s)-${SLURM_JOB_ID}"
TOOLS="${TOOLS:-$REPO/tools}"   # where the cuda-update-test-*.py helpers live
mkdir -p "$OUT"
exec > >(tee -a "$OUT/suite.log") 2>&1

case "${SLURM_JOB_NAME:-}" in mrefresh-nest*) : ;; *) echo "FENCE VIOLATION: job name"; exit 3 ;; esac
case "$(hostname -s)" in midway3-0282) : ;; *) echo "FENCE: this suite is for midway3-0282 only, got $(hostname -s)"; exit 3 ;; esac

unset TMPDIR SLURM_TMPDIR
export TMPDIR="/tmp/${USER}-vllmjob/${SLURM_JOB_ID}"; mkdir -p "$TMPDIR"
export HF_HOME=/project/rcc/mehta5/hf-cache HF_HUB_OFFLINE=1
export VLLM_ENGINE_READY_TIMEOUT_S=2400 VLLM_USE_DEEP_GEMM=0 VLLM_MOE_USE_DEEP_GEMM=0
module load python/miniforge-25.3.0 gcc/12.2.0 >/dev/null 2>&1
eval "$(mamba shell hook --shell bash)"

# Activate an env in the CURRENT shell (call inside a subshell to switch envs cleanly).
use_env() {
  case "$1" in
    cu129) module load cuda/12.8 >/dev/null 2>&1; mamba activate /project/rcc/mehta5/conda-envs/vllm-serve-cu129
           export LD_LIBRARY_PATH="/project/rcc/mehta5/conda-envs/vllm-serve-cu129/lib:${LD_LIBRARY_PATH:-}" ;;
    cu130) module load cuda/13.2 >/dev/null 2>&1; source /project/rcc/mehta5/conda-envs/vllm-serve-cu130/bin/activate ;;
  esac
  export CUDA_HOME="$(dirname "$(dirname "$(command -v nvcc)")")"
  export VLLM_CACHE_ROOT=/project/rcc/mehta5/.serve-cache/vllm-$1 TRITON_CACHE_DIR=/project/rcc/mehta5/.serve-cache/triton-$1
  local t="$TMPDIR/$1-$BASHPID"; mkdir -p "$t"
  export XDG_CACHE_HOME="$t/xdg" TORCHINDUCTOR_CACHE_DIR="$t/inductor" TORCH_EXTENSIONS_DIR="$t/ext" \
         TORCH_HOME="$t/th" FLASHINFER_WORKSPACE_BASE="$t/fi"
  mkdir -p "$VLLM_CACHE_ROOT" "$TRITON_CACHE_DIR"
}

PIDS=()
cleanup() { for p in "${PIDS[@]:-}"; do [ -n "$p" ] && kill "$p" 2>/dev/null; done; sleep 5;
            for p in "${PIDS[@]:-}"; do [ -n "$p" ] && kill -9 "$p" 2>/dev/null; done; PIDS=()
            # engine-core / DP / TP workers can outlive a killed API server; the node is pinned
            # and exclusive to this job's GPUs, so reaping our own vLLM processes here is safe.
            pkill -u "$USER" -f 'VLLM::|vllm serve|multiprocessing.spawn' 2>/dev/null; sleep 5
            pkill -9 -u "$USER" -f 'VLLM::|vllm serve|multiprocessing.spawn' 2>/dev/null; sleep 2; }
trap 'cleanup; [ -n "${CUDA_MPS_PIPE_DIRECTORY:-}" ] && echo quit | nvidia-cuda-mps-control 2>/dev/null' EXIT

# start_server ENV TAG GPUS PORT EXTRA... -> background vllm; appends PID to PIDS
start_server() {
  local env="$1" tag="$2" gpus="$3" port="$4"; shift 4
  ( use_env "$env"; export CUDA_VISIBLE_DEVICES="$gpus"
    exec vllm serve "$M4B" --served-model-name "bench-cut-$tag" --host 127.0.0.1 --port "$port" \
      --dtype half --trust-remote-code --max-model-len 4096 --reasoning-parser qwen3 "$@" ) \
    > "$OUT/serve_$tag.log" 2>&1 &
  PIDS+=($!)
  echo "$(date +%T) start $tag env=$env gpus=$gpus port=$port pid=$! args=$*"
}
wait_ready() {  # port pid timeout_s -> 0 ready / 1 died / 2 timeout
  local port=$1 pid=$2 t0=$SECONDS lim=${3:-2400}
  while (( SECONDS - t0 < lim )); do
    kill -0 "$pid" 2>/dev/null || return 1
    curl -sf "http://127.0.0.1:$port/v1/models" >/dev/null && { echo "  ready :$port in $((SECONDS - t0))s"; return 0; }
    sleep 5
  done; return 2
}
# bench ENV PORT TAG IN OUT N CONC
bench() {
  ( use_env "$1"
    vllm bench serve --backend openai --base-url "http://127.0.0.1:$2" --endpoint /v1/completions \
      --model "bench-cut-$3" --tokenizer "$M4B" --dataset-name random --random-input-len "$4" \
      --random-output-len "$5" --num-prompts "$6" --max-concurrency "$7" --seed 1234 --ignore-eos \
      --percentile-metrics ttft,tpot,itl,e2el --metric-percentiles 50,95,99 \
      --save-result --result-filename "$OUT/bench_$3_${4}x${5}_c$7.json" ) > "$OUT/bench_$3_${4}x${5}_c$7.log" 2>&1
  local rc=$?
  echo "  [$3 ${4}x${5} n=$6 c=$7 rc=$rc] $(grep -E 'Output token throughput|Total token throughput|Mean TTFT' "$OUT/bench_$3_${4}x${5}_c$7.log" | tr -s ' ' | tr '\n' ';')"
}
gpu_mem() { nvidia-smi --query-gpu=index,memory.used --format=csv,noheader | tr '\n' ' '; }
# serve-and-bench one config: ENV TAG GPUS PROFILES(“in:out:n:c ...”) EXTRA...
sb() {
  local env="$1" tag="$2" gpus="$3" profs="$4"; shift 4
  local port=$((8700 + RANDOM % 200)); start_server "$env" "$tag" "$gpus" "$port" "$@"; local pid=${PIDS[-1]}
  if wait_ready "$port" "$pid"; then
    grep -m3 -iE "attention backend|Using .* backend" "$OUT/serve_$tag.log" | sed 's/^/  /'
    for p in $profs; do IFS=: read -r i o n c <<< "$p"; bench "$env" "$port" "$tag" "$i" "$o" "$n" "$c"; done
  else echo "  SERVE FAILED $tag; tail:"; tail -25 "$OUT/serve_$tag.log" | sed 's/^/    /'; fi
  cleanup
}
STD="1024:512:256:64 64:1024:128:64"

for part in $PARTS; do
echo; echo "################ $(date '+%F %T') PART $part ################"
case "$part" in

identity)
  { nvidia-smi; nvidia-smi -q; } > "$OUT/nvidia-smi-q.txt" 2>&1
  nvidia-smi --query-gpu=index,name,driver_version,vbios_version,compute_cap,pcie.link.gen.current,pcie.link.width.current,power.limit,clocks.max.sm,persistence_mode --format=csv
  nvidia-smi topo -m | tee "$OUT/topo.txt"
  nvidia-smi nvlink -s 2>&1 | head -8
  grep -iE "GSP Firmware|Driver Version|CUDA Version" "$OUT/nvidia-smi-q.txt" | sort -u
  uname -r; cat /etc/redhat-release; cat /proc/driver/nvidia/version
  echo "MPS: $(command -v nvidia-cuda-mps-control || echo absent)  cuda-checkpoint: $(command -v cuda-checkpoint || echo absent)"
  ( source "$TOOLS/gpu_stack.sh" )   # the runtime stack selector's decision on this real node
  for e in vllm-serve-cu129 vllm-serve-cu130 vllm-qwen35 vllm-probe; do
    P=/project/rcc/mehta5/conda-envs/$e/bin/python
    [ -x "$P" ] || { echo "$e: no python"; continue; }
    timeout 300 env LD_LIBRARY_PATH="/project/rcc/mehta5/conda-envs/$e/lib:${LD_LIBRARY_PATH:-}" "$P" -c "
import torch, importlib.util as u
v = __import__('vllm').__version__ if u.find_spec('vllm') else 'none'
ok = torch.cuda.is_available()
s = f'torch {torch.__version__} cuda {torch.version.cuda} vllm {v} available={ok}'
if ok:
    a = torch.randn(4096, 4096, device='cuda', dtype=torch.float16); torch.cuda.synchronize()
    import time; t = time.perf_counter(); [a @ a for _ in range(50)]; torch.cuda.synchronize()
    s += f' fp16_gemm_TFLOPs={50*2*4096**3/(time.perf_counter()-t)/1e12:.1f} nccl={torch.cuda.nccl.version()}'
print(s)" 2>&1 | tail -1 | sed "s/^/$e: /"
  done ;;

probe)
  ( use_env cu130; python "$TOOLS/cuda-update-test-driverprobe.py" "$OUT/driverprobe.json" \
      $REPO/_scratch/cuda-update-test/ptx/vadd_cuda12.2.ptx $REPO/_scratch/cuda-update-test/ptx/vadd_cuda12.8.ptx \
      $REPO/_scratch/cuda-update-test/ptx/vadd_cuda13.2.ptx $REPO/_scratch/cuda-update-test/ptx/vadd_venvnvcc.ptx ) ;;

allreduce)
  for env in cu129 cu130; do
    ( use_env "$env"
      echo "-- $env 4 GPUs"; torchrun --standalone --nproc_per_node=4 "$TOOLS/cuda-update-test-allreduce.py" "$OUT/allreduce_${env}_4gpu.json" 2>&1 | grep -E "B |wrote|Error" | tail -12
      for pair in 0,1 0,2 0,3 2,3; do
        echo "-- $env pair $pair"; CUDA_VISIBLE_DEVICES=$pair torchrun --standalone --nproc_per_node=2 "$TOOLS/cuda-update-test-allreduce.py" "$OUT/allreduce_${env}_pair${pair/,/}.json" 2>&1 | grep -E "268435456 B|wrote|Error"
      done
      NCCL_DEBUG=INFO CUDA_VISIBLE_DEVICES=0,1 torchrun --standalone --nproc_per_node=2 "$TOOLS/cuda-update-test-allreduce.py" "$OUT/allreduce_${env}_debug.json" 2>&1 \
        | grep -E "via P2P|via SHM|NET/|Channel 00|NCCL version|Using network" | sort -u | head -10 )
  done ;;

repeats)
  for r in 1 2 3; do
    for env in $([ $((r % 2)) = 1 ] && echo "cu129 cu130" || echo "cu130 cu129"); do
      sb "$env" "rep${r}-$env" 0 "$STD"
    done
  done ;;

eager)
  sb cu130 "eager-cu130" 0 "$STD" --enforce-eager ;;

customar)
  sb cu130 "tp2-customar" 0,1 "1024:512:256:64" --tensor-parallel-size 2
  sb cu130 "tp2-nccl" 0,1 "1024:512:256:64" --tensor-parallel-size 2 --disable-custom-all-reduce ;;

share)
  # (a) four independent single-GPU servers (= four users each holding one GPU), loaded together
  ports=(); pids=()
  for g in 0 1 2 3; do p=$((8800 + g)); start_server cu130 "share-ind$g" "$g" "$p"; ports+=($p); pids+=(${PIDS[-1]}); done
  okall=1; for i in 0 1 2 3; do wait_ready "${ports[$i]}" "${pids[$i]}" || okall=0; done
  if [ $okall = 1 ]; then
    for i in 0 1 2 3; do bench cu130 "${ports[$i]}" "share-ind$i" 1024 512 256 64 & done; wait
  else echo "  independent servers failed to start"; fi
  cleanup
  # (b) one endpoint, data-parallel 4  (c) one endpoint, TP=4 -- same total load (1024 prompts, c=256)
  sb cu130 "share-dp4" 0,1,2,3 "1024:512:1024:256" --data-parallel-size 4
  sb cu130 "share-tp4" 0,1,2,3 "1024:512:1024:256 1024:512:256:64" --tensor-parallel-size 4 ;;

coloc)
  # Two servers on GPU 0, each with 0.42 of memory; both loaded at once. Baseline is one
  # server alone at 0.42 (same KV budget). Then repeat under a job-local MPS daemon.
  sb cu130 "coloc-solo" 0 "1024:512:128:32" --gpu-memory-utilization 0.42
  for mode in timeslice mps; do
    if [ $mode = mps ]; then
      command -v nvidia-cuda-mps-control >/dev/null || { echo "  MPS binary absent -> skip"; continue; }
      export CUDA_MPS_PIPE_DIRECTORY="$TMPDIR/mps-pipe" CUDA_MPS_LOG_DIRECTORY="$TMPDIR/mps-log"
      mkdir -p "$CUDA_MPS_PIPE_DIRECTORY" "$CUDA_MPS_LOG_DIRECTORY"
      CUDA_VISIBLE_DEVICES=0 nvidia-cuda-mps-control -d && echo "  MPS daemon up"
    fi
    start_server cu130 "coloc-$mode-a" 0 8901 --gpu-memory-utilization 0.42; pa=${PIDS[-1]}
    wait_ready 8901 "$pa" || echo "  server a failed"
    start_server cu130 "coloc-$mode-b" 0 8902 --gpu-memory-utilization 0.42; pb=${PIDS[-1]}
    if wait_ready 8902 "$pb"; then
      echo "  mem: $(gpu_mem)"
      bench cu130 8901 "coloc-$mode-a" 1024 512 128 32 & bench cu130 8902 "coloc-$mode-b" 1024 512 128 32 & wait
    else echo "  server b failed; tail:"; tail -15 "$OUT/serve_coloc-$mode-b.log" | sed 's/^/    /'; fi
    cleanup
    if [ $mode = mps ]; then echo quit | nvidia-cuda-mps-control; unset CUDA_MPS_PIPE_DIRECTORY CUDA_MPS_LOG_DIRECTORY; sleep 3; fi
  done ;;

sleep)
  export VLLM_SERVER_DEV_MODE=1
  start_server cu130 "sleep" 0 8950 --enable-sleep-mode; ps_=${PIDS[-1]}
  if wait_ready 8950 "$ps_"; then
    echo "  awake mem: $(gpu_mem)"
    for lvl in 1 2; do
      t=$(date +%s.%N); curl -sf -X POST "http://127.0.0.1:8950/sleep?level=$lvl" >/dev/null; t1=$(date +%s.%N)
      echo "  sleep level=$lvl took $(echo "$t1 - $t" | bc)s; mem now: $(gpu_mem)"
      t=$(date +%s.%N); curl -sf -X POST "http://127.0.0.1:8950/wake_up" >/dev/null; t1=$(date +%s.%N)
      echo "  wake_up took $(echo "$t1 - $t" | bc)s; mem: $(gpu_mem)"
      [ $lvl = 2 ] && curl -sf -X POST "http://127.0.0.1:8950/collective_rpc" -H 'Content-Type: application/json' -d '{"method":"reload_weights"}' >/dev/null && echo "  reload_weights ok"
      curl -s "http://127.0.0.1:8950/v1/completions" -H 'Content-Type: application/json' \
        -d '{"model":"bench-cut-sleep","prompt":"The capital of France is","max_tokens":8,"temperature":0}' | python -c "import sys,json;print('  post-wake completion:',repr(json.load(sys.stdin)['choices'][0]['text']))" 2>&1 | tail -1
    done
  else echo "  sleep-mode server failed"; tail -25 "$OUT/serve_sleep.log" | sed 's/^/    /'; fi
  cleanup; unset VLLM_SERVER_DEV_MODE ;;

*) echo "unknown part $part" ;;
esac
done
echo "=== suite done $(date '+%F %T'); results in $OUT ==="
