# Billing and Service Units

!!! note "What users see, since 2026-10-01"
    `ai-session` shows the tokens each session consumed, at `ai-session stop` and
    again with `ai-session receipt`. It does not print service units, before or
    after a session (the receipt is printed by `ai-session/print_su_receipt.py`).
    Service units are still computed under the policy below and recorded in the
    per-session summary file
    (`~/.ai-session/state/logs/usage/<user>_<jobid>_<timestamp>_summary.json`) and
    in the RCC staff ledger. RCC staff are revisiting this policy. The rest of this
    page describes how service units are computed today, not what is shown to you.

This page states what a session costs. The policy numbers are set in
`billing/billing_policy.yaml`, the measured rates are in `billing/rate_table.json`,
and the reasoning behind both is in `ai-session/BILLING_POLICY.md`. Starting and
stopping sessions is covered on [Getting Started](getting-started.md) (browser
chat) and [Coding Sessions](coding/overview.md).

## The unit: one service unit is one A100 GPU-hour

The service counts usage in service units. One A100 graphics processor (GPU) held
for one hour costs one service unit. NCSA Delta and Purdue Anvil publish the same
convention (cited in `ai-session/BILLING_POLICY.md`). Service units measure fair
use. They are not dollars, and no dollar figure is attached to them
(`dollar_per_su: null` in `billing/billing_policy.yaml`).

!!! note "These are not RCC service units"
    The RCC user guide states that beagle3 and other dedicated systems do not
    consume RCC service units. The service units on this page are tracked by the
    ai-session service itself. They are separate from any RCC allocation balance
    and do not draw on it.

## GPU-type multiplier w_gpu

`w_gpu` sets how much one GPU-hour costs on each GPU type. It is a price, not a
measure of speed. The A100 is the reference at 1.0, so `w_gpu(H200) = 3.0` means
one H200 GPU-hour costs 3 service units. The values are set in
`billing/billing_policy.yaml`, and RCC staff can change them there.

| GPU type  | w_gpu | Basis (from `ai-session/BILLING_POLICY.md`) |
|-----------|------:|-------|
| H200      | 3.0   | The NCSA Delta value. The list-price ratio to an A100 is 4.75 and the arithmetic-speed ratio is 3.17. |
| H100      | 2.0   | The PSC Bridges-2 and TACC Lonestar6 value. Speed and price ratios are 3.2-4.0; the lower published value is used. |
| L40S      | 1.0   | Speed ratio 1.16, price ratio 1.13. Supports `bfloat16`. |
| A100      | 1.0   | The reference. The 40 GB and 80 GB cards bill the same. |
| A40       | 0.5   | The NCSA Delta discounted value. Speed ratio 0.48, price ratio 0.50. |

The speed ratios compare each card's rated arithmetic throughput in the 16-bit
`bfloat16` number format, which is the format the models are served in. The table
draws on the published conventions at NCSA Delta, PSC Bridges-2, TACC Lonestar6,
Harvard FASRC, Caltech, and MSI, checked against speed and list price. The two
checks agree closely except on the H100 and H200, where price and scarcity exceed
speed.

Both A100 memory sizes are in service and bill 1.0. The `gemma4_31B` a100 rate was
measured on a 40 GB card, and the `qwen2.5_72B` and `qwen3_4b` rates on 80 GB cards
(node names are under [Measured rates](#measured-rates)).

V100 and RTX6000 cards are excluded (`excluded_tiers` in
`billing/billing_policy.yaml`). They do not support `bfloat16`, so some Qwen models
are numerically less stable on them and would need `--dtype half`. The service runs
only on the A40 and newer.

## What a session costs

A session reserves N GPUs from start to stop. The charge is the greater of two
terms, both in service units:

```text
token_su  = w_gpu(type) * N * (T_in / prefill_tps + T_out / decode_tps) / 3600
floor_su  = w_gpu(type) * N * hours_held
billed_su = max(token_su, floor_su)
```

| Symbol | Meaning |
|---|---|
| `T_in`, `T_out` | Prompt and completion tokens, read from the `usage` field the model server returns with each response. |
| `prefill_tps`, `decode_tps` | Measured tokens per second for reading prompts and for generating replies, for that exact model and GPU type, from the [rate table below](#measured-rates). |
| `N` | The number of GPUs the session reserves. Each model fixes it (see the model tables on the launch pages). |
| `hours_held` | How long the session held the GPUs, from Slurm's accounting records. |

The token term converts your tokens into GPU-hours. The second term is the
reservation floor: the cost of holding the GPUs. Slurm cannot give a session's
GPUs to anyone else while the session runs, so you pay for the greater of the work
done and the hardware held. Delta, NERSC, TACC, and PSC bill reserved GPU time the
same way (`ai-session/BILLING_POLICY.md`, "What a session costs (the reservation floor)").

!!! warning "A running session accrues service units whether or not you send requests"
    The floor accrues for every hour the session holds its GPUs, idle or busy.
    It is recorded, not printed. Run `ai-session stop` as soon as you stop working.

Three things follow from the formula.

1. For interactive use the floor is usually the whole bill. One request costs on
   the order of 0.001 service units (see the [worked example](#worked-example)); a
   multi-hour reservation costs 8-12. The token term exceeds the floor only if you
   send requests at a sustained rate above the one used for the measurement, which
   was 64 at a time. How long you hold the GPUs matters most. Model choice and
   prompt length matter much less.
2. A more expensive GPU type always costs more to hold, because the floor is
   `w_gpu * N` per hour. The cost per token is not ordered the same way: a fast
   enough H200 can cost less per 1000 tokens, because speed divides the token term.
3. Output tokens cost more than input tokens, and the ratio is measured. Reading a
   prompt is fast and generating a reply is slow, so `decode_tps` is well below
   `prefill_tps`. Each output token costs `alpha = prefill_tps / decode_tps` times
   an input token. Measured alpha ranges from 2.1 (Qwen2.5-72B on H100) to 9.9
   (Gemma-4-31B on A100); it is the `alpha_empirical` field in
   `billing/rate_table.json`. Commercial services price output 5-6 times input for
   the same reason (`ai-session/BILLING_POLICY.md`).

## Measured rates

`billing/rate_table.json` holds one record for each measured combination of model
and GPU type. The floor column is `w_gpu * N`.

| Model key      | GPU type | GPUs (N) | Prefill (tokens per second) | Decode (tokens per second) | Floor (service units per hour) | vLLM version |
|----------------|----------|---------:|----------------:|---------------:|-------------:|--------|
| `qwen2.5_72B`  | a100     |        4 |         2913.57 |        1191.43 |          4.0 | 0.26.0 |
| `qwen2.5_72B`  | h100     |        4 |         3787.33 |        1810.50 |          8.0 | 0.10.2 |
| `qwen3.8_27B`  | h100     |        2 |        11827.90 |        3492.74 |          4.0 | 0.26.0 |
| `gemma4_31B`   | a40      |        2 |         2301.17 |         348.67 |          1.0 | 0.26.0 |
| `gemma4_31B`   | a100     |        2 |         3336.88 |         336.21 |          2.0 | 0.26.0 |
| `qwen3_4b`     | a100     |        1 |        22166.80 |        5113.82 |          1.0 | 0.26.0 |

These are totals across 64 simultaneous requests. They are the basis for the token
charge, not the speed one interactive user sees.

Each record in `billing/rate_table.json` has a `provenance` block naming the GPU,
the node, the server flags, the test parameters, a check against the server's own
token counters, and the time of measurement. The 0.26.0 records were measured on
2026-08-19 and 2026-08-20: `gemma4_31B` on beagle3-0010 (A100 40 GB) and
beagle3-0031 (A40), `qwen2.5_72B` and `qwen3_4b` on midway3-0377/0378 (A100 80 GB),
and `qwen3.8_27B` on midway3-0423 (H100 NVL).

A session uses a record only when the record matches its model, its GPU type, and
the vLLM version it is running (enforced in `ai-session/metering.py`). Otherwise
the token term is dropped, the session bills the reservation floor alone
(`w_gpu × N × hours`), and the summary reports the token term as UNRATED. This
applies today to three cases:

- `qwen3.8_27B` on A100, which is the default coding configuration. Its only
  record is for h100, so default coding sessions bill the floor until an a100
  record is measured.
- `qwen2.5_72B` on h100. That row was measured in June 2026 under vLLM 0.10.2 and
  no longer matches a running session. It is kept as a record of the measurement.
- `qwen3.5_122B`, which has no record yet.

For `gemma4_31B`, **the A40 is both faster and cheaper than the A100**, the reverse
of the usual order: 348.67 against 336.21 tokens per second, at half the floor
(`billing/rate_table.json`). The reasoning is on
[Coding Sessions](coding/overview.md#choosing-between-the-two-coding-models).

## Worked example

One request with `T_in = 2000` prompt tokens and `T_out = 500` completion tokens to
Qwen2.5-72B, during a 2-hour reservation. The A100 token term uses the measured
rates above.

| Configuration           | w_gpu x N | Token term (one request) | 2-hour floor | Billed  |
|-------------------------|----------:|-------------------------:|----------:|--------:|
| Qwen2.5-72B, 2 x H200 *(illustrative; H200 not available)* | 6.0 |     0.0008 |   12.0 | 12.0 |
| Qwen2.5-72B, 4 x A100   |       4.0 |                0.0013 |    8.0 |  8.0 |

All amounts are in service units. The floor is the charge. The token term for one
request is about one ten-thousandth of it. The H200 session costs more for the same
work because it costs more to hold, which is what the multiplier is for.

A coding session with the default `qwen3.8_27B` holds two A100s, so it costs
2.0 service units per hour held. Three hours of coding cost 6.0, however many
requests you send. Because that configuration has no a100 rate record, the charge
is the floor alone. The cheapest capable coding configuration is `gemma4_31B` on
two A40s, at 1.0 service unit per hour.

## Edge cases

These rules are set under `edge_cases` in `billing/billing_policy.yaml`.

| Case | Billed | Detail |
|------|--------|--------|
| Failed request (server error, status 5xx) | No | The response carries no `usage` field and the model server does not count it as a success. |
| Cancelled streaming request | Partially | `T_in` is billed in full, because the prompt was read, plus the output tokens actually produced. The service asks the model server for per-request counts on streaming requests. Without them, billing falls back to the server's session totals. |
| Repeated prompt text served from the server's cache | Yes, in full | Full `prompt_tokens` are billed with no discount. The model server reports the full prompt whether or not it reused cached work, as OpenAI does. Since the floor dominates interactive use, caching lets you do more per reservation; it does not lower the bill. A discount may be added later. |
| No rate record for the configuration | Floor only | The token term is reported UNRATED until that configuration is measured. |

## Reading your usage summary

`ai-session stop` meters the session and prints its token usage last, so it cannot
scroll off:

```text
==============================================================
  TOKEN USAGE -- this session
    model  : <model_key> (<n> x <GPU type> GPU | cpu)
    tokens : in=<T_in> out=<T_out> total=<T_in + T_out> (<n> requests)
    session: <job id>
    receipt: <path to the summary JSON>
==============================================================
```

No service-unit figure is printed. The full record, including the service-unit
computation, is written to the `*_summary.json` file under
`~/.ai-session/state/logs/usage/`. It contains:

| Field | Meaning |
|-------|---------|
| `token_source` | Where the token counts came from: per-request usage recorded by the service during the session, or the model server's session totals as the fallback. |
| `total_input_tokens`, `total_output_tokens` | The token counts billed. |
| `token_su` | The token term of the formula. |
| `floor_su` | The reservation floor. |
| `billed_su` | The charge: the greater of the two terms. |
| `basis` | Which term set the charge: `floor` or `tokens`. For an unrated configuration it names the missing rate record. |
| `crosscheck` | Present when both per-request usage and the server totals are available. The two are compared, and a relative difference over 2% is flagged (`reconciled: false`). The threshold is `CROSSCHECK_REL_TOL` in `ai-session/metering.py`. |

To print a past receipt again, run this **on the login node**:

```bash
ai-session receipt
```

This shows the token usage from your newest receipt. Pass a summary-file path
(`ai-session receipt <file>`) to show an older one. If there are no receipts it
prints:

```text
  TOKEN USAGE: none this run (no active session was ended).
```

If a session fails before it is metered, or a token count looks wrong, see
[Troubleshooting](troubleshooting.md).

## Central accounting (for staff)

Your summary file is a convenience copy. Each session's charge is also recorded in
a ledger (`AISESSION_BILLING_DIR`) readable only by the `rcc-staff` group. A
session can have two records there. One is written when you end the session and
carries the token detail. The other is written by a staff sweep that rebuilds the
reservation floor from Slurm's accounting records. Users cannot edit those records,
so the sweep is the authoritative floor, and it records a charge even for a session
that was never ended cleanly. Running the sweep and the ledger layout are described
in the staff guide (`ai-session/README.md`).
