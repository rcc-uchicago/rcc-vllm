# Model licenses

The licenses differ only once you make a model available to other people, for
example by sharing your [session access key](reference.md#the-session-access-key)
with labmates (see also
[Coding Sessions](coding/overview.md#the-session-access-key)). This page is a
summary, not legal advice. The license text on disk controls.

## License at a glance

`<models>` is `$AISESSION_HOME/models` after `module load ai-session`.

| Model key | License | Authoritative text on disk |
|---|---|---|
| `qwen3.8_27B` | Apache-2.0 | `<models>/Qwen3.8-27B/LICENSE` |
| `gemma4_31B` | Apache-2.0 | `<models>/Gemma-4-31B-it/README.md` (links to <https://ai.google.dev/gemma/docs/gemma_4_license>) |
| `qwen3_4b` | Apache-2.0 | `<models>/Qwen3-4B/LICENSE` |
| `qwen2.5_0.5B` | Apache-2.0 | `<models>/Qwen2.5-0.5B-Instruct/LICENSE` |
| `qwen3.5_122B` (not yet offered; see [Command Reference](reference.md#models)) | Apache-2.0 | `<models>/Qwen3.5-122B-A10B-FP8/LICENSE` |
| `qwen2.5_72B` | Qwen (Tongyi) community license | `<models>/Qwen2.5-72B-Instruct/LICENSE` |

Apache-2.0 (<https://www.apache.org/licenses/LICENSE-2.0>) places no restriction on
serving a model to yourself or your lab and requires no attribution. If you copy the
weights elsewhere, keep the license and any `NOTICE` with the copy. Gemma 4 needs no
access request.

## The Qwen 72B community license

`qwen2.5_72B` is released under the Qwen LICENSE AGREEMENT from Alibaba Cloud
(<https://huggingface.co/Qwen/Qwen2.5-72B-Instruct/blob/main/LICENSE>, the same
text as on disk). It permits research and commercial use on these conditions:

| Condition | What the license requires |
|---|---|
| Attribution | Copies you distribute must keep, in a `Notice` text file, this exact line: "Qwen is licensed under the Qwen LICENSE AGREEMENT, Copyright (c) Alibaba Cloud. All Rights Reserved." |
| "Built with Qwen" | If you use the model's outputs to train or improve a model that you distribute or make available, its documentation must prominently display "Built with Qwen" or "Improved using Qwen". |
| Changed files | Files you modify must carry prominent notices saying so. |
| Large-scale commercial use | A product or service with more than 100 million monthly active users needs a separate license from Alibaba Cloud. |
| Trademarks | None granted beyond what the attribution requires. |

When you share a `qwen2.5_72B` session with your lab, the duty that applies is the
attribution notice.

## Reading the authoritative text

On a login node, after `module load ai-session`:

```bash
less "$AISESSION_HOME/models/Qwen2.5-72B-Instruct/LICENSE"
```

Send questions about service policy to RCC staff.
