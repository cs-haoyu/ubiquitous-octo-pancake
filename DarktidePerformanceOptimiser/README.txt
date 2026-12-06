Darktide Performance Optimiser 0.3.1

Installation
Install the Darktide Mod Loader and Darktide Mod Framework (DMF). With the game closed, extract the DarktidePerformanceOptimiser folder into the game's mods folder. Add DarktidePerformanceOptimiser on its own line in mods/mod_load_order.txt. To upgrade, replace the existing mod folder and keep its load-order entry.

Graphics presets
Installation preserves your current video settings. In the Mourningstar or Psykhanium, open Mod Options > Darktide Performance Optimiser. Choose a preset and use Preview Preset to review it. The Overwrite Graphics Settings button applies the selected preset. Restart the game if prompted. Choose Restore Original Settings before removal if you want your previous graphics settings back.

Maximum (RTX) uses the highest supported quality levels and enables supported ray tracing. Quality, Balanced, Performance and Maximum Performance progressively reduce visual detail. Select Custom to choose individual settings. Keep current preserves that setting's existing value. Hover over a graphics setting to see what it changes.

Loading and startup
Each switch takes effect on the next matching screen. Auto Sign-In continues past the title prompt and leaves character selection to you. Preload Main Menu starts loading menu assets during sign-in. Skip Previously Skipped Videos remembers each eligible story video or skippable in-engine cinematic sequence you manually skip while the switch is on. New videos play normally. Watching one to the end leaves it available to watch again. Skip Opening Cinematic is a separate startup switch.

Quick Quit to Desktop
Enable this switch under Loading and Startup to request engine shutdown as soon as the multiplayer disconnect routine returns. Use Quit Game and confirm as usual. The title and character menus already request engine shutdown directly. A freeze during final engine shutdown can still occur.

Combat Performance
Both controls default to Game Default and work independently of graphics presets. Crowd Animation Distance selects the range at which eligible characters receive higher-detail skeletal animation. Join a new mission after changing or resetting it. The selected range applies when a new client gameplay world starts. Try 75% first.

Corpse Interaction Distance applies to subsequent hits immediately. Within range, the game handles hits normally. Beyond range, secondary pushes, dismemberment and impact effects on existing bodies are skipped on your client. Initial deaths are handled normally. If Attack Ragdolls is already off, the game already omits these reactions. Try 15 metres first. No preset application is needed for either control.

Commands
/dpo_preview    Preview the selected graphics preset.
/dpo_apply      Overwrite graphics settings using the selected preset.
/dpo_restore    Restore original graphics settings.
/dpo_status     Show saved graphics values.
/dpo_loadtimes  Show recent startup and level transition times.
