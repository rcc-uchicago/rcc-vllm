# MCP Servers (Job Queue and Service Unit Usage)

The Model Context Protocol is a standard way for a coding agent to offer extra
tools to the language model it runs. The tools come from a small program, called a
tool server on this page. The server lists a fixed set of named tools. When the
model asks for one, the agent runs it and passes the result back to the model. The
agent starts the server as one of your own processes and exchanges lines of JSON
with it over standard input and output. The server therefore has your cluster
permissions and sees what you would see from a shell on the login node.

The service ships two tool servers. Both only read; neither changes anything. They
let an agent answer questions about your jobs and usage without your leaving the
editor.

| Server | Started as | Tools | Answers |
|---|---|---|---|
| Job queue | `ai-session mcp run jobs` | `my_jobs`, `job_detail`, `partition_info` | Is my session, or any job of mine, running, queued, or finished? What happened to job N? Which parts of the cluster are free? |
| Service unit usage | `ai-session mcp run usage` | `my_usage`, `my_sessions` | How many service units have I been charged, by model and type of graphics processor (GPU)? What were my individual charged sessions? |

The job-queue server asks Slurm, the cluster's job scheduler, on your behalf. The
tables below name the Slurm commands it runs. You do not run them yourself.

Both servers are already installed, and `module load ai-session` is the only setup.
They are built on the official Model Context Protocol library, the `mcp` package
pinned in `ai-session/mcp/requirements.txt`. `ai-session mcp run ...` starts a
server with the right Python and settings, so an agent's configuration never
contains an install path.

## What each server exposes

The job-queue server (`ai-session/mcp/slurm_mcp.py`) limits every query to you:

| Tool | Argument | Underlying query |
|---|---|---|
| `my_jobs` | `states` (optional, e.g. `RUNNING,PENDING`) | `squeue --me` |
| `job_detail` | `job_id` (required, e.g. `12345` or array task `12345_6`) | `sacct -j <id>`, after verifying you own the job |
| `partition_info` | `partition` (optional, e.g. `gpu` or `gpu,beagle3`) | `sinfo` |

The usage server (`ai-session/mcp/su_usage_mcp.py`) reads your billing records:

| Tool | Argument | Reads |
|---|---|---|
| `my_usage` | `since` (optional, `YYYY-MM-DD`) | your `*_summary.json` receipts, plus the central ledger if you can read it |
| `my_sessions` | `since` (optional, `YYYY-MM-DD`) | same sources, one row per billed session |

`my_usage` returns your total charged service units, broken down by model and by GPU
type. `my_sessions` lists each session's id, model, GPU type, hours held, service
units, and the basis of the charge.

Both tools read your per-session receipts. They also read the central billing
ledger, but only if the file system lets you. That ledger is for staff, and an
ordinary user cannot read it. In that case the server answers from your receipts
alone and does not fail. A session found in both places is counted once.

!!! note "Service units here, tokens at stop"
    `ai-session stop` and `ai-session receipt` print only the tokens a session
    consumed. The service unit figure is still computed and kept in the same
    per-session receipt
    (`~/.ai-session/state/logs/usage/<user>_<jobid>_<ts>_summary.json`). The usage
    server reads it from there.

## Security model

The servers are narrow by design. Each rule below is enforced in the two source
files named above.

- They run only queries that read. No command that cancels a job, submits a job,
  or changes anything can be reached, and there is no general "run this command"
  tool.
- No argument is ever placed in a shell command line. Each command is built as a
  list of arguments and run without a shell, so shell special characters have no
  effect.
- Arguments are checked against fixed patterns before anything runs. A `job_id`
  must match `^[0-9_]+$`. A value such as `1; cancel 999` fails the pattern and
  the call is refused before any process starts. A `since` date must match
  `^\d{4}-\d{2}-\d{2}$`.
- `job_detail` confirms that you own the job before it returns anything. A job you
  do not own is reported as not found.
- The usage tools keep only rows with your own username and otherwise rely on file
  permissions. They never read data that the system would not already let you
  read.

## Enable them in opencode

`ai-session mcp config` prints the block below at any time. opencode itself needs no
configuration file, because `eval "$(ai-session env)"` supplies the connection (see
[opencode and Cline](opencode.md)). The tool servers are the one thing you add by
hand. Put the block in an `opencode.json` in your repository root, or merge it into
the `mcp` block of an existing one. opencode combines that file with the settings
the `eval` line loads.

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

Start opencode from a shell in which you have run `module load ai-session`, so that
the `ai-session` command is found, and `eval "$(ai-session env)"`. Nothing else
needs configuring. The servers find your billing receipts themselves, including when
your sessions use a custom state directory.

Other agents that support the protocol, such as Cline or Claude Code, take the same
two facts in their own configuration format: the command `ai-session` and the
arguments `mcp run jobs` or `mcp run usage`.

## Serve a model that can call tools

The model reaches these tools through tool calling, in which it replies with a
structured request to run a named function. The session must be started with tool
calling turned on. Every available model can do it. The coding default `qwen3.8_27B`
is the recommended choice, and `gemma4_31B`, `qwen2.5_72B`, and `qwen3_4b` all work.
Start the session with `--agent`:

```bash
ai-session code --agent
```

Add `--model KEY` to run one of the others. A session started with `--cpu` is not
suitable. opencode and Claude Code run there with tools turned off, so these tools
are never offered to the model.

## Check a server by hand

You can test either server without an agent. The following completes the opening
exchange and lists the usage tools. The trailing `sleep` keeps the input open for a
moment so the server can send its last reply. A real client holds the connection
open and does not need it.

```bash
{ printf '%s\n' \
  '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"probe","version":"1"}}}' \
  '{"jsonrpc":"2.0","method":"notifications/initialized"}' \
  '{"jsonrpc":"2.0","id":2,"method":"tools/list"}'; sleep 1; } \
  | ai-session mcp run usage
```

Replace `usage` with `jobs` to check the job-queue server. Each line of output is
one reply. The `tools/list` reply names the tools the agent will see. The
`notifications/initialized` line is required: the server answers `tools/list` only
after the opening exchange is complete.

## Responsibilities

An agent that can query your jobs and usage is still acting for you. Before you
enable any tool server, read [Agent responsibilities and risks](agents.md). It
covers what the model may and may not do and how to keep an agent under control.
[Billing and Service Units](../billing.md) explains how the charges these tools
report are computed.
