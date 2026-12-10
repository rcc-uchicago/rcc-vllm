# Continue (VS Code and JetBrains)

Continue is an editor extension that adds chat and model-driven editing to VS Code
and the JetBrains editors. You install it from your editor's marketplace; nothing is
installed on the cluster. It connects to a coding session that is already running,
which [Coding Sessions](overview.md) explains how to start and stop.

!!! note "A running session holds its node whether or not Continue sends requests"
    A session occupies its graphics processors (GPUs) until it is stopped, idle or
    not. Run `ai-session stop` as soon as you stop working.

## Step 1: Confirm the session and gateway are running

Continue never starts a session. Check on the login node:

```bash
ai-session status
```

Wait for `session: READY -- open the tunnel now.`; while it says
`session: STARTING`, do not open the tunnel yet. `ai-session connect` then prints
the session URL, `http://localhost:<GW_PORT>/v1`, and the access key.

## Step 2: Open the SSH tunnel (laptop editors only)

If your editor runs on a login node, for example under VS Code Remote-SSH, skip this
step. Otherwise run this on your local machine and leave it running; it prints
nothing:

```bash
ssh -N -L <GW_PORT>:localhost:<GW_PORT> <cnetid>@<login-node>.rcc.uchicago.edu
```

`<login-node>` is the node where the session was started; the tunnel command printed
at start already names it (see
[Coding Sessions](overview.md#remote-access-from-your-laptop)). Check the tunnel on
your local machine:

```bash
curl -sf http://localhost:<GW_PORT>/__gateway/health
```

The reply is `{"gateway":"ok","backend_active":true}`; `backend_active` is `false`
when no session is active. No output means the tunnel or the gateway is down; see
[Troubleshooting](../troubleshooting.md).

## Step 3: Install the Continue extension

Install Continue from the Extensions view in VS Code, or from Settings, then
Plugins, in a JetBrains editor. The Continue panel then appears in the side bar.

## Step 4: Point Continue at the gateway

Use Continue's `openai` provider with the model name the session runs. Add a model
definition on the machine where the editor runs:

```yaml title="~/.continue/config.yaml"
allowAnonymousTelemetry: false
models:
  - name: Qwen3.8-27B (RCC)
    provider: openai
    model: qwen3.8_27B
    apiBase: http://localhost:<GW_PORT>/v1
    apiKey: <SESSION_KEY>
    roles: [chat, edit, apply]
```

Older Continue versions read a JSON file instead:

```json title="~/.continue/config.json"
{
  "allowAnonymousTelemetry": false,
  "models": [
    {
      "title": "Qwen3.8-27B (RCC)",
      "provider": "openai",
      "model": "qwen3.8_27B",
      "apiBase": "http://localhost:<GW_PORT>/v1",
      "apiKey": "<SESSION_KEY>"
    }
  ]
}
```

Continue reads this file, not your shell's environment, so
`eval "$(ai-session env)"` does not help here. `ai-session connect` prints the block
with `<GW_PORT>` and `<SESSION_KEY>` already filled in, ready to paste.

| Setting | What to know |
|---|---|
| `apiKey` | The session access key. Every new session creates a new key, so update `apiKey` after each session start. See [Coding Sessions](overview.md#the-session-access-key). |
| `apiBase` | Must end in `/v1`. |
| `model` | Must equal the model the session was started with; `qwen3.8_27B` is the default. |
| `allowAnonymousTelemetry: false` | Turns off Continue's own usage reporting, which is separate from the model traffic; see the [Data location note on the home page](../index.md#data-location). |

To check the whole path, choose "Qwen3.8-27B (RCC)" in Continue's model selector and
send a short chat message.

## Working in the editor

The `roles: [chat, edit, apply]` line turns on chat, which answers questions about
code you attach, and edit/apply, which proposes a change to the selected region and
applies it when you confirm.

!!! tip "Leave tab-autocomplete disabled"
    Autocomplete runs on every keystroke, and one person on a two-GPU coding session
    gets tens of milliseconds per output token, which is too slow for it. If you
    want autocomplete, run a separate session with the small model `qwen3_4b` for
    that purpose only (see [Coding Sessions](overview.md#choosing-a-model)). It
    reserves one A100 for as long as it runs.

## Connection failures

When Continue cannot reach the model (connection refused, timeouts, or an empty
model list), check the session (Step 1) and the tunnel (Step 2), then see
[Troubleshooting](../troubleshooting.md#the-client-on-your-laptop-cannot-connect).
