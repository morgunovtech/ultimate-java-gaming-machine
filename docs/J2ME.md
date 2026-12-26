# J2ME Loader settings: what was measured

The menu and `games.sh set` set the values below. They were chosen by measuring on a Qin F22
Pro (Android 12, 640×960, J2ME Loader 1.9.1) on 2026-12-24, with frames counted
by SurfaceFlinger and processor time taken from `/proc`. Load is in % of one
core; the phone has eight. Each figure is one run of 5–6 seconds, so a
difference of a few per cent means nothing.

| Scene | Drawing (`GraphicsMode`) | Limit | Frames/s | Load |
|---|---|---|---|---|
| Stalker, 3D scene | OpenGL (1) | 30 | 30 | 61% |
| Stalker, 3D scene | OpenGL (1) | none | 59 | 123% |
| Stalker, 3D scene | hardware canvas (3) | 30 | 24 | 114% |
| 3D Car Parking, menu | OpenGL (1) | 30 | 30 | 25% |
| 3D Car Parking, menu | hardware canvas (3) | 30 | 30 | 28% |

- **OpenGL.** The only mode that held 30 frames in the 3D scene. Modes 0 and 2
  were not measured in the 3D scene.
- **30 frames per second.** Half the load of no limit. Stalker's text scrolled
  at the same speed with and without it. A game that counts time in frames would
  run slower: give it `FpsLimit=0` in `config/j2me-games.tsv`.
- **Full screen** (`ScreenScaleType` 2). Few games are 2:3 like this screen, so
  most are stretched: 240×320 by 12%, 320×240 held upright twice as tall.
- **Doom RPG** adapts to any size, but only its menu: the game itself keeps black
  bands on a tall screen. 240×240 left the smallest ones of the four sizes tried
  (176×208, 240×240, 240×320, 240×360).

- **Upright** is `Orientation` 2. The value 0 follows the phone: turn it on its
  side and the game turns too, away from the keypad.

Not measured: battery life.

## Keys and pace

2026-12-25, 30 presses each. The time runs from the key's event in the kernel to the first
changed frame in a screen recording. The display comes on top, and the keypad's own filter
against double presses: about 32 ms by the device tree, not measured. The list of 1.0.1 was
not measured.

| Where | Median | 9 of 10 within | Slowest |
|---|---|---|---|
| Stalker 2D, choosing a letter, limit 30 | 38 ms | 49 ms | 51 ms |
| List of games | 57 ms | 68 ms | 91 ms |
| The same list when it started a program (`stty`) for every key | 74 ms | 118 ms | 131 ms |

Need for Speed Shift, 24 s of a race: 24.5 frames per second, half of the frames 33 ms
apart, 40% 50 ms, 1.3% longer (88 ms at most). The phone was cool (28 °C). MediaTek's frame
governor (FPSGO) had set itself a target of 23 frames for the game and kept the processor
at 0.8–1.1 GHz of 1.8–2.0 most of the time.

The race without FPSGO (`/sys/kernel/fpsgo/common/fpsgo_enable`), 2026-12-25: two races, on and
off in turn within each, the other order in the second, four stretches of about 14 s for each.

| FPSGO | Frames/s | Longer than 52 ms | Slow cores |
|---|---|---|---|
| on, as the phone has it | 25.4–29.4 | 20–36%, mean 27% | 0.8–1.2 GHz |
| off | 28.9–29.9 | 11–16%, mean 14% | 1.3–1.4 GHz |

The phone stayed at 32–33 °C. What it costs in charge was not measured, so nothing switches it off.

The watcher of the games mode takes 2–2.5% of one core of eight, in the list and in a game.

## Neoclassic mode

Neoclassic (`scripts/games.sh set --neo --apply` for all games) adds a smoother picture on top of the
settings above; `--classic --apply` takes these filters
off, `qin-lcd` included, and turns smoothing off unless the game has its own
`ScreenFilter` in `config/j2me-games.tsv`. Any other shader stays with `--classic`;
`--neo` replaces it, and the old settings are kept on the phone (`/data/adb/j2me-menu/state/previous`). Speed, size, sound and
keys are the same in both.

Drawn games get the `qin-smooth` filter: a shader that rounds the steps of
enlarged pixels. 3D games get the plain soft filter; they are known by the two
usual 3D libraries (M3G and Mascot Capsule), so a game that draws 3D by itself
counts as drawn. Frames and processor load
did not change; the graphics chip went from 1% to 12–22%. If a shader file is
missing or broken, the game runs with the ordinary picture. `qin-sharp` and
`qin-lcd` can be picked in the emulator's own menu; both need the screen filter
turned on in the game's settings. A game that needs another
filter is named in the fourth column of `config/j2me-games.tsv`.

Every screen pixel on a border of game pixels is divided there and mixed by area. The filter
of 1.1.0 took the mean of four fixed points instead, and at 240 → 640 a stroke one game pixel
wide came out 2.5 or 3 pixels wide, by its place. Measured in screenshots of Stalker 2D: 2.51 and
3.01 before, 2.67 everywhere now, the slopes as smooth as they were. Bounce Tales, 12 s of rolling,
twice each: 29.8 frames per second with both, the graphics chip 20% before and 22% now, at its
lowest frequency.

Tried and left out:

- **Other instruments for MIDI music** (sound banks TimGM6mb and GeneralUser GS).
  By ear, on the phone's own speaker, the standard sound was the better one. They
  also cost up to half a core while a tune plays (Prince of Persia 3: 15% → 66%)
  and 12 or 63 MB of memory. A bank can still be chosen in the emulator's menu.
- **The emulator's speed switches** (`ImmediateMode`, `ParallelRedrawScreen`,
  `HwAcceleration`): nothing beyond noise on three heavy games.

## Games that were run

2026-12-24, all at 240×320 with the settings above, keys pressed for 120 ms by a
script. Frames differ because most games set their own pace: Metal Slug 3 gives
8–10 with and without the limit.

| Genre | Game | Reached | Frames/s | Load |
|---|---|---|---|---|
| Racing | Need for Speed Shift (3D) | race | 24–30 | 75–94% |
| Racing | Asphalt 6 | race | not measured | not measured |
| Action | Gangstar 2 | first mission | 24 | 80% |
| Action | Modern Combat 2: Black Pegasus | first level | 16 | 45% |
| Action | Metal Slug 3 | first level | 8 | 35% |
| Action | Zombie Infection | first level | 21 | 80% |
| Platformer | Assassin's Creed Revelations | first level | 15 | 47% |
| Platformer | Prince of Persia: The Two Thrones | first level | 12 | 26% |
| Platformer | Soul of Darkness | first level | 19 | 72% |
| Platformer | Bounce Tales | first level | 30 | 58% |
| Puzzle | Diamond Rush | first level | 19 | 23% |
| Arcade | Block Breaker 2 Deluxe | first level | 30 | 67% |
| Fighting | Ultimate Mortal Kombat 3 | fight | 30 | 80% |
| Sport | Real Football 2012 | match | 21 | 130% |
| RPG | Dungeon Hunter 3 | first level | 24 | 62% |
| RPG, first person | Wolfenstein RPG | first level | 30 | 74% |
| RPG | Heroes Lore | character selection only | 19 | 27% |
| Space | Galaxy on Fire 2 | flight | 29 | 86% |
| Strategy | Civilization V | map | 24 | 62% |
| Strategy | Worms 2011: Armageddon | battle | 19 | 58% |
| Strategy | Townsmen 6 | map | 12 | 28% |
| Strategy | Ancient Empires II | map | 15 | 22% |

Thirty more, the same day, with the neoclassic filter on. A low number may be a
menu or a still scene, not the speed of the game:

| Genre | Game | Reached | Frames/s |
|---|---|---|---|
| Horror | Alien Quarantine | intro | 16 |
| Horror | Resident Evil: Degeneration | first mission | 10 |
| Horror | Resident Evil: The Missions | mission menu | 17 |
| Horror | Resident Evil: Uprising | first level | 24 |
| Horror | Silent Hill | tutorial | 19 |
| Horror | Silent Hill 2 | tutorial | 19 |
| Horror | Silent Hill 3 | first scene | 24 |
| Horror | Call of Cthulhu: The Darkness Within | main menu | 10 |
| Horror | Dead Rising | menu | 25 |
| Horror | Zombie Infection 2 | first level | 19 |
| RPG, first person | Doom II RPG | intro | 30 |
| RPG, first person | Orcs & Elves | first level | 30 |
| RPG, first person | Orcs & Elves II | intro | 30 |
| Shooter, first person | Alien Shooter 3D | first level | 11 |
| Shooter, first person | Army Rangers 3D | first scene | 13 |
| Shooter, first person | Contr Terrorism 3D | weapon shop | not measured |
| Shooter, first person | Duke Nukem Mobile 3D (3D) | first level | 18 |
| Shooter | BioShock | intro | 25 |
| Shooter | Brothers in Arms: Earned in Blood | first mission | 12 |
| Shooter | Far Cry 2 | intro | 24 |
| Shooter | Ghost Recon: Future Soldier | first briefing | 16 |
| Shooter | Medal of Honor 2010 | first level | 15 |
| Shooter | Modern Combat 4 | first level | 16 |
| Shooter | N.O.V.A. | first level | 15 |
| Stealth | Metal Gear | first level | 16 |
| Stealth | Splinter Cell: Pandora Tomorrow | first level | 15 |
| Stealth | Splinter Cell: Chaos Theory | first mission loading | 8 |
| Stealth | Splinter Cell: Double Agent | first level | 12 |
| Stealth | Splinter Cell: Conviction | first mission loading | 15 |
| Adventure | S.T.A.L.K.E.R. Mobile 2D | map | not measured |

Long runs with the filter on, keys pressed all the time, charging over USB:

| Game | Ran | Frames/s | Load | Battery |
|---|---|---|---|---|
| Splinter Cell: Pandora Tomorrow | 10 min | 15 | 115% | 30.3 → 30.9 °C |
| Duke Nukem Mobile 3D | 10 min | 30 | 37% | 31.0 → 30.5 °C |
| Need for Speed Shift | 8 min, then the phone was unplugged | 22–30 | 71–102% | 30.5 → 30.7 °C |

None of them closed, memory stayed between 38 and 61 MB.

Saves, 2026-12-25, on a second copy of Stalker 2D: a hero, a copy, a second hero, a copy.
Each of the two copies was brought back, the first one twice: the game showed the heroes of
that copy and loaded them, and the files of the other games stayed the same.
After a reboot a new hero was saved and the game left: the phone made the copy by itself a minute later.

What to know about builds and keys:

- A build "by jonny" of Mortal Kombat 3 crashed at the start, the plain 4.3.75
  one works. A Russian Galaxy on Fire 2 had no `MIDlet-Name` in its manifest and
  did not install. If a game fails, try another build before other settings.
- After a crash the emulator (ACRA) offers to send a report, and shows it again over
  the next game too. The installer switches that window off together with the two services
  that send: with the window alone off, the report would go out unasked.
- Gangstar 2 takes the digit 5 at «Press any key», not the centre key.
- Contr Terrorism 3D, episodes 2 and 3, have a Bluetooth mode. Episode 3 asks for
  access to nearby devices at the start and closes if you refuse; the first
  episode does not ask.
- J2ME Loader has no access to the storage, so a game opened by a direct file
  path must lie in its own folder,
  `/sdcard/Android/data/ru.playsoftware.j2meloader/files/`.

## Your own values for a game

`config/j2me-games.tsv`: the game's name as in its `MIDlet-Name`, the size, and
any other settings from its `config.json`, separated by tabs:

```
Some Game	240x320	FpsLimit=0,ScreenScaleType=1
```
