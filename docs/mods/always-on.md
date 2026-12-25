# Always on

Keeps buffs on the hero you play: each ticked buff is cast again once it has run out.

## What you need

[Sacred Gear](https://github.com/kirides/sacred-bild) and the mod itself in your `mods` folder.

## How to use it

Press **F4** and tick the buffs to keep up. The list holds the combat arts and spells your hero casts on themself. The choice is kept per savegame and class. The arrows set the priority: with several buffs to cast, the one at the top goes first.

- A buff is cast again only once the old one is gone and its cooldown is over.
- The Dwarf's Entrench is only cast with an enemy near.
- Of the Daemon's flight and forms only one can be ticked, and none is cast while flying.
- With *At once*, a held left button is let go for the cast and pressed again afterwards. This needs Sacred Gear 0.33 or later ([kirides/sacred-bild#34](https://github.com/kirides/sacred-bild/pull/34), not released yet); with older versions casts often fail while the button is held.
- Single player only.

## Settings

Open the Mods screen with **F11** and pick the mod.

| Setting | What it does |
|---|---|
| Always on | Off: nothing is cast by itself. |
| Cast | *When the hero stands* (default) leaves your orders alone. *At once* keeps buffs up without gaps but breaks off what the hero is doing. |
