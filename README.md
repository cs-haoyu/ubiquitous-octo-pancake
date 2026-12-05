FYI This is ~70% vibed by GPT-6.2 Astra.

# Darktide Performance Optimiser

Graphics presets, faster startup and cutscene controls for Warhammer 40,000: Darktide on Windows. Installation preserves your video settings. Applying a preset overwrites the settings it controls.

## Download and install

1. Install and enable [Darktide Mod Loader](https://www.nexusmods.com/warhammer40kdarktide/mods/19) and [Darktide Mod Framework (DMF)](https://www.nexusmods.com/warhammer40kdarktide/mods/8).
2. Open [DarktidePerformanceOptimiser_v0.3.0.zip](downloads/DarktidePerformanceOptimiser_v0.3.0.zip?raw=true) and download the ZIP. If GitHub shows a file preview, click **Download raw file**.
3. Close the game. Extract the folder inside the ZIP into your Darktide installation’s `mods` folder. Check that `mods/DarktidePerformanceOptimiser/DarktidePerformanceOptimiser.mod` exists.
4. Add `DarktidePerformanceOptimiser` on its own line in `mods/mod_load_order.txt`. When updating, replace the existing mod folder and keep its single load-order entry.
5. Launch the game and open **Mod Options → Darktide Performance Optimiser**.

## Settings

- **Graphics presets** include Maximum (RTX), Quality, Balanced, Performance, Maximum Performance and Custom. In the Mourningstar or Psykhanium, preview the preset and select **Overwrite Graphics Settings** to apply it.
- **Combat Performance** lets you shorten crowd animation range or limit additional corpse hit reactions by distance. Both start on Game Default.
- **Loading and Startup** includes auto sign-in, logo and intro skips, menu preloading, loading timers and Quick Quit to Desktop.
- **Skip Previously Skipped Videos** remembers eligible cutscenes after you manually skip them. New scenes play normally.

To undo graphics changes, choose **Restore Original Settings** in the hub before removing the mod. For loading options and chat commands, see the [player guide](DarktidePerformanceOptimiser/README.txt).
