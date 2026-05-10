# Building on macOS

1. Open the project in **Godot 4.6**.
2. **Project → Export** — select the **macOS** preset (see `export_presets.cfg`).
3. **Export Project** — default output: **`UnexpectedAgent.dmg`** in the project directory.

Icons referenced by the preset live under `assets/icons/` (`petdock_icon_*.png` from the original art; rename/replace for branding if you like).

**Code signing / notarization** are not configured in this repo; follow Apple’s docs for distribution outside your machine.
