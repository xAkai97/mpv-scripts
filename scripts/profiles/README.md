# MPV Profile Utilities

Lightweight Lua scripts for mpv that make profile behavior easier to use:

- `auto_profiles.lua` — automatically evaluates `profile-cond` rules and applies/restores profiles.
- `profile_tracker.lua` — tracks the current profile in mpv `user-data/*` runtime properties and shows profile status OSD.

## What `user-data/*` means

`user-data/*` is an mpv internal property namespace (runtime memory), for example:

- `user-data/autoprofile-enabled`
- `user-data/current-profile`
- `user-data/current-profile-source`

These are runtime properties accessed via `mp.set_property_native` and `mp.get_property` and are not persisted to disk.

## Repository layout

- `main.lua` — entry point that loads both scripts via `dofile`.
- `auto_profiles.lua` — condition evaluation, OSD notifications, toggle support.
- `profile_tracker.lua` — centralized profile state in user-data properties.

## Requirements

- mpv with Lua scripting enabled.

## Installation

1. Copy the `profiles` folder into your mpv scripts directory (e.g. `~~/scripts/` or `%APPDATA%/mpv/scripts/` on Windows).
2. Confirm mpv is loading `profiles/main.lua`.

## Usage

- Configure `profile-cond` blocks in `mpv.conf` to enable automatic profiles.
- Use `profile_tracker` script messages to show or set the current profile.

