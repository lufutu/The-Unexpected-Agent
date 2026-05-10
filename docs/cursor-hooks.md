# Cursor and editor hooks

The app embeds **`AgentHookServer`** (`top_down_character/agent_hook_server.gd`): a **TCP server** bound to **`127.0.0.1`** only, accepting **HTTP POST** with a JSON body (same shape as Cursor sends to hook commands on stdin).

## URL

- **Path:** `/unexpected-agent/hook`
- **Full URL (default port):** `http://127.0.0.1:9781/unexpected-agent/hook`

Change the port in **Settings** or with env **`AGENT_HOOK_PORT`** (alias **`PETDOCK_HOOK_PORT`**).

Instead of inlining `curl` in `hooks.json`, you can point hooks at **`scripts/unexpected-agent-hook-forward.sh`** (reads JSON from stdin).

## Template

The repository file **`.cursor/hooks.json`** lists the same events as a typical PetDock-style setup, with `curl` posting JSON from stdin to the URL above. Adjust the port if yours differs.

## Auto-merge

If **Auto-merge Cursor hooks on run** (and/or Claude) is enabled, startup runs **`EditorHookInstaller`** (`top_down_character/editor_hook_installer.gd`), which appends the `curl` command to:

- `<project>/.cursor/hooks.json` and/or `~/.cursor/hooks.json` (scope selectable),
- optionally Claude **`settings.json`** under `.claude`.

Existing files are backed up as sibling **`*.unexpected-agent-backup-<timestamp>.json`** before a write.

## Testing with curl

With the game running:

```bash
echo '{"hook_event_name":"afterAgentResponse","text":"Hello from curl"}' | curl -fsS -X POST http://127.0.0.1:9781/unexpected-agent/hook -H "Content-Type: application/json" --data-binary @-
```

You should hear/spoken and see a bubble (unless throttled—see **Min interval** in settings).

## Event mapping

Implemented in `_map_hook_payload` in `agent_hook_server.gd` (thoughts, replies, file edits, shell, tools, session start/stop, etc.). To announce **every** tool call, extend that function and/or add throttling controls.
