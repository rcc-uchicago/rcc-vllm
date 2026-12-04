"""cuda-update-test: NCCL all-reduce bandwidth + peer-access probe (torchrun, one node).

    torchrun --standalone --nproc_per_node=4 tools/cuda-update-test-allreduce.py OUT.json

Reports, per message size, the median all-reduce time and the nccl-tests "bus bandwidth"
(busbw = algbw * 2(n-1)/n), plus the GPU peer-to-peer matrix and the NCCL version. Comparing
the cu129 and cu130 envs (and a driver-535 control node) separates the driver/NCCL effect on
the collective that tensor parallelism issues every layer.
"""
import json
import os
import sys
import time

import torch
import torch.distributed as dist

SIZES = [2 ** k for k in range(10, 29, 2)]  # 1 KiB .. 256 MiB
WARMUP, ITERS = 5, 20


def main(out_path: str) -> None:
    dist.init_process_group("nccl")
    rank, world = dist.get_rank(), dist.get_world_size()
    local = int(os.environ.get("LOCAL_RANK", rank))
    torch.cuda.set_device(local)
    dev = torch.device("cuda", local)

    rows = []
    for nbytes in SIZES:
        x = torch.ones(nbytes // 2, dtype=torch.float16, device=dev)
        for _ in range(WARMUP):
            dist.all_reduce(x)
        torch.cuda.synchronize()
        times = []
        for _ in range(ITERS):
            dist.barrier()
            torch.cuda.synchronize()
            t0 = time.perf_counter()
            dist.all_reduce(x)
            torch.cuda.synchronize()
            times.append(time.perf_counter() - t0)
        t = sorted(times)[len(times) // 2]
        algbw = nbytes / t / 1e9
        rows.append({"bytes": nbytes, "median_us": round(t * 1e6, 1),
                     "algbw_GBps": round(algbw, 3),
                     "busbw_GBps": round(algbw * 2 * (world - 1) / world, 3)})
        if rank == 0:
            print(f"{nbytes:>11d} B  {t*1e6:10.1f} us  busbw {rows[-1]['busbw_GBps']:7.2f} GB/s", flush=True)

    if rank == 0:
        n = torch.cuda.device_count()
        p2p = [[(i == j) or torch.cuda.can_device_access_peer(i, j) for j in range(n)] for i in range(n)]
        res = {
            "world": world,
            "torch": torch.__version__, "torch_cuda": torch.version.cuda,
            "nccl": ".".join(map(str, torch.cuda.nccl.version())),
            "gpu": torch.cuda.get_device_name(0),
            "p2p_matrix": p2p,
            "env": {k: v for k, v in os.environ.items() if k.startswith("NCCL_")},
            "rows": rows,
        }
        with open(out_path, "w") as f:
            json.dump(res, f, indent=1)
        print(f"wrote {out_path}; nccl {res['nccl']}; p2p {p2p}", flush=True)
    dist.destroy_process_group()


if __name__ == "__main__":
    main(sys.argv[1])
