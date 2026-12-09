# Kindle Desk

A personal e-ink desk dashboard with date, weather, tasks, and a configurable note. Weather defaults to New Delhi. Pokémon is deferred.

Target: owner-reported Kindle 8th generation, firmware 5.16.2.1.1, WinterBreak2 and KOReader installed. Default image is 600×800; confirm the exact panel before device testing.

## Current capabilities

Python renders a grayscale PNG. A small HTTP server provides a browser preview that refreshes every five minutes and `/dashboard.png`. Weather from Open-Meteo is cached for 15 minutes. Observation time and offline/cache status are visible. Tasks are editable JSON.

The Kindle scriptlet fetches and displays one image per launch through installed FBInk. **The device adapter is untested on hardware.** Native UI or sleep may overwrite it. Automatic Kindle wake, exclusive fullscreen ownership, touch controls, and battery behavior are not implemented. The displayed time is a render timestamp, not a ticking clock. A reachable computer must remain on for live updates.

## Windows setup

Run in this directory:

```powershell
python -m venv .venv
.\.venv\Scripts\python -m pip install -r requirements.txt
Copy-Item config.example.json config.local.json
New-Item -ItemType Directory -Force data
Copy-Item todos.example.json data/todos.json
.\.venv\Scripts\python dashboard.py render --demo
.\.venv\Scripts\python dashboard.py serve --bind 0.0.0.0
```

Open http://localhost:8080 on your computer. Stop with Ctrl+C. Omit `--demo` for live weather. An offline preview without copying configuration:

```powershell
python dashboard.py render --demo --config config.example.json --todos todos.example.json
```

Edit `config.local.json` for city label, coordinates, timezone, temperature unit, dimensions, font path, and note. Changing the city label does not geocode it: also change coordinates. Edit `data/todos.json` for tasks and their `done` flags. Each image request reloads these files. The first six tasks are displayed with an overflow count; put priorities first. Personal data, configuration, caches, and output are git-ignored.

The default server binding is localhost. `--bind 0.0.0.0` exposes the read-only dashboard to your LAN without authentication. Use a trusted private network; allow the port through Windows Firewall only if needed. Only the preview and image routes are served. Do not forward this port to the internet.

## Kindle installation: manual refresh

Scriptlet is the correct term. The current KindleModding homebrew guide describes KUAL as obsolete and recommends library-launchable `.sh` files. This project uses scriptlets and leaves KOReader intact.

1. Connect Kindle over USB and create `kindle-desk` at the visible storage root.
2. Copy `kindle/server-url.example.txt` into it as `server-url.txt`.
3. Set the first line to `http://YOUR-PC-LAN-IP:8080/dashboard.png`. Find the Wi-Fi IPv4 address with `ipconfig`; localhost would point to the Kindle itself.
4. Copy `kindle/Kindle Desk.sh` into `documents`. Preserve LF line endings; Git is configured accordingly.
5. Safely eject, connect both devices to the same Wi-Fi, start the host server, leave KOReader, and open **Kindle Desk** from the native library.
6. Relaunch for another image. Normal navigation or sleep/wake returns to the native UI. No framework services or sleep settings are changed.

Requires working scriptlet support, image-capable FBInk, and curl or wget. No binaries, hotfixes, or firmware changes are installed. If the script does not appear, consult the current scriptlet guide.

Inspect `kindle-desk/dashboard.log` over USB if it fails. Failed downloads preserve the previous PNG. If reboot interrupted a refresh, remove the empty `kindle-desk/refresh.lock` directory before retrying. If the image flashes and disappears, record that behavior: fullscreen/UI ownership is the next hardware integration step.

To uninstall, remove the copied scriptlet and `kindle-desk` folder. No system changes need undoing.

## Checks and next steps

```powershell
python -m unittest discover -s tests -v
```

Tests cover PNG dimensions, long/overflow tasks, missing weather, and cache isolation after a location change. Next: validate launch, rendering, and return-to-reader on the actual Kindle, then implement unattended refresh and power management based on its available tools. Do not assume the current script is a persistent screensaver.

## References

- [Current KindleModding homebrew guide](https://github.com/KindleModding/kindlemodding.github.io/blob/main/content/jailbreaking/whats-next/installing-homebrew.md)
- [Scriptlet developer guide](https://kindlemodding.org/kindle-dev/scriptlets.html)
- [WinterBreak2](https://kindlemodding.org/jailbreaking/WinterBreak2/)
- [FBInk](https://github.com/NiLuJe/FBInk)
- [Open-Meteo weather API](https://open-meteo.com/en/docs)

Local Git repository only; no GitHub remote is configured.

## KOReader display fix

The native scriptlet was confirmed to draw successfully, but the Kindle Home UI immediately repaints over it. Use `kindle/kindledesk.koplugin` in `/mnt/us/koreader/plugins/` instead. Restart KOReader, then choose **Kindle Desk** in its tools menu. Tap the dashboard to close; hold to refresh. It refreshes every five minutes while KOReader is awake, using the same `kindle-desk/server-url.txt`. A fetch may block input for up to 12 seconds. Sleep settings are unchanged; this is not yet an automatic wake solution.

The plugin was installed over SSH on the user's Kindle. Visual confirmation after restarting KOReader is still required. The original library scriptlet remains a display diagnostic only.
