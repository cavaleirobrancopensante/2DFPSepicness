# 2D FPS Epicness

**Play in your browser: https://cavaleirobrancopensante.github.io/2DFPSepicness/**  (or on Windows:
[2DFPSEpicness_windows.zip](https://cavaleirobrancopensante.github.io/2DFPSepicness/2DFPSEpicness_windows.zip))

A survival shooter of painted pixel sprites, set in the world of [Triumviwar](https://triumviwar.github.io/). The
shooting of the old sprite shooters, the scavenging and building of a survival game: one musket, one hatchet, and an
island that wants you dead.

- **By day** fell trees, break ore, search the houses, cook, craft and build a camp of walls, floors, doors and claw traps.
- **By night** the bell tolls and the enemy comes to you, stronger each time.
- **Three enemies**, who hate each other as much as you: the reptilian **Brood**, the **Clockwork**, and the **rebels**.
- **A new island every game**, turned, mirrored and reshuffled, on Easy, Normal or Hard.
- **Enemies find their way**: round your walls to the gap you left, or through them if there is none.
- **Win** by clearing the Rebel Fort, breaking the Foundry's Gearknights and slaying the Tyrant in the Brood Nest.

| Key | |
|---|---|
| W A S D, Shift, Space | walk, run, jump |
| Left button | fire, strike, eat, drink |
| Right button | aim the musket, lunge with the sabre |
| R | reload (or turn what you are building) |
| E | open, drink, pray, cook, sleep |
| 1-8, wheel | belt |
| Q | battle cry: staggers everything near you |
| Tab / B / M | pack, crafting and skills / building / map |

On a phone, painted buttons appear on the first touch.

## For developers

Godot 4.7, GDScript, Compatibility renderer. Open the folder in Godot and press play.

- `scripts/data.gd` holds every number: items, weapons, creatures, recipes, buildings, skills.
- `scripts/world.gd` makes the island; `main.gd` runs days, attacks, deeds and saving; `player.gd`, `foe.gd`, `thing.gd`
  are the player, the creatures, and everything you can open, break or build; `hud.gd` paints the glass and the menus.
- `art/chatgpt/` keeps the sheets drawn in ChatGPT; `tools/cut_sprites.py` cuts them into `assets/`.
- `test/check.tscn` plays through every system: `godot --headless --fixed-fps 60 --path . res://test/check.tscn`.
  `test/islands.tscn` walks many islands, `test/siege.tscn` tries enemies against walls, `test/bot.tscn` fights whole
  nights to tune the difficulty, and `test/shots.tscn` takes pictures.

Credits: [CREDITS.md](CREDITS.md). Made by Salgarellius Catholic Games with the help of AI.
