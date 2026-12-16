# Security Policy

## Scope
Vigil of Ash is an offline single-player game. It makes **no network connections**, collects no
telemetry and stores no personal data. Files it writes:

- `user://saves/slot_0.json` (+ `.bak`, `.tmp`) — game progress only
- `user://settings.cfg` — settings only

(`user://` is `%APPDATA%\Godot\app_userdata\Vigil of Ash` on Windows,
`~/.local/share/godot/app_userdata/Vigil of Ash` on Linux.)

## Save-file handling
Saves are treated as untrusted input: JSON is parsed with Godot's parser (no `str_to_var`, no object
deserialization), checksummed, version-checked, migrated and validated field-by-field (types, ranges,
array shapes, NaN/huge coordinates) before use. Invalid files fall back to the backup or are rejected
without crashing. Checksums detect corruption; they are not anti-cheat.

## Repository hygiene
`.gitignore` excludes `.env`, keys, credential files and export credentials. Never commit tokens or
passwords; CI needs none.

## Reporting
Open a private security advisory on the repository, or contact the maintainers privately with steps
to reproduce. Please do not file public issues for vulnerabilities.
