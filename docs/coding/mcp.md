# MCP Servers (Job Queue and Service Unit Usage)

The Model Context Protocol is a standard way for a coding agent to offer extra
tools to the model it runs. The tools come from a small program, called a tool
server on this page, which the agent starts as one of your own processes. The server
therefore has your cluster permissions.

The service ships two tool servers. Both only read.

| Server | Started as | Tools | Answers |
|---|---|---|---|
| Job queue | `ai-session mcp run jobs` | `my_jobs`, `job_detail`, `partition_info` | Is my job running, queued, or finished? What happened to job N? Which partitions are free? |
| Service unit usage | `ai-session mcp run usage` | `my_usage`, `my_sessions` | How many service units have I been charged, by model and type of graphics processor (GPU), and for which sessions? |

Both are already installed; `module load ai-session` is the only setup. They are
built on the official `mcp` package (pinned in `ai-session/mcp/requirements.txt`).
Before you enable any tool server, read
[Agent responsibilities and risks](agents.md).

## What each server exposes

The job-queue server (`ai-session/mcp/slurm_mcp.py`) asks Slurm, the cluster's job
scheduler, on your behalf:

| Tool | Argument | Underlying query |
|---|---|---|
| `my_jobs` | `states` (optional, e.g. `RUNNING,PENDING`) | `squeue --me` |
| `job_detail` | `job_id` (required, e.g. `12345` or array task `12345_6`) | `sacct -j <id>`, after verifying you own the job |
| `partition_info` | `partition` (optional, e.g. `gpu` or `gpu,beagle3`) | `sinfo` |

The usage server (`ai-session/mcp/su_usage_mcp.py`) reads your billing records:

| Tool | Argument | Returns |
|---|---|---|
| `my_usage` | `since` (optional, `YYYY-MM-DD`) | total charged service units, by model and by GPU type |
| `my_sessions` | `since` (optional, `YYYY-MM-DD`) | each session's id, model, GPU type, hours held, service units, and the basis of the charge |

Both tools read your per-session receipts
(`~/.ai-session/state/logs/usage/<user>_<jobid>_<ts>_summary.json`), including when
you use a custom state directory. They also read the staff billing ledger when the
file system lets you; a session found in both places is counted once.
`ai-session stop` prints only tokens, so these tools are how you see the service
unit figure. [Billing and Service Units](../billing.md) explains how it is computed.

## Security model

Each rule below is enforced in the two source files named above.

- The servers run only queries that read. Nothing cancels or submits a job, and
  there is no general "run this command" tool.
- Each command is built as a list of arguments and run without a shell, so shell
  special characters have no effect.
- Arguments are checked against fixed patterns before anything runs: a `job_id` must
  match `^[0-9_]+$` and a `since` date `^\d{4}-\d{2}-\d{2}$`. A value such as
  `1; cancel 999` is refused before any process starts.
- `job_detail` reports a job you do not own as not found.
- The usage tools keep only rows with your own username and never read data the
  file system would not already let you read.

## Enable them in opencode

`ai-session mcp config` prints the block below. Put it in an `opencode.json` in your
repository root, or merge it into the `mcp` block of an existing one. opencode
combines that file with the settings `eval "$(ai-session env)"` loads (see
[opencode and Cline](opencode.md)).

```json title="opencode.json (mcp block)"
{
  "mcp": {
    "jobs": {
      "type": "local",
      "enabled": true,
      "command": ["ai-session", "mcp", "run", "jobs"]
    },
    "usage": {
      "type": "local",
      "enabled": true,
      "command": ["ai-session", "mcp", "run", "usage"]
    }
  }
}
```

Start opencode from a shell in which you have run `module load ai-session` and
`eval "$(ai-session env)"`.

Other agents that support the protocol, such as Cline or Claude Code, need the same
two facts: the command `ai-session` and the arguments `mcp run jobs` or
`mcp run usage`.

## Serve a model that can call tools

The model reaches these tools through tool calling, so start the session with
`--agent`:

```bash
ai-session code --agent
```

Every available model works. The default `qwen3.8_27B` is recommended; add
`--model KEY` for `gemma4_31B`, `qwen2.5_72B`, or `qwen3_4b`. A `--cpu` session is
not suitable, because opencode and Claude Code run there with tools turned off.

## Check a server by hand

This lists the usage tools without an agent; replace `usage` with `jobs` for the
job-queue server. The `sleep` keeps the input open long enough for the last reply.

```bash
{ printf '%s\n' \
  '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"probe","version":"1"}}}' \
  '{"jsonrpc":"2.0","method":"notifications/initialized"}' \
  '{"jsonrpc":"2.0","id":2,"method":"tools/list"}'; sleep 1; } \
  | ai-session mcp run usage
```

Each line of output is one reply, and the `tools/list` reply names the tools the
agent will see. The `notifications/initialized` line is required.
