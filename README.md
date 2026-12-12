# PokéDesk

A custom landscape e-ink Pokétch with separate Encounter, Weather, Quests, and Party screens. Built for Kindle Basic 2 / 8th generation, firmware 5.16.2.1.1, with WinterBreak2 and KOReader already installed.

Runs independently of a laptop: tasks are stored on the Kindle, and weather is fetched directly over Wi-Fi. Native touch controls, Press Start 2P headings, VT323 readouts, and Poké Ball checkboxes give it a handheld-game feel. Grass, forest, beach, or cave scenery spans the full screen width and meets the bottom edge. Nothing is written over the terrain.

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

## No laptop server required

**Tasks, notes, catches, party, and the sleep image work entirely on the Kindle, including offline.** Weather uses the Kindle's Wi-Fi to contact Open-Meteo directly over HTTPS. No pairing key or laptop IP is needed.

Weather is cached for 15 minutes. If an update fails, the last reading stays visible and is labeled cached. Task edits never wait for a weather request. The first screen opens from local storage, then checks weather; a network request can take up to eight seconds. Updates run while PokéDesk is open and awake, not during sleep.

The old Python server and browser editor remain available as legacy tools, but **they no longer synchronize with Kindle tasks**. You can stop the old server with `.\server.ps1 Stop`.

## Install or update

Copy the entire `kindle/kindledesk.koplugin` directory, including its assets, into `koreader/plugins` on the Kindle. Safely eject and restart KOReader, then open **Tools → Pokétch**. No Python installation or laptop server is required for normal use.

For SSH deployment, the optional PC helper needs Python, Pillow, and Paramiko. `tools/kindle_remote.py HOST --deploy` uses port 2222, root, KOReader's temporary passwordless mode, and a previously verified host key in `data/known_hosts`. Upload hashes and Lua syntax are verified. Passwordless SSH can be turned off after deployment.

On the first SSH deployment, existing PC tasks and the trainer note are copied to local Kindle storage. Existing Kindle `local-data.json` and `config.json` are never overwritten by later deployments. For a manual USB update, the plugin imports the previous Kindle `state-cache.json` on its first launch. Existing catches are preserved. Malformed task/collection files are reported and left untouched.

## Configuration and backups

Edit `kindle-desk/config.json` on Kindle storage to change weather location. If absent, New Delhi and Celsius are used:

```json
{
  "city": "New Delhi",
  "latitude": 28.6139,
  "longitude": 77.2090,
  "timezone": "Asia/Kolkata",
  "temperature_unit": "celsius",
  "utc_offset_seconds": 19800
}
```

Changing the city label does not geocode coordinates. Set latitude/longitude and the IANA timezone together; `utc_offset_seconds` is the clock fallback until the first successful weather request. The API supplies the current timezone offset thereafter. Reopen PokéDesk after changing this file.

| Kindle file | Purpose |
| --- | --- |
| `kindle-desk/local-data.json` | Tasks, stable IDs, and trainer note |
| `kindle-desk/config.json` | Weather location and units |
| `kindle-desk/weather-direct.json` | Cached weather and its location |
| `kindle-desk/collection.json` | Current encounter and caught collection |
| `kindle-desk/screensaver/bg.png` | Your original sleep image |
| `kindle-desk/sleep-screen/bg.png` | Fitted sleep image generated by PokéDesk |

Back up the `kindle-desk` folder to preserve your tasks, catches, and image. Personal data, images, logs, and keys are excluded from Git. The old `server-url.txt` and `api-token.txt` are no longer read by the plugin. To uninstall, remove the plugin directory and restart KOReader; keep `kindle-desk` if you want to restore your data later.

## Verification

```powershell
python -m unittest discover -s tests -v
```

The Python tests cover the legacy server and renderer. Install optional `lupa` to also run the sleep-control tests. `tests/native_localdata.lua` exercises the standalone task store, migration, failed writes, weather caching, changed locations, and corrupt-file preservation using isolated test files. Run it with KOReader LuaJIT and the optional `live` argument to verify direct HTTPS weather.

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
