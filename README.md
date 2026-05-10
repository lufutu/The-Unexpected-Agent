# The Unexpected Agent

A minimal **Godot 4.6** desktop companion: a floating duck that **speaks** and shows **speech bubbles** when your **Cursor** (or compatible) AI agent runs—via editor **hooks** POSTing JSON to a **localhost** listener.

Forked and slimmed down from the **pet-dock** Godot project (LimboAI roaming, Dialogic, and bulky assets removed).

**Repository:** [github.com/lufutu/The-Unexpected-Agent](https://github.com/lufutu/The-Unexpected-Agent)

## Features

- Always-on-top, transparent window; drag the duck to move it.
- **HTTP hook endpoint:** `POST http://127.0.0.1:9781/unexpected-agent/hook` (default port; configurable in settings).
- **TTS:** macOS `/usr/bin/say` (queued); other platforms: `DisplayServer.tts_speak` with a coarse duration estimate.
- **Optional:** merge hook snippets into `.cursor/hooks.json` / Claude settings (see [docs/cursor-hooks.md](docs/cursor-hooks.md)).

## Requirements

- [Godot 4.6](https://godotengine.org/download) (project targets **GL Compatibility**).
- macOS is the primary platform (TTS + tray/menu bar).

## Run

```bash
cd /path/to/The-Unexpected-Agent
godot --path .
```

Or open the folder in the Godot editor and press **Play**.

**Settings:** `F9` or `Ctrl+,` — duck scale, TTS, listen port, throttle, hook merge options.

## Cursor hooks

This repo includes a template [`.cursor/hooks.json`](.cursor/hooks.json) (port `9781`). Copy it into a project you open in Cursor, or merge via the app / **EditorHookInstaller** (see docs).

Hook path is **`/unexpected-agent/hook`** (not `/petdock/hook`).

## Environment

| Variable | Effect |
|----------|--------|
| `AGENT_HOOK_PORT` | Listen port (fallback: `PETDOCK_HOOK_PORT`) |
| `UNEXPECTED_AGENT_HOOK_TEST_MODE=1` | Verbose hook logging |
| `UNEXPECTED_AGENT_AUTO_MERGE_HOOKS=1` | Enable “merge Cursor hooks on run” for this session |

## Export (macOS)

See [docs/build-macos.md](docs/build-macos.md). Output preset: **`UnexpectedAgent.dmg`**, bundle id **`com.unexpectedagent.desktop`**.

## License

MIT — see [LICENSE](LICENSE).
