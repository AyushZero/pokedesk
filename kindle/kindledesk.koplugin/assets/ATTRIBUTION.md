# Pokémon artwork

`pikachu.png` is the classic monochrome Pikachu sprite distributed by the public
[PokeAPI sprites repository](https://github.com/PokeAPI/sprites).

Source: https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/versions/generation-i/red-blue/gray/25.png

Pokémon character artwork belongs to its respective owners. This is a personal fan dashboard, not an official Pokémon product.

The file is used unchanged and scaled by KOReader at display time.

An initial built-in image-generation attempt failed with an output moderation error;
no generated artwork is included. Its prompt was:

> Use case: stylized-concept. Asset type: monochrome mascot illustration for a small e-ink Pokemon desk dashboard, shown at about 220 x 200 pixels. Subject: one cute recognizable Pikachu sitting calmly with a tiny Pokeball beside its feet, full body including ears and lightning tail. Retro handheld-game pixel-art style, bold black pixel outlines, white fill, very limited black-and-white stippled shading. Pure white background, centered compact composition, clear silhouette, minimal empty margins. No text, no border, no scenery, no gradients, no color. Designed to stay legible on a 167dpi black-and-white e-ink display.


Additional unchanged sprites use the same PokeAPI generation-i/red-blue/gray source directory, with IDs 1, 4, 7, 39, 52, 54, 133, 143, 147, 150, and 151. The filename is the Pokémon ID followed by `.png`.

Grass, forest, beach, and cave scenery and weather icons are original code-drawn pixel graphics in `theme.lua`; they are not extracted game backgrounds.


The expanded roster contains 1,025 species from PokeAPI. For IDs 1–151, sprites use `sprites/pokemon/versions/generation-i/red-blue/gray/{id}.png` (ID 25 is stored locally as `pikachu.png`). Later species use their default Pokémon sprite from `sprites/pokemon/{default_pokemon_id}.png`. The sprites are stored unchanged; the Kindle renders them in grayscale. Names and types are generated from https://github.com/PokeAPI/pokeapi/tree/master/data/v2/csv by `tools/build_roster.py`. Alternate forms are not separate collection entries.
