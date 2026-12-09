# Kindle Desk

Interactive desk dashboard for Kindle 8th generation / Basic 2, firmware 5.16.2.1.1, WinterBreak2 and KOReader. The Kindle now uses native KOReader buttons and text rather than a tappable screenshot. The Poké Desk theme opens in 800×600 landscape with a classic Pikachu companion, weather panel, and interactive quest list. Exiting restores the previous reading orientation.

## Use on the Kindle

Restart KOReader after installing an update. Open **Tools → Kindle Desk**.

- Tap a checkbox to complete or reopen a task.
- Tap the task text to edit it with the on-screen keyboard.
- **+ Quest** creates a task; **×** deletes it after confirmation.
- Arrow buttons show additional pages of tasks.
- **Trainer note** edits the desk note.
- **Update / encounter** fetches tasks and weather and changes the companion; **Leave camp** returns to KOReader.
- Tapping empty space does nothing. The dashboard refreshes every five minutes while awake.

Tasks and the note save to the PC immediately. The PC server and Wi-Fi connection must be available for edits. When disconnected, the Kindle can show its last synced data with an OFFLINE label; failed edits are reported rather than queued. A request can block touch input for up to 16 seconds on a network failure. KOReader's sleep settings are unchanged: scheduled wake and unattended power management are not implemented.

## PC setup

In PowerShell from this directory:

```powershell
python -m venv .venv
.\.venv\Scripts\python -m pip install -r requirements.txt
```

For a fresh installation only, copy `config.example.json` to `config.local.json`, create `data`, and copy `todos.example.json` to `data/todos.json`. Do not overwrite existing personal files when updating.

```powershell
.\.venv\Scripts\python dashboard.py serve --bind 0.0.0.0
```

Open http://localhost:8080. Paste the pairing key from `data/api-token.txt` into the browser once per browser session. The browser supports task completion, adding, editing, deleting, note editing, and refresh. The server creates this key automatically. The current setup has the key installed on the Kindle already.

Changes from another device appear on the next refresh. The browser and Kindle both refresh automatically every five minutes. Keep the PC awake while using the dashboard. If the PC's Wi-Fi address changes, update `kindle-desk/server-url.txt` on the Kindle. A router DHCP reservation can keep the address stable.

## Configuration and data

Edit `config.local.json` for city, latitude/longitude, timezone, temperature unit, note, and PNG export dimensions. New Delhi and Celsius are the defaults. The city label does not geocode the coordinates automatically.

Tasks live in `data/todos.json`. Each task has a stable `id`, `text`, and boolean `done` field. Existing tasks without IDs are migrated automatically. Preserve IDs when editing the file manually. Avoid saving the file externally at the same moment as an app edit.

Open-Meteo weather is cached for 15 minutes. Its observation time is displayed. On API failure, matching cached weather is labelled accordingly. Refreshing tasks does not force another weather API request within that cache period.

Personal files, pairing keys, logs, caches, and exported images are git-ignored. The API requires the pairing key. The optional `/dashboard.png` export remains readable without a key, so use this on a trusted private LAN, not a public internet port. The default bind address is localhost; `--bind 0.0.0.0` allows the Kindle to connect.

## Install the KOReader plugin

Copy the entire `kindle/kindledesk.koplugin` directory to the Kindle's `koreader/plugins` directory. Create `kindle-desk` at the Kindle storage root, containing:

- `server-url.txt`: one line such as `http://YOUR-PC-IP:8080/dashboard.png`.
- `api-token.txt`: the exact contents of the PC's `data/api-token.txt`.

Safely eject and restart KOReader. No firmware changes or KUAL installation are required.

The old `Kindle Desk.sh` library scriptlet was a diagnostic prototype. It drew the image, but Kindle Home immediately repainted over it. Use the KOReader menu entry for the interactive app. You may remove that old scriptlet from `documents`.

To uninstall, remove `koreader/plugins/kindledesk.koplugin` and the `kindle-desk` folder from the Kindle, then restart KOReader. Your saved tasks remain on the PC.

## Development and verification

```powershell
python -m unittest discover -s tests -v
```

Checks cover task migration and stable IDs, persistent add/edit/complete/delete behavior, invalid edits preserving existing data, note updates preserving other configuration, PNG output, and weather failure handling. The running API has been checked for authorization and the complete task lifecycle. The native plugin has been rendered offscreen using this Kindle's installed KOReader runtime and checked for screen overflow and ordinary taps staying open.

For SSH deployment, install `paramiko` into the project virtual environment. `tools/kindle_remote.py` uses an existing verified host key in `data/known_hosts`, port 2222, root, and KOReader's temporarily enabled passwordless mode. `--deploy` uploads the plugin and pairing key, checks upload hashes, and validates Lua syntax. Turn off passwordless SSH after deployment. It is not needed during normal dashboard use.

The renderer remains available for image exports:

```powershell
python dashboard.py render --demo --config config.example.json --todos todos.example.json
```

## References

- [KOReader](https://github.com/koreader/koreader)
- [KindleModding scriptlets](https://kindlemodding.org/kindle-dev/scriptlets.html)
- [WinterBreak2](https://kindlemodding.org/jailbreaking/WinterBreak2/)
- [Open-Meteo weather API](https://open-meteo.com/en/docs)

Local Git repository; no GitHub remote configured.

## Landscape theme

The plugin automatically rotates to landscape while open. Its layout, pagination, blank-space taps, and restoration of the previous orientation have been checked with the Kindle runtime. The artwork is a static companion, not a continuously animated sprite, to suit e-ink refresh behavior.

The source sprite and attribution are in `kindle/kindledesk.koplugin/assets/`. The attempted image-generation prompt and its failed outcome are recorded in `assets/ATTRIBUTION.md`; the installed image comes from PokeAPI.

## Rotating companions and biomes

Tap the Pokémon image to meet the next companion. The 12-member collection cycles without immediate repeats: Pikachu, Squirtle, Bulbasaur, Charmander, Jigglypuff, Psyduck, Eevee, Mewtwo, Snorlax, Dratini, Meowth, and Mew. The last selection is saved on the Kindle in `kindle-desk/companion.txt`.

The five-minute update also advances the companion while the dashboard is open and awake. It waits while a task editor or confirmation is open. Tapping the companion works offline because every sprite is installed locally.

Each companion has an associated grassland, forest, beach, or cave battle scene. Terrain is drawn by native pixel graphics in `theme.lua`. Weather has a condition icon, and the Trainer Quest Log uses a game-style completion bar. Tasks retain all add, edit, completion, and delete controls; there are three tasks per page.

Native checks in `tests/native_biomes.lua` render all twelve sprites and four biome previews, check bounds, exercise companion taps and timed cycling, confirm blank taps do nothing, and check orientation restoration. Run on the Kindle from the KOReader directory with its LuaJIT runtime; this writes preview images but preserves the selected companion and tasks.
