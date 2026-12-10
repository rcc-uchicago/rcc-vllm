# Continue (VS Code and JetBrains)

Continue is an editor extension that adds chat and model-driven editing to VS Code
and the JetBrains editors. You install it from your editor's marketplace. Nothing is
installed on the cluster. Continue connects to the gateway, the program on the login
node that gives each session one fixed web address (see
[Coding Sessions](overview.md)).

Two things must be true before Continue can work:

1. A coding session is running. [Coding Sessions](overview.md) covers starting and
   stopping one; this page assumes one is up.
2. If your editor runs on your laptop, the SSH tunnel to the session's port is open.

!!! note "A running session holds its node whether or not Continue sends requests"
    A session occupies its graphics processors (GPUs) from start until it is stopped, idle
    or not. Stop it with `ai-session stop` (see [Coding Sessions](overview.md)) as
    soon as you stop working.

| Step | Description | Command | Run on |
|---|---|---|---|
| 1 | Confirm a coding session is running (start one per [Coding Sessions](overview.md)) | `ai-session status` | Login node |
| 2 | Open the SSH tunnel to the session's port (laptop editors only) | `ssh -N -L <GW_PORT>:localhost:<GW_PORT> <cnetid>@<login-node>.rcc.uchicago.edu` | Local machine |
| 3 | Install the Continue extension | Editor marketplace; no shell command | Local machine |
| 4 | Add the model definition | Edit `~/.continue/config.yaml` (Step 4 below) | Local machine |

## Step 1: Confirm the session and gateway are running

Continue connects to a session; it never starts one. Check what is running, which
costs nothing. Run this on the login node:

```bash
ai-session status
```

A session that is ready reports:

```
session: READY -- open the tunnel now.
  client settings: ai-session connect
access key: set (abc123...; full value: ai-session connect)
```

`ai-session connect` prints the session URL, `http://localhost:<GW_PORT>/v1`. Every
later step uses that `<GW_PORT>`. If the report says `session: STARTING`, the model
is still loading: wait, check again, and do not open the tunnel yet. If it says no
session is running, start one per [Coding Sessions](overview.md).

## Step 2: Open the SSH tunnel (laptop editors only)

The gateway listens on `127.0.0.1:<GW_PORT>` on the login node where the session was
started, so an editor on your laptop reaches it only through an SSH tunnel. If your
editor runs on a login node, for example under VS Code Remote-SSH, skip this step
and use the `localhost` URL directly.

Run this on your local machine and leave it running. It prints nothing and stays
in the foreground:

```bash
ssh -N -L <GW_PORT>:localhost:<GW_PORT> <cnetid>@<login-node>.rcc.uchicago.edu
```

- Replace `<GW_PORT>` with the port in the session URL that `ai-session connect` prints.
- Replace `<cnetid>` with your CNetID.
- Replace `<login-node>` with the login node where the session was started. The
  tunnel command printed at start already names the correct node.

[Coding Sessions](overview.md#remote-access-from-your-laptop) has more on the
tunnel.

Check the tunnel on your local machine:

```bash
curl -sf http://localhost:<GW_PORT>/__gateway/health
```

The reply is one line of JSON, defined in `ai-session/gateway.py`:

```
{"gateway":"ok","backend_active":true}
```

`backend_active` is `false` when no session is active. This address needs no key, so
it does not reveal which node and port the model runs on. No output means the tunnel
or the gateway is down; see [Troubleshooting](../troubleshooting.md).

## Step 3: Install the Continue extension

Install Continue from the marketplace inside your editor: the Extensions view in VS
Code, or Settings, then Plugins, in a JetBrains editor. This happens on your own
machine and needs no cluster access. The Continue panel then appears in the editor's
side bar. Opening it confirms the install.

## Step 4: Point Continue at the gateway

The session accepts the OpenAI request format, so use Continue's `openai` provider
with the model name the session runs. Add a model definition on the machine where
the editor runs:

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

Continue reads a fixed file, not your shell's environment, so
`eval "$(ai-session env)"` does not help here. Fill in the two placeholders with
literal values. `ai-session connect` prints this exact block with `<GW_PORT>` and
`<SESSION_KEY>` already filled in, ready to paste.

| Setting | What to know |
|---|---|
| `apiKey` | `<SESSION_KEY>` is the session access key. Every request must carry it; a request without it is refused with HTTP 401. Every new session creates a new key, so update `apiKey` after each session start. See [Coding Sessions](overview.md#the-session-access-key) for sharing the key with your lab. |
| `apiBase` | Must end in `/v1`. |
| `model` | Must equal the model the session was started with. `qwen3.8_27B` is the default; if you started another model, use its key (see model selection on [Coding Sessions](overview.md)). |
| `allowAnonymousTelemetry: false` | Turns off Continue's own usage reporting. This is separate from the model traffic, which never leaves RCC; the [Data location note on the home page](../index.md#data-location) explains the distinction. |

To check the whole path, choose "Qwen3.8-27B (RCC)" in Continue's model selector and
send a short chat message. A reply that streams in confirms that the editor, the
tunnel, the gateway, and the session all work. No reply means a connection problem;
see [Troubleshooting](../troubleshooting.md).

## Working in the editor

The `roles: [chat, edit, apply]` line turns on chat and edit/apply, and nothing
else. Chat answers questions about code you attach to the conversation. Edit/apply
proposes a change to the selected region and applies it when you confirm. The
session handles both well.

!!! tip "Leave tab-autocomplete disabled"
    Autocomplete runs on every keystroke and needs fast replies. One person on a
    two-GPU coding session gets tens of milliseconds per output token, which is too
    slow for completion as you type. If you want autocomplete, run a separate
    session with the small model `qwen3_4b` for that purpose only (see model
    selection on [Coding Sessions](overview.md)). It reserves one A100 for as long
    as it runs.

## Connection failures

When Continue cannot reach the model (connection refused, timeouts, or an empty
model list), the cause is almost always the tunnel or the session, not the
extension. Check the session (Step 1) and the tunnel (Step 2) first. The diagnosis
table is on [Troubleshooting](../troubleshooting.md).
