"""cuda-update-test: driver-feature probes that need no model (run on the GPU node).

    python tools/cuda-update-test-driverprobe.py OUT.json PTX_FILE [PTX_FILE ...]

1. Driver identity: cuDriverGetVersion (the CUDA version the driver supports).
2. PTX JIT: cuModuleLoadData on each given .ptx (built by nvcc of different CUDA versions).
   On driver 535 (CUDA 12.2) a PTX from a newer toolkit fails with
   CUDA_ERROR_UNSUPPORTED_PTX_VERSION -- the failure class that killed the Marlin FP4 path
   (CHANGELOG.md, V4-Flash NO-GO). A CUDA 13.0 driver should accept PTX ISA <= 9.0.
3. Green contexts (driver >= 550): split the SM resource of GPU 0 into two groups and
   create a green context on one, launch the PTX kernel there, and time it against the
   full-device context. This is the driver primitive for partitioning one GPU between
   co-located workloads; 535 does not have the API at all.
"""
import ctypes
import json
import re
import sys
import time

from cuda.bindings import driver as cu


def ok(res):
    err = res[0] if isinstance(res, tuple) else res
    return err == cu.CUresult.CUDA_SUCCESS, err


def chk(res, what):
    good, err = ok(res)
    if not good:
        _, name = cu.cuGetErrorName(err)
        raise RuntimeError(f"{what}: {name.decode() if isinstance(name, bytes) else name}")
    return res[1:] if isinstance(res, tuple) and len(res) > 2 else (res[1] if isinstance(res, tuple) else None)


def time_kernel(func, stream, n=1 << 24, reps=20):
    """Launch vadd(a,b,c,n) with device buffers; return median ms."""
    nbytes = n * 4
    bufs = [chk(cu.cuMemAlloc(nbytes), "cuMemAlloc") for _ in range(3)]
    n_arg = ctypes.c_int(n)
    ptrs = [ctypes.c_void_p(int(b)) for b in bufs]
    args = (ctypes.c_void_p * 4)(*[ctypes.addressof(p) for p in ptrs], ctypes.addressof(n_arg))
    threads = 256
    blocks = (n + threads - 1) // threads
    times = []
    for i in range(reps + 3):
        t0 = time.perf_counter()
        chk(cu.cuLaunchKernel(func, blocks, 1, 1, threads, 1, 1, 0, stream, ctypes.addressof(args), 0), "launch")
        chk(cu.cuStreamSynchronize(stream), "sync")
        if i >= 3:
            times.append((time.perf_counter() - t0) * 1e3)
    for b in bufs:
        cu.cuMemFree(b)
    return sorted(times)[len(times) // 2]


def main(out, ptx_files):
    r = {}
    chk(cu.cuInit(0), "cuInit")
    ver = chk(cu.cuDriverGetVersion(), "cuDriverGetVersion")
    r["driver_cuda_version"] = f"{ver // 1000}.{(ver % 1000) // 10}"
    dev = chk(cu.cuDeviceGet(0), "cuDeviceGet")
    name = chk(cu.cuDeviceGetName(128, dev), "name")
    r["gpu"] = name.split(b"\0")[0].decode()
    sms = chk(cu.cuDeviceGetAttribute(cu.CUdevice_attribute.CU_DEVICE_ATTRIBUTE_MULTIPROCESSOR_COUNT, dev), "sm")
    r["sm_count"] = sms
    ctx = chk(cu.cuDevicePrimaryCtxRetain(dev), "primary ctx")
    chk(cu.cuCtxSetCurrent(ctx), "set ctx")

    # --- PTX JIT per toolkit version ------------------------------------------------ #
    r["ptx_jit"] = []
    func = None
    for p in ptx_files:
        src = open(p, "rb").read()
        isa = re.search(rb"\.version\s+([0-9.]+)", src)
        entry = {"file": p, "ptx_isa": isa.group(1).decode() if isa else "?"}
        res = cu.cuModuleLoadData(src + b"\0")
        good, err = ok(res)
        entry["loaded"] = good
        if good:
            mod = res[1]
            f = chk(cu.cuModuleGetFunction(mod, b"vadd"), "getfunc")
            func = func or f
            entry["kernel_ms_full_device"] = round(time_kernel(f, 0), 4)
        else:
            entry["error"] = cu.cuGetErrorName(err)[1].decode()
        r["ptx_jit"].append(entry)
        print("PTX", entry, flush=True)

    # --- green contexts -------------------------------------------------------------- #
    g = {}
    try:
        res = chk(cu.cuDeviceGetDevResource(dev, cu.CUdevResourceType.CU_DEV_RESOURCE_TYPE_SM), "getDevResource")
        g["device_sm_resource"] = int(res.sm.smCount)
        half = max(2, sms // 2)
        groups, nb, remaining = chk(cu.cuDevSmResourceSplitByCount(1, res, 0, half), "splitByCount")
        grp = groups[0] if isinstance(groups, (list, tuple)) else groups
        g["group_sm_count"] = int(grp.sm.smCount)
        g["remaining_sm_count"] = int(remaining.sm.smCount)
        desc = chk(cu.cuDevResourceGenerateDesc([grp], 1), "generateDesc")
        gctx = chk(cu.cuGreenCtxCreate(desc, dev, cu.CUgreenCtxCreate_flags.CU_GREEN_CTX_DEFAULT_STREAM), "greenCtxCreate")
        gstream = chk(cu.cuGreenCtxStreamCreate(gctx, cu.CUstream_flags.CU_STREAM_NON_BLOCKING, 0), "greenStream")
        g["created"] = True
        if func is not None:
            # A module is context-bound; reload it in the green context's CUcontext.
            cctx = chk(cu.cuCtxFromGreenCtx(gctx), "ctxFromGreen")
            chk(cu.cuCtxSetCurrent(cctx), "set green ctx")
            src = open([e["file"] for e in r["ptx_jit"] if e["loaded"]][0], "rb").read()
            mod = chk(cu.cuModuleLoadData(src + b"\0"), "load in green")
            f = chk(cu.cuModuleGetFunction(mod, b"vadd"), "getfunc green")
            g["kernel_ms_green_half_sms"] = round(time_kernel(f, gstream), 4)
            chk(cu.cuCtxSetCurrent(ctx), "restore ctx")
        cu.cuGreenCtxDestroy(gctx)
    except Exception as e:  # noqa: BLE001 -- the probe reports, never aborts the job
        g["created"] = g.get("created", False)
        g["error"] = str(e)
    r["green_ctx"] = g
    print("GREEN", g, flush=True)
    json.dump(r, open(out, "w"), indent=1)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:])
