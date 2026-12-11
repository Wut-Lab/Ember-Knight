# Ember Knight

<p align="center">
  <img src="EKbanner.png" alt="Ember Knight banner" width="600">
</p>

A tower defense roguelike. You play as **Char**, the spirit of a campfire, who defends his family without question. Keep increasingly difficult waves of enemies from putting out the fire at night and leaving the stagecoach in the dark.
<br>
<br>

## <a href="https://wut-lab.github.io/Ember-Knight/">Play</a>
## <a href="https://github.com/Wut-Lab/Ember-Knight/discussions/1">General Discussion</a>
<br>
<br>

<p align="center"><img src="docs/gameplay.gif" alt="Gameplay: Char defending the campfire on the first night" width="400"></p>
<p align="center">A ⭐ on this repo helps other people find it!</p>
<br>
<br>

## Info and Controls
Play in the browser at the link above, or open the folder in **Godot 4.3** (or a newer 4.x) and press Play. It works on PC and mobile, with touch, mouse, keyboard and gamepad.

- **Place a die:** tap a die, then a glowing tile, or drag it there. Keys `1`–`4` pick a die.
- **Reroll:** `Space` or the Roll button.
- **Start the wave:** `Enter` or the Fight! button.
- **Pause:** `Esc`.
- **Boss briefing:** tap the boss bar.

Build defenses, roll dice and swear oaths to protect the fire, then travel the road between nights.
<br>
<br>

## Files
- `project.godot`: the Godot project. Open it to run the game.
- `scenes/`: the title screen and the run.
- `scripts/autoload/`: global state (profile, the current run, audio, button feel).
- `scripts/title/`, `scripts/ui/`: the title screen, menus and shared UI pieces (style, icons, dice).
- `scripts/game/defs.gd`: the game's content and numbers (dice, defenses, spirits, oaths, stops, riders).
- `scripts/game/battle/`: the night itself: the board, Char, defenses, spirits and their effects.
- `scripts/game/screens/`: the screens between battles (map, travel, dawn, loadout, end of run).
- `scripts/game/events/`: road events, built on `road_event.gd`.
- `scripts/game/art/`: drawn art shared across screens (the camp, Char's outfits, caravan riders).
- `shaders/`, `assets/`: shaders, audio, fonts and images.
- `tools/`: art and audio generators, the balance curve dump, and a bench scene for screenshots.
- `EKbanner.png`, `docs/`: images for this README and the discussions (kept out of the web build).
- `.github/workflows/pages.yml`: builds the web version and publishes it to GitHub Pages.
