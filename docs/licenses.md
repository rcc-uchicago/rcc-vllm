# Model licenses

Each model's publisher sets the license for its weights. When you run a session for
yourself, you are the one using the model under that license. When you share your
session's access key with labmates (see
[Coding Sessions](coding/overview.md#the-session-access-key) and the
[command reference](reference.md#the-session-access-key)), you are making the model
available to other people, and that is where the licenses differ. This page is a
practical summary, not legal advice. The license text on disk controls in every case.

## License at a glance

Every model here is under Apache-2.0 except `qwen2.5_72B`, which is under the Qwen
(Tongyi) community license. In the table, `<models>` is `$AISESSION_HOME/models`
after `module load ai-session`.

| Model key | License | Authoritative text on disk | What serving to others requires |
|---|---|---|---|
| `qwen3.8_27B` | Apache-2.0 | `<models>/Qwen3.8-27B/LICENSE` | Nothing, unless you copy the weights elsewhere; then keep the license and any `NOTICE` with the copy. |
| `gemma4_31B` | Apache-2.0 | `<models>/Gemma-4-31B-it/README.md` (the header names the license and links to <https://ai.google.dev/gemma/docs/gemma_4_license>) | Same as above. Unlike earlier Gemma releases, Gemma 4 needs no access request. |
| `qwen3_4b` | Apache-2.0 | `<models>/Qwen3-4B/LICENSE` | Same as above. |
| `qwen2.5_0.5B` | Apache-2.0 | `<models>/Qwen2.5-0.5B-Instruct/LICENSE` | Same as above. |
| `qwen3.5_122B` | Apache-2.0 | `<models>/Qwen3.5-122B-A10B-FP8/LICENSE` | Same as above. Not yet offered; see [Command Reference](reference.md#models). |
| `qwen2.5_72B` | Qwen (Tongyi) community license | `<models>/Qwen2.5-72B-Instruct/LICENSE` | Keep the Qwen attribution notice, and observe the "Built with Qwen" and large-scale-use terms below. |

Apache-2.0 (<https://www.apache.org/licenses/LICENSE-2.0>) places no restriction on
serving a model to other people and requires no attribution in your product. Serving
these models through ai-session, to yourself or to your lab, needs nothing further.

## The Qwen 72B community license

`qwen2.5_72B` (Qwen2.5-72B-Instruct) is released under the Qwen LICENSE AGREEMENT
from Alibaba Cloud
(<https://huggingface.co/Qwen/Qwen2.5-72B-Instruct/blob/main/LICENSE>, the same text
as the on-disk `LICENSE`). It is not one of the licenses approved by the Open Source
Initiative. It permits research and commercial use, with these conditions, which
matter once you offer the model to other people:

| Condition | What the license requires |
|---|---|
| Attribution | Copies you distribute must keep, in a `Notice` text file, this exact line: "Qwen is licensed under the Qwen LICENSE AGREEMENT, Copyright (c) Alibaba Cloud. All Rights Reserved." |
| "Built with Qwen" | If you use the model's outputs to train, fine-tune, or improve another model that you then distribute or make available, that product's documentation must prominently display "Built with Qwen" or "Improved using Qwen". |
| Changed files | Files you modify must carry prominent notices stating that you changed them. |
| Large-scale commercial use | A commercial product or service with more than 100 million monthly active users needs a separate license from Alibaba Cloud. No RCC lab is near this threshold. |
| Trademarks | No trademark license is granted beyond what the attribution requires. |

When you share a `qwen2.5_72B` session with your lab, the duty that applies in
practice is the attribution notice. The full terms are in the on-disk `LICENSE`.

## Reading the authoritative text

To read a license on a login node, after `module load ai-session`:

```bash
less "$AISESSION_HOME/models/Qwen2.5-72B-Instruct/LICENSE"
```

If you are unsure about an obligation, read the on-disk license. Send questions about
service policy to RCC staff.
