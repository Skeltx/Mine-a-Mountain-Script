# Mine-a-Mountain-Script

> [!IMPORTANT]
> **This repository is no longer maintained.** The developer is no longer working on this version of the game — no new updates will be published here.
> The game now has a sequel; the current script and updates live in **[Mine-a-Mountain-2-Script](https://github.com/Skeltx/Mine-a-Mountain-2-Script)**.
> If you still need updates for this version, open an [Issue](https://github.com/Skeltx/Mine-a-Mountain-Script/issues), but they are not guaranteed.

Roblox script for the place *Mine a Mountain*.

> Russian version: [README.md](README.md)

Instead of pasting the whole script into your injector, use this link:
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Skeltx/Mine-a-Mountain-Script/main/Start.lua"))()
```
Test build:
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Skeltx/Mine-a-Mountain-Script/main/Start_Test.lua"))()
```
Tested on the Xeno injector. No key required.

### Description
A standalone script for *Mine a Mountain*, written and maintained together with AI. It may patch parts of the game's own developer code — keep an eye on updates.

Current version: **v1.0**

---

## Features

### 👁 ESP tab
**Crystal ESP** (left box):
| Feature | Description |
|---|---|
| **Crystal ESP** | Draws crystals through walls: name, value, rarity, luck. Tracks new crystals in real time. |
| **Esp Size** | ESP text size. |
| **Min Value** | Minimum-value filter: crystals below the threshold are neither shown nor picked up by automation. Format examples: `500k`, `2m`, `1.5b`. Leave empty to show everything. |
| Counter | Shows how many crystals are tracked and how many are displayed. |

**Player ESP** (left box, below):
| Feature | Description |
|---|---|
| **Player ESP** | Draws players through walls (name, distance). |
| **Esp Size** | ESP text size. |

**Boulder ESP** (right box):
| Feature | Description |
|---|---|
| **Boulder ESP** | Highlights boulders on the mountain. |
| **Esp Size** | ESP text size. |

**Boulder ESP (Analog)** (right box, below) — a scanning alternative:
| Feature | Description |
|---|---|
| **Boulder ESP (Analog)** | ESP for every boulder on the server, updated in real time. |
| **Show only these** | Filter by specific boulder types: pick them in the list and only those are shown. There are no presets: types are added automatically as the map is scanned. |
| **Select All** | Scans every boulder type present on the server, refreshes the list and selects all of them. |
| **Clear Filter** | Refreshes the list from the map and clears the selection. |

### 🎯 Teleports tab
| Feature | Description |
|---|---|
| **Top Crystals** | "Top 1..5 Value / Luck / Weight" buttons — instantly teleport to the most valuable / luckiest / heaviest crystal on the server. |
| **Aim Teleport** | Teleport to the target under the crosshair. Bind a key next to it and enable the toggle. |
| **TP Home** | Return to spawn. |
| **Sell All** | Instantly sell everything in the backpack. |

### ⛏ Farming tab
**Pickup** (left box):
| Feature | Description |
|---|---|
| **Auto Pickup** | Picks up crystals around the character, respecting the value filter and free backpack space. |
| **Instant Prompt** | Instantly interacts with nearby crystals (skips the hold animation). |
| **Auto Rune Pickup** | Picks up runes automatically. |
| Backpack label | Shows backpack usage (current weight / capacity / free). |

**Collect Rune** (left box, below):
| Feature | Description |
|---|---|
| **Collect Rune** | Automatic rune collection. |

**Bomb Auto Buy** (left box, below):
| Feature | Description |
|---|---|
| **Auto Buy Bombs** | Buys every bomb from the shop as soon as stock appears. |
| **Buy All Stock Now** | One-off purchase of all available stock right now. |

**Boulder Farm** (right box) — focused on rune farming:
| Feature | Description |
|---|---|
| **Targets** | Boulder type selection — only the checked types are farmed. Presets are gone: the type list is built automatically by scanning the map (buttons below), including any new types the developer adds. The ESP colour palette is kept. |
| **Select All** | Scans the boulders actually present on the map, refreshes the Targets list and selects every type at once. |
| **Clear Filter** | Refreshes the boulder list from the map and clears the selection. |
| **Auto Farm** | Automatically finds and destroys the selected boulders. |
| **Auto Rejoin On Finish** | When the server runs out of boulders, rejoins a new server and continues. |

**Auto Farm Crystal** (right box, below) — mines the mountain with a strategy:
| Feature | Description |
|---|---|
| **Auto Farm** | Full cycle: load the mountain via checkpoints → find the most profitable target → mine with auto-aim → collect the loot. Status is always visible on the label. |
| **Focus Luck Crystals** | "Luck crystals first" mode. |
| **Min Luck Points** | Crystal luck threshold (1–1000) for Focus Luck mode. |
| **Auto Plant Luck Crystals** | Automatically plants luck crystals on your own plot for bonus luck. |
| **Auto Sell At 50%** | When the backpack is half full, walks to the sell point, sells everything and goes back to mining. |

### ⚡ Movement tab
| Feature | Description |
|---|---|
| **Speed Boost** | Increased movement speed. |
| **Noclip** | Walk through walls. |
| **Inf Jump** | Infinite jumps. |
| **Fly** | Flight (standard WASD + Space/Ctrl controls). |
| **Fly Speed** | Flight speed. |

### 📅 Events tab (Halloween 2026)
| Feature | Description |
|---|---|
| **Auto Candy** | Automatically collects event candy. Searches for "candy" across the whole name chain (not just the object itself), understands Models, and makes up to 3 attempts per candy if the server did not register the touch. Junk (VFX, decorations, anchored objects) is ignored — only real candy from `DroppedCandy` is collected, even those still under the map. |
| **Auto Farm Ghost** | Auto-farms event ghosts. |
| **Auto Farm Pumpkin** | Auto-farms event pumpkins. |

### 📦 Other tab
| Feature | Description |
|---|---|
| **FPS Boost** | Disables shadows, fog and particles — a noticeable FPS gain. The **FPS Cap** slider (60–360) sets the frame limit. |

(the tab gets new features from time to time)

### ⚙️ Settings tab
| Feature | Description |
|---|---|
| **Configs** | Full config manager: create / load / overwrite / delete / refresh the list. A config can be set to autoload when the script starts. All settings are saved. |
| **Themes** | Interface theme switching: 16 WindUI presets. The choice is saved and applied on the next launch. |
| **Menu Bind** | Key that opens/closes the menu. |
| **Unload** | Fully unloads the script: restores lighting/effects and stops all labels and loops. |

---

## Misc

- **Rejoin on server failure**: the script returns to the game by itself (server warm pool, auto-rejoin on critical network errors).
- **Status notifications**: every farming engine action is reflected in status labels and notifications; errors are visible in the console (F9).
- **Filter safety**: ESP and auto-farm respect the Min Value filter — crystals below the threshold are ignored.
- **No external dependencies**: the WindUI library and icon packs are vendored in `lib/`, so the script does not rely on third-party repositories.
- The modular structure lives in `Test/` (experiments); the stable release is `MaM v1.0.lua`.

## Important
The script is made for entertainment purposes. Using it may violate the game's rules — use at your own risk.

## Repository layout
```
Start.lua          — loader for the latest release
MaM v1.0.lua       — current script (v1.0)
Old Versions/      — previous releases (v0.5 – v0.9)
Test/              — experimental builds (modular)
lib/               — vendored WindUI and icon packs (MIT)
```

### My socials
Take a look at least, subscribing is optional:
* [Telegram](https://t.me/ske1tx)
* [Discord](https://discord.gg/Pz9JgYeGrq)
* [Playground.ru](https://users.playground.ru/6561365/)
