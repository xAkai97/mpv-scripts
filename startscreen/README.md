# Start Screen utilities

This folder contains scripts to control which monitor mpv starts on and to expose friendly monitor names to other scripts.

Files

- `startscreen.lua` — main script. Detects displays (optionally via MultiMonitorTool on Windows), sets `user-data/display_name`, can position the mpv window on a preferred display, and provides a hotkey to cycle mpv between detected monitors.
- `startscreen.conf` — options for `startscreen.lua` (preferred display, offsets, cycle hotkey).

Features

- Reads `startscreen.conf` options:
  - `preferred_display` — exact mpv display id (e.g. `\\.\DISPLAY1`) or a substring of the monitor friendly name.
  - `offset_x`, `offset_y` — pixel offsets from the monitor top-left when placing the window.
  - `use_mpv_conf_fallback` — if true, mpv.conf settings may be respected when preferred display unavailable.
  - `cycle_key` — hotkey to cycle mpv between detected monitors (default: `Alt+F1`).
- On Windows, uses `MultiMonitorTool.exe` (if available on PATH) to get friendly monitor names and coordinates.
- Falls back to mpv's `display-names` if the tool is unavailable.
- Sets the runtime property `user-data/display_name` so other scripts (e.g. profiles) can use it.
- Provides a script-message `startscreen-cycle` and a key binding to cycle displays.

Requirements

- mpv with Lua scripting enabled.
- On Windows: `MultiMonitorTool.exe` (optional, recommended) available on PATH for friendly names and coordinates.

MultiMonitorTool setup (Windows)

- Where to get it: download `MultiMonitorTool` from NirSoft: https://www.nirsoft.net/utils/multi_monitor_tool.html
- Where to put the `.exe`: either place `MultiMonitorTool.exe` on your `PATH` (recommended), or copy the `.exe` into a folder mpv can access (for example the `startscreen` folder or the folder containing your `mpv.exe`). On Windows you may also copy it to `C:\Windows\System32` if you prefer.
 - Where to put the `.exe`: either place `MultiMonitorTool.exe` on your `PATH` (recommended), or copy the `.exe` into a folder mpv can access (for example the `startscreen` folder or the folder containing your `mpv.exe`). On Windows you may also copy it to `C:\Windows\System32` if you prefer.
 - Alternative: set `mmtool_path` in `startscreen/startscreen.conf` to the full path of your `MultiMonitorTool.exe` if you don't want to modify `PATH`.
- Does it need to be run manually? No — the script runs `MultiMonitorTool.exe` as a subprocess when it needs monitor info. You do not need to run it interactively beforehand.
- Quick manual test (PowerShell):

```powershell
MultiMonitorTool.exe /scomma C:\Temp\mm.csv
notepad C:\Temp\mm.csv
```

This will create a CSV file with monitor information (names, coordinates). If the command fails, ensure `MultiMonitorTool.exe` is on your `PATH` and that your antivirus hasn't quarantined it.

- Fallback: if `MultiMonitorTool.exe` is not available the script will fall back to mpv's `display-names` property (usually `\\.\DISPLAY#` on Windows) which is usable but less friendly.

Input.conf vs script binding

 - The script binds the `cycle_key` from `startscreen/startscreen.conf` by default (e.g. `Alt+F1`). If you prefer to use `input.conf` instead, add a line like this to your `%APPDATA%/mpv/input.conf`:

```
# Cycle startscreen displays via input.conf
Alt+F1 script-message-to startscreen-cycle
```

This sends the `startscreen-cycle` script-message to the script and avoids the script adding its own key binding.

Usage

- Edit `startscreen/startscreen.conf` to set `preferred_display`, offsets, and `cycle_key`.
- Run mpv loading the script (or place the `startscreen` folder into mpv's scripts directory):

```powershell
# load all scripts from a local clone (replace with your path)
mpv --script="/path/to/mpv-scripts" <file-or-folder>
# or to load only the startscreen script:
mpv --script=/path/to/mpv-scripts/startscreen/startscreen.lua <file-or-folder>
```

- Press the configured `cycle_key` (default `Alt+F1`) to move mpv to the next detected monitor and show its friendly name.

Notes

- If you also use `screen=` or `window-x`/`window-y` in `mpv.conf`, `startscreen` can override those by setting `window-x`/`window-y` at runtime — set `use_mpv_conf_fallback=false` in `startscreen.conf` to make the script avoid overriding mpv.conf when a preferred display is not configured.
- The script updates `user-data/display_name` for use in profile conditions.

Feedback

Tell me if you want persistent remembering of the last-used monitor across sessions, alternate cycling order, or additional layout-aware placement logic.
