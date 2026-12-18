# Local reliability update

This is a local working copy of Navatusein/GTNH-OC-Teleposer-Control, based on commit 3fcbebf. Target requested: GTNH 2.9.3 (entered as "2.93"). It has not been tested in Minecraft.

Changes:
- Only list Blood Magic teleposition focuses; preserve sparse chest slots and sort by slot.
- Reject invalid indices, changed selections, occupied teleposers, and failed insertion before pulsing.
- Hold the signal for 0.2 seconds, lower it before extraction, and attempt cleanup on pulse errors.
- Report extraction failures; an occupied teleposer blocks subsequent operations.
- Reset output on startup and normal program exit, including Q during a pulse. A Q exit can leave the focus in the teleposer; remove it manually before continuing.
- Fix fractional input, page counts, and rescan pagination.
- Fix log messages containing percent signs.
- Disable upstream auto-update in both configuration templates to preserve these local fixes.

## Installation

Back up any existing OpenOS installation and config.lua. Extract TeleposerControl-local.tar into /home, or copy main.lua, config.lua, version.lua, src/ and lib/ there. Edit config.lua: set the three sides for your physical layout. Start from /home with `main`. No Pastebin installer is required for this copy. The original README's installer downloads upstream code instead of this copy.

The program uses the primary transposer and redstone components. Use a dedicated computer/network with one of each. The chest and teleposer must connect to different transposer sides. Redstone side belongs to the Redstone I/O, independently of those sides.

Bind focuses to destinations and to your blood network, give them distinct anvil names, and put them in a dedicated storage chest. Do not rearrange or replace focuses while the program is active: OpenComputers stack metadata does not reliably expose destination NBT, so replacing a focus with an identically named one cannot be detected. Press S after changes.

## Validation

Run `lua tests/run.lua` from this directory with Lua 5.2 or newer. Regression checks cover sparse slots, item filtering, successful transfers, invalid input, stale selections, occupied teleposers, insertion/extraction failures, pulse exceptions, percent signs in logs, and pagination after rescanning.

Before regular use in GTNH 2.9.3, test a short-distance destination with sufficient LP. Confirm one activation and a returned focus. Then test two destinations, Q during activation, and a blocked inventory. "Pulse sent" confirms the control sequence, not successful teleportation: this setup has no LP or destination-arrival feedback. Server power loss and component disconnection can prevent cleanup.

The upstream updater and optional Discord integration have not been modernized or validated in-game. Auto-update should remain disabled. Configuration remains compatible with the original three-side constructor.

Source references:
- https://github.com/Navatusein/GTNH-OC-Teleposer-Control
- https://github.com/GTNewHorizons/BloodMagic/blob/master/src/main/java/WayofTime/alchemicalWizardry/ModItems.java
