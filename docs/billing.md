# Billing and Service Units

!!! note "What users see, since 2026-10-01"
    `ai-session stop` and `ai-session receipt` show the tokens a session consumed.
    They do not print service units. Service units are still computed under the
    policy below and recorded in the per-session summary file
    (`~/.ai-session/state/logs/usage/<user>_<jobid>_<timestamp>_summary.json`) and
    in the RCC staff ledger. RCC staff are revisiting this policy.

The policy numbers are in `billing/billing_policy.yaml`, the measured rates in
`billing/rate_table.json`, and the reasoning in `ai-session/BILLING_POLICY.md`.
Starting and stopping sessions is covered on [Getting Started](getting-started.md)
and [Coding Sessions](coding/overview.md).

## The unit: one service unit is one A100 GPU-hour

One A100 graphics processor (GPU) held for one hour costs one service unit.
Service units measure fair use. They are not dollars (`dollar_per_su: null` in
`billing/billing_policy.yaml`).

!!! note "These are not RCC service units"
    The service tracks these units itself. They are separate from any RCC
    allocation balance and do not draw on it.

## GPU-type multiplier w_gpu

`w_gpu` is the price of one GPU-hour on each GPU type. It is a price, not a
measure of speed. RCC staff set the values in `billing/billing_policy.yaml`,
following the published values at NCSA Delta, PSC Bridges-2, and TACC Lonestar6
(`ai-session/BILLING_POLICY.md`).

| GPU type | w_gpu |
|----------|------:|
| H200     | 3.0   |
| H100     | 2.0   |
| L40S     | 1.0   |
| A100 (40 GB and 80 GB) | 1.0 |
| A40      | 0.5   |

V100 and RTX6000 cards do not support `bfloat16`, the number format the models are
served in, and are excluded (`excluded_tiers` in `billing/billing_policy.yaml`).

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
| `T_in`, `T_out` | Prompt and completion tokens, from the `usage` field of each response. |
| `prefill_tps`, `decode_tps` | Measured tokens per second for reading prompts and for generating replies ([rate table](#measured-rates)). |
| `N` | The number of GPUs, fixed by the model. |
| `hours_held` | Time the session held the GPUs, from Slurm's accounting records. |

The token term converts your tokens into GPU-hours. The floor is the cost of
holding the GPUs, which no one else can use while the session runs.

!!! warning "A running session accrues service units whether or not you send requests"
    The floor accrues for every hour the session holds its GPUs, idle or busy.
    It is recorded, not printed. Run `ai-session stop` as soon as you stop working.

Three things follow from the formula.

1. For interactive use the floor is usually the whole bill. One request costs
   about 0.001 service units and a multi-hour reservation costs 8-12 (see the
   [worked example](#worked-example)). How long you hold the GPUs matters far more
   than model choice or prompt length.
2. A more expensive GPU type always costs more to hold. It can still cost less per
   1000 tokens, because speed divides the token term.
3. Output tokens cost more than input tokens, by the factor
   `prefill_tps / decode_tps`. It ranges from 2.1 (Qwen2.5-72B on H100) to 9.9
   (Gemma-4-31B on A100) (`alpha_empirical` in `billing/rate_table.json`).

## Measured rates

`billing/rate_table.json` holds one record for each measured combination of model
and GPU type. Rates are in tokens per second, totalled across 64 simultaneous
requests; they are not the speed one interactive user sees. The floor, in service
units per hour, is `w_gpu * N`.

| Model key      | GPU type | GPUs (N) | Prefill | Decode  | Floor | vLLM version |
|----------------|----------|---------:|--------:|--------:|------:|--------|
| `qwen2.5_72B`  | a100     |        4 |  2913.57 | 1191.43 |   4.0 | 0.26.0 |
| `qwen2.5_72B`  | h100     |        4 |  3787.33 | 1810.50 |   8.0 | 0.10.2 |
| `qwen3.8_27B`  | h100     |        2 | 11827.90 | 3492.74 |   4.0 | 0.26.0 |
| `gemma4_31B`   | a40      |        2 |  2301.17 |  348.67 |   1.0 | 0.26.0 |
| `gemma4_31B`   | a100     |        2 |  3336.88 |  336.21 |   2.0 | 0.26.0 |
| `qwen3_4b`     | a100     |        1 | 22166.80 | 5113.82 |   1.0 | 0.26.0 |

The 0.26.0 records were measured on 2026-08-19 and 2026-08-20: `gemma4_31B` on
beagle3-0010 (A100 40 GB) and beagle3-0031 (A40), `qwen2.5_72B` and `qwen3_4b` on
midway3-0377/0378 (A100 80 GB), and `qwen3.8_27B` on midway3-0423 (H100). Flags and
test parameters are in each record's `provenance` block.

A session uses a record only when it matches the session's model, GPU type, and
vLLM version (`ai-session/metering.py`). Otherwise the session bills the
reservation floor alone and the summary reports the token term as UNRATED. Three
cases are unrated today:

- `qwen3.8_27B` on A100, the default coding configuration. Its only record is for
  h100.
- `qwen2.5_72B` on h100. That row was measured under vLLM 0.10.2 and is kept only
  as a record of the measurement.
- `qwen3.5_122B`, which has no record.

For `gemma4_31B`, **the A40 is both faster and cheaper than the A100**: 348.67
against 336.21 tokens per second, at half the floor. See
[Coding Sessions](coding/overview.md#choosing-between-the-two-coding-models).

## Worked example

One request with 2000 prompt tokens and 500 completion tokens to Qwen2.5-72B,
during a 2-hour reservation. Amounts are in service units.

| Configuration | w_gpu x N | Token term (one request) | 2-hour floor | Billed |
|---------------|----------:|-------------------------:|-------------:|-------:|
| 2 x H200 *(illustrative; H200 not available)* | 6.0 | 0.0008 | 12.0 | 12.0 |
| 4 x A100      |       4.0 |                   0.0013 |          8.0 |    8.0 |

The floor is the charge; the token term for one request is about one
ten-thousandth of it.

A coding session with the default `qwen3.8_27B` holds two A100s at 2.0 service
units per hour, so three hours cost 6.0 however many requests you send. The cheapest capable coding
configuration is `gemma4_31B` on two A40s, at 1.0 service unit per hour.

## Edge cases

These rules are set under `edge_cases` in `billing/billing_policy.yaml`.

| Case | Billed | Detail |
|------|--------|--------|
| Failed request (status 5xx) | No | The response carries no `usage` field. |
| Cancelled streaming request | Partially | `T_in` in full, plus the output tokens actually produced. |
| Prompt text served from the server's cache | Yes, in full | No discount on `prompt_tokens`. |
| No rate record for the configuration | Floor only | The token term is reported UNRATED. |

## Reading your usage summary

`ai-session stop` meters the session and prints its token usage last:

```text
==============================================================
  TOKEN USAGE -- this session
    model  : <model_key> (<n> x <GPU type> GPU | cpu)
    tokens : in=<T_in> out=<T_out> total=<T_in + T_out> (<n> requests)
    session: <job id>
    receipt: <path to the summary JSON>
==============================================================
```

The full record, including the service-unit computation, is the `*_summary.json`
file under `~/.ai-session/state/logs/usage/`:

| Field | Meaning |
|-------|---------|
| `token_source` | Per-request usage recorded during the session, or the model server's session totals as the fallback. |
| `total_input_tokens`, `total_output_tokens` | The token counts billed. |
| `token_su`, `floor_su` | The two terms of the formula. |
| `billed_su` | The charge: the greater of the two. |
| `basis` | Which term set the charge: `floor` or `tokens`. For an unrated configuration it names the missing rate record. |
| `crosscheck` | Flags `reconciled: false` when per-request usage and the server totals differ by more than 2% (`CROSSCHECK_REL_TOL` in `ai-session/metering.py`). |

To print the newest receipt again, run this **on the login node**:

```bash
ai-session receipt
```

Pass a summary-file path (`ai-session receipt <file>`) to show an older one. With
no receipts it prints `TOKEN USAGE: none this run (no active session was ended).`

If a session fails before it is metered, or a token count looks wrong, see
[Troubleshooting](troubleshooting.md).

## Central accounting (for staff)

Each charge is also recorded in a ledger (`AISESSION_BILLING_DIR`) readable only by
the `rcc-staff` group. A staff sweep rebuilds the reservation floor from Slurm's
accounting records, so a charge is recorded even for a session that was never
ended cleanly (`ai-session/README.md`).
