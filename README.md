# PokéDesk

A custom landscape e-ink Pokétch with separate Encounter, Weather, Quests, and Party screens. Built for Kindle Basic 2 / 8th generation, firmware 5.16.2.1.1, with WinterBreak2 and KOReader already installed.

Native touch controls, Press Start 2P headings, VT323 readouts, and Poké Ball checkboxes give it a handheld-game feel. Grass, forest, beach, or cave scenery spans the full screen width and meets the bottom edge. Nothing is written over the terrain.

## Screenshots

These are actual offscreen renders from the Kindle's KOReader runtime, using sample tasks, sample weather, and an isolated test collection. They are not photos of the physical panel and do not represent the user's catches.

| Encounter | Quests |
| --- | --- |
| ![Encounter screen](docs/screenshots/encounter.png) | ![Quests with Poké Ball checkboxes](docs/screenshots/quests.png) |

| Weather | Party |
| --- | --- |
| ![Weather screen](docs/screenshots/weather.png) | ![Caught Pokémon party](docs/screenshots/party.png) |

## On the Kindle

After updating, restart KOReader and open **Tools → Pokétch** (formerly Kindle Desk).

- **Encounter:** clock, current habitat, and a wild Pokémon. Tap the Pokémon or **Next** to change it. **Catch** always succeeds and adds it to the local party. Duplicate catches are not added twice.
- **Weather:** city, current conditions, observation time, source, and update button. Freshness and attribution live here, not along the scenery.
- **Quests:** tap a Poké Ball to complete/reopen a task. A filled top means complete. Tap the text to edit, **x** to delete with confirmation, **+ Quest** to add, or **Note** to edit the trainer note. Five tasks per page.
- **Party:** caught Pokémon, six per page. Tap a member to visit it on the Encounter screen. The collection includes **1,025 species across nine generations** (one default form per species).
- The small **X** at the top exits and restores the previous reading orientation. Blank space and terrain do not close the app.
- **Sleep:** displays your own full-screen image and suspends the Kindle. Wake with the physical power button to return to PokéDesk. This uses real sleep, not an image viewer left running.

### Your sleep image

Place your PNG at `kindle-desk/screensaver/bg.png` on Kindle storage (create the folder if needed). Keep only that image in the folder. For SSH deployment, place `bg.png` in this PC repository's root; the deploy helper validates and copies it automatically. The personal image is excluded from Git and the public repository.

Tap **SLEEP** in the top bar. PokéDesk prepares a center-cropped grayscale copy in `kindle-desk/sleep-screen/bg.png`, then configures KOReader's standard screensaver to show it with no added message. This also supports older KOReader versions without crop-to-fit. These settings apply when sleeping with the power button while KOReader is running. Wake returns to the dashboard. Replace the source `bg.png` and tap **SLEEP** again to change the picture; KOReader's screensaver settings can restore another sleep style. Full shutdown and sleeping outside KOReader are not controlled by this plugin.

A new encounter appears on the five-minute update while open and awake. Encounters favor uncaught species and never repeat the current Pokémon immediately. Edits and confirmation dialogs pause that update. The Encounter clock repaints once a minute. This is not continuous animation.

## Does the laptop server need to run?

**Yes for live weather and task changes.** The Kindle connects to the Python server over Wi-Fi. Keep the laptop awake and connected to the same network.

**No for catching, the party, companion changes, or viewing cached data.** Collection data lives on the Kindle and works offline. The app can open even without a cached server response; weather/tasks then remain unavailable until the server is reachable. Failed task edits are reported, not silently queued.

The server can run hidden in the background, so closing an old PowerShell window does not prove it stopped. From this directory:

```powershell
.\server.ps1 Status
.\server.ps1 Start
.\server.ps1 Stop
```

`Start` runs it in the background and writes logs to `data/server.stdout.log` and `data/server.stderr.log`. It does not register a Windows startup task. After a reboot, start it again. For a visible foreground server:

```powershell
.\.venv\Scripts\python dashboard.py serve --bind 0.0.0.0
```

## Fresh PC installation

```powershell
python -m venv .venv
.\.venv\Scripts\python -m pip install -r requirements.txt
Copy-Item config.example.json config.local.json
New-Item -ItemType Directory -Force data
Copy-Item todos.example.json data/todos.json
.\server.ps1 Start
```

Copy the example files only on a fresh installation; keep existing personal data when updating. Open http://localhost:8080 for the companion browser editor. Paste the key from `data/api-token.txt` to pair that browser session.

The browser editor remains a task-management companion; the Pokétch interface runs natively on the Kindle. Its default bind address is localhost. `--bind 0.0.0.0` exposes it on your LAN. The API needs the pairing key, but the optional legacy `/dashboard.png` export is public on that LAN. Do not expose this development server to the public internet.

## Configuration and storage

`config.local.json` controls weather city, latitude/longitude, timezone, units, note, and legacy image-export size. New Delhi and Celsius are the defaults. Changing the city label alone does not geocode coordinates.

| File | Purpose |
| --- | --- |
| PC `data/todos.json` | Persistent tasks with stable IDs |
| PC `data/api-token.txt` | Browser/Kindle pairing key |
| Kindle `kindle-desk/server-url.txt` | PC image URL; plugin derives the API address |
| Kindle `kindle-desk/api-token.txt` | Matching pairing key |
| Kindle `kindle-desk/collection.json` | Current encounter and caught collection |
| Kindle `kindle-desk/state-cache.json` | Last successful weather/task state |

Back up `collection.json` to preserve catches. Updating plugin files does not overwrite it. A malformed collection file is preserved and reported instead of silently replaced. Personal files, keys, logs, and caches are excluded from Git.

If the PC changes IP address, update `server-url.txt` on the Kindle. A router DHCP reservation can keep it stable. Weather is cached for 15 minutes; task refreshes do not force a new weather API request within that period. KOReader's sleep settings remain in effect; automatic wake and unattended power management are not implemented.

## Install or update the Kindle plugin

Copy the entire `kindle/kindledesk.koplugin` directory, including `assets/fonts`, into the Kindle's `koreader/plugins` directory. Create `kindle-desk` at the visible storage root with:

- `server-url.txt`: for example `http://YOUR-PC-IP:8080/dashboard.png`.
- `api-token.txt`: contents of the PC's generated `data/api-token.txt`.

Safely eject and restart KOReader. The original `Kindle Desk.sh` library scriptlet was a display diagnostic; use **Tools → Pokétch** for this app. KUAL and firmware changes are not needed.

For SSH deployment, install `paramiko` into the project's virtual environment. `tools/kindle_remote.py HOST --deploy` uses port 2222, root, KOReader's temporary passwordless mode, and the previously verified host key in `data/known_hosts`. Upload hashes and Lua syntax are verified. Passwordless SSH can be turned off after deployment.

To uninstall, remove the plugin directory and restart KOReader. Keep `kindle-desk/collection.json` if you want to retain catches for a later reinstall.

## Verification

```powershell
python -m unittest discover -s tests -v
```

The Python tests cover persistent task changes, stable IDs, rejected invalid edits, note updates, image exports, and weather failures.

`tests/native_poketch.lua` runs from the Kindle's KOReader directory using its LuaJIT runtime. It uses an isolated temporary collection and sample state. It validates all four screens and all 1,025 companions, bundled font loading, catching and deduplication, persistence, party selection, Poké Ball toggles, pagination, timed/tapped encounters, safe terrain hit bounds, orientation restoration, and corrupt-file preservation. It also produces the screenshots above.

## Credits

Pokémon sprites come from [PokeAPI sprites](https://github.com/PokeAPI/sprites); rights belong to their respective owners. This is a personal fan project. See [art attribution](kindle/kindledesk.koplugin/assets/ATTRIBUTION.md).

[Press Start 2P](https://github.com/google/fonts/tree/main/ofl/pressstart2p) and [VT323](https://github.com/google/fonts/tree/main/ofl/vt323) are bundled under the SIL Open Font License; license texts are included beside the font files. Terrain and Poké Ball controls are code-drawn graphics.

Built on [KOReader](https://github.com/koreader/koreader), with weather from [Open-Meteo](https://open-meteo.com/en/docs).

Public repository: [AyushZero/pokedesk](https://github.com/AyushZero/pokedesk).

## Full Pokédex

All 1,025 species currently available in the PokeAPI dataset are included. Gen 1 uses classic monochrome sprites; later generations use standard sprites rendered in grayscale by the e-ink display. Alternate forms and cosmetic variants are not counted as separate species. The whole sprite collection occupies about 1 MiB on disk.

`tools/build_roster.py` downloads and verifies the sprite collection and generates `companions.lua` from PokeAPI names and types. Existing encounter indices are preserved when expanding the collection, and catches are stored by stable species ID. Habitat assignments are themed display choices rather than game encounter-location data.

![Later-generation encounter with Sleep button](docs/screenshots/national-dex.png)
