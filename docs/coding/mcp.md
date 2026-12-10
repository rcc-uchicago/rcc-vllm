# Tool Servers for Coding Agents (MCP)

A tool server gives a coding agent extra tools: look up a job, query a database,
read an instrument's log. It is a small program that speaks the Model Context
Protocol (MCP). The agent starts it as one of your own processes on the login node,
so it has your cluster permissions and, unlike the GPU node, can reach the internet.
The model decides when to call a tool; the agent runs it and passes back the result.

Three things apply to every agent:

1. Start the session with `--agent`, so the model can call tools:
   `ai-session code --agent`. A `--cpu` session runs agents with tools turned off.
2. Every tool's name and description is sent with every request. Prompt and reply
   share 32,768 tokens, so enable only the servers you use.
3. A tool server runs with your permissions. Read
   [Agent responsibilities and risks](agents.md) before you enable one.

aider does not support tool servers. Use opencode or Claude Code.

## Add a server to opencode

Declare the server in the `mcp` block of an `opencode.json`. opencode merges this
block with the settings `eval "$(ai-session env)"` loads (see
[opencode and Cline](opencode.md#changing-a-setting)).

| Scope | File |
|---|---|
| One project | `opencode.json` in the repository root |
| Every project | `~/.config/opencode/opencode.json` |

```json title="opencode.json"
{
  "mcp": {
    "jobs":  { "type": "local", "enabled": true,
               "command": ["ai-session", "mcp", "run", "jobs"] },
    "quota": { "type": "local", "enabled": true,
               "command": ["/project/rcc/mehta5/mcp-env/bin/python", "/home/you/tools/quota_mcp.py"] }
  }
}
```

`command` is the program and its arguments, as a list. Start opencode from a shell
where you have run `module load ai-session` and `eval "$(ai-session env)"`.
`opencode mcp list` shows each server and whether it connected.

## Add a server to Claude Code

Use `claude mcp add`. Put the server's command after `--`.

For one project, run this in the repository root. It writes `.mcp.json`, which you
can commit so collaborators get the same server:

```bash
claude mcp add --scope project jobs -- ai-session mcp run jobs
```

For every project, add it to the settings folder that `ai-session claude` uses
(`~/.ai-session/claude`, not `~/.claude`):

```bash
CLAUDE_CONFIG_DIR=~/.ai-session/claude claude mcp add --scope user jobs -- ai-session mcp run jobs
```

The first time you run `ai-session claude` in the repository, Claude Code asks you to
approve a project server. `/mcp` inside Claude Code shows each server's state.

Cline and Continue declare a server the same way in their own settings: a name, a
command, and its arguments.

## Write your own server

A tool server can be a short Python file. This one reports disk use:

```python title="~/tools/quota_mcp.py"
"""Tool server: report disk use of a folder."""
import shutil

from mcp.server.fastmcp import FastMCP

mcp = FastMCP("quota")


@mcp.tool()
def disk_usage(path: str = ".") -> str:
    """Total, used and free gigabytes for the file system holding PATH."""
    u = shutil.disk_usage(path)
    return f"total {u.total/1e9:.0f} GB, used {u.used/1e9:.0f} GB, free {u.free/1e9:.0f} GB"


if __name__ == "__main__":
    mcp.run()
```

1. Save the file. It needs the `mcp` package: use the service's Python,
   `/project/rcc/mehta5/mcp-env/bin/python` (`mcp` 1.28.1), or run
   `pip install mcp` in your own environment.
2. Check it by hand (see [Check a server by hand](#check-a-server-by-hand)).
3. Add it to your agent with the command
   `/project/rcc/mehta5/mcp-env/bin/python /home/you/tools/quota_mcp.py`, as in the
   examples above.

The function's docstring becomes the description the model reads, and its type hints
become the argument schema. Keep descriptions to one line: they are sent with every
request. Some rules keep a tool safe:

- Prefer tools that only read. Give a tool that changes something a narrow purpose.
- Run commands as a list of arguments, never through a shell.
- Check every argument against a fixed pattern before using it.
- Return short text. A long result uses up the model's context.

The two servers below follow these rules; their source is a working example
(`ai-session/mcp/slurm_mcp.py`, `ai-session/mcp/su_usage_mcp.py`).

## Servers the service provides

Two read-only servers come with `module load ai-session`.
`ai-session mcp config` prints the opencode block for both.

| Server | Command | Tools | Answers |
|---|---|---|---|
| Job queue | `ai-session mcp run jobs` | `my_jobs`, `job_detail`, `partition_info` | Is my job running, queued, or finished? What happened to job N? Which partitions are free? |
| Service unit usage | `ai-session mcp run usage` | `my_usage`, `my_sessions` | How many service units have I been charged, by model and type of GPU, and for which sessions? |

The job-queue tools run `squeue --me`, `sacct -j <id>` (after checking you own the
job) and `sinfo`. The usage tools read your session receipts under
`~/.ai-session/state/logs/usage/`, and the staff billing ledger when the file system
lets you. `ai-session stop` prints only tokens, so these tools are how you see the
service unit figure ([Billing and Service Units](../billing.md)). Neither server
submits or cancels anything. A `job_id` must match `^[0-9_]+$` and a `since` date
`^\d{4}-\d{2}-\d{2}$`, so a value such as `1; cancel 999` is refused before any
process starts.

## Check a server by hand

This sends the three messages an agent sends first and prints the replies. Replace
the last line's command with your own server's.

```bash
{ printf '%s\n' \
  '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"probe","version":"1"}}}' \
  '{"jsonrpc":"2.0","method":"notifications/initialized"}' \
  '{"jsonrpc":"2.0","id":2,"method":"tools/list"}'; sleep 1; } \
  | ai-session mcp run usage
```

The `tools/list` reply names the tools the agent will see. If it is missing, the
server failed to start; run its command alone to see the error.
