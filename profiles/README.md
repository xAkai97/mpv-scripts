# MPV Profile Utilities

Lightweight Lua scripts for mpv that make profile behavior easier to use:

- `auto_profiles.lua`: automatically evaluates `profile-cond` rules and applies/restores profiles.
- `profile_tracker.lua`: tracks the current profile in mpv `user-data/*` runtime properties and shows profile status OSD.

# MPV Profile Utilities

Lightweight Lua scripts for mpv that make profile behavior easier to use.

This folder contains the `profiles` implementation used by the root loader scripts. The main scripts are:

- `auto_profiles.lua` — automatically evaluates `profile-cond` rules and applies/restores profiles.
- `profile_tracker.lua` — tracks the current profile in mpv `user-data/*` runtime properties and shows profile status OSD.

What `user-data/*` means

`user-data/*` is an mpv internal property namespace (runtime memory), for example:

- `user-data/autoprofile-enabled`
- `user-data/current-profile`
- `user-data/current-profile-source`

These are runtime properties accessed via `mp.set_property_native` and `mp.get_property` and are not persisted to disk.

Repository layout

- Root loader stubs: `auto_profiles.lua`, `profile_tracker.lua` (these simply `dofile` into `profiles/` implementations).
- Implementations in this folder: `profiles/auto_profiles.lua`, `profiles/profile_tracker.lua`.

Additional utilities

- `startscreen/` — helper scripts that control where mpv starts and expose friendly monitor names. See `../startscreen/README.md` for details.

Requirements

- mpv with Lua scripting enabled.

Installation

1. Copy the repository (or relevant folders) into your mpv scripts directory (e.g. `%APPDATA%/mpv/scripts/` on Windows).
2. Confirm the loader scripts in the repo root (`auto_profiles.lua` and `profile_tracker.lua`) are being loaded by mpv.

Usage

- Configure `profile-cond` blocks in `mpv.conf` to enable automatic profiles. Use `profile_tracker` script messages to show or set the current profile.

Examples and troubleshooting

- See the root `README.md` for overall project usage and the `startscreen/README.md` for monitor/start positioning details.

Contributing

Issues and PRs welcome. Include mpv version, OS, and repro steps.

