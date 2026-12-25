# Sacred Gear QoL mods

<a href="https://kirides.github.io/sacred-bild/add-to-mod-manager.html?index=https%3A%2F%2Fraw.githubusercontent.com%2FDominikBuchner%2Fsacred-gear-qol%2Fmain%2Fmod-index.json"><img src="docs/images/gear-mod-manager.png" alt="Gear Mod Manager icon" width="56" align="middle"> <img src="https://img.shields.io/badge/Gear_Mod_Manager-Add_this_source-2e7d32?style=for-the-badge" alt="Add to Gear Mod Manager" align="middle"></a>

Have the [Gear Mod Manager](https://github.com/kirides/sacred-mod-manager)? Press the button to add this repository as a source (it asks first).

Small quality of life mods for Sacred Gold, for [Sacred Gear](https://github.com/kirides/sacred-bild).

| Mod | What it does |
|---|---|
| [Auto pickup](docs/mods/auto-pickup.md) | Items near the hero go into the backpack by themselves. |
| [Sell under value](docs/mods/sell-under-value.md) | Shift+left click sells a backpack item anywhere, for a part of its value. |
| [Always on](docs/mods/always-on.md) | Keeps the buffs you tick on the hero you play. |

## Install by hand

Download `mods.zip` from the [latest release](https://github.com/DominikBuchner/sacred-gear-qol/releases/latest) and extract it into the game folder (the one with `Sacred.exe`).

## Releasing

Change a mod, add `src/<mod>/changelog/vX.Y.Z.md`, run `python tools/make_changelog.py`, commit, run `python tools/bump_versions.py --commit` and push to `main`. The release workflow publishes `mods.zip` and writes `mod-index.json`.

## Thanks

The helper scripts in `tools/` and the release workflow come from [kirides/sacred-gear-mods](https://github.com/kirides/sacred-gear-mods).
