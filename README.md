# Kindle Desk

A personal e-ink desk dashboard for an already-jailbroken Kindle.

Status: repository and project brief only. No executable dashboard or device installation yet.

## Device

- Kindle 8th generation (reported by owner; exact model and screen dimensions to confirm)
- Firmware: 5.16.2.1.1
- Jailbreak: WinterBreak2 (already installed)
- KOReader: already installed
- KUAL / scriptlet launch support: to confirm

## Terminology

The project is a **Kindle desk dashboard**, a homebrew application. A **scriptlet** is a valid Kindle term for a launchable script; a **KUAL extension** is an alternative launcher integration. The launch method depends on what works on this device. KOReader is the installed reading application, not the jailbreak.

## Initial scope

- Readable to-do list
- Local weather, with an explicit last-updated time
- Date and optional clock
- High-contrast layout appropriate for e-ink
- Manual launch and a clear way to return to reading

Pokémon sprites, character artwork, and animations are deferred until explicitly requested.

## Proposed approach (not implemented)

Start with a static dashboard image to verify sizing and legibility. Then add to-do data and weather. One possible architecture is a computer or home server rendering a grayscale image, with the Kindle periodically fetching and displaying it. This requires that host to remain reachable. An on-device alternative should be considered if standalone operation matters more.

Confirm the hosting preference before committing to either architecture. Use a slow refresh cadence suitable for weather and tasks; a second-by-second clock is unnecessary. Decide sleep/wake behavior only after confirming the available device tools. Preserve the last successful display when an update fails and show stale-data timestamps.

## Next decisions

1. Confirm whether to implement now or only prepare this repository.
2. Confirm the exact Kindle model and working launch method (how KOReader opens).
3. Choose standalone operation or a computer/home-server companion.
4. Choose weather city, units, and portrait/landscape orientation.
5. Choose a to-do source: a local file is a simple first version; service integrations can follow.

## Milestones

1. Static layout preview using sample data.
2. Manual display on the Kindle and return-to-reader verification.
3. Weather and to-do data with visible freshness and failure handling.
4. Periodic refresh and measured sleep/battery behavior.
5. Optional character sprite, only after requested.

No firmware changes, jailbreak installation, or automated device deployment are part of the scaffold.

## References

- [Official WinterBreak2 guide](https://kindlemodding.org/jailbreaking/WinterBreak2/) — identifies the jailbreak and uses the term scriptlets.
- [Existing KUAL/eips dashboard example](https://github.com/AstroAnmol/kindle-trmnl-dashboard) — architecture reference, not a verified compatibility guarantee for this device.

This repository is local. No GitHub remote has been created.
