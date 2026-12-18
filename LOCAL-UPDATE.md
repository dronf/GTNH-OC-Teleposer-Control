# Fork changes and validation

Version 1.1.0 on dronf/GTNH-OC-Teleposer-Control, branch `main`, based on upstream commit `3fcbebf`. Target: GTNH 2.9.3. It has not been tested in Minecraft. See [README.md](README.md) for the current interface preview and installation instructions.

Changes:
- Only list Blood Magic teleposition focuses; preserve sparse chest slots and sort by slot.
- Reject invalid indices, changed selections, occupied teleposers, and failed insertion before pulsing.
- Hold the signal for 0.2 seconds, lower it before extraction, and attempt cleanup on pulse errors.
- Report extraction failures; an occupied teleposer blocks subsequent operations.
- Reset output on startup and normal program exit, including Q during a pulse. A Q exit can leave the focus in the teleposer; remove it manually before continuing.
- Fix fractional input, page counts, and rescan pagination.
- Fix log messages containing percent signs.
- Disable upstream auto-update in both configuration templates to preserve these fixes.
- Add a wget installer with staged downloads, Lua syntax validation, config preservation, and rollback on installation errors.

## Touchscreen interface

Touch mode is enabled by default (`touchInterface = true`, also the default for older configs without this field). It sets the bound Tier 3 screen to 100x50 (square character-cell proportions for the 3x3 wall) and displays 24 destinations per page in a 4-column, 6-row grid, designed for a 3x3 screen wall. The physical wall size is not detected or enforced.

Tap a destination once to activate it immediately. Previous/Next are disabled at page boundaries; unused cells cannot activate anything. Scan storage refreshes destinations and returns to page 1. Quit or Q exits. Left/Right arrows change page; S scans storage. No entity detector is needed and there are no player access restrictions.

During a transfer all buttons are disabled; destination and scan taps are ignored for one second afterward to suppress queued repeat taps. Long labels are shortened to fit. The original screen precision setting is restored at exit, along with the resolution and colors. Set `touchInterface = false` in config.lua to keep the keyboard menu.

## Installation

Use the [wget installation instructions in README.md](README.md#installation). The installer downloads this fork's main branch into /home, validates downloaded Lua files without executing them, and preserves an existing config.lua. Stop the controller before updating. Set the three component sides in config.lua and keep enableAutoUpdate disabled before starting with `main` from /home. Manual ZIP installation is also documented in the README.

The program uses the primary transposer and redstone components. Use a dedicated computer/network with one of each. The chest and teleposer must connect to different transposer sides. Redstone side belongs to the Redstone I/O, independently of those sides.

Bind focuses to destinations and to your blood network, give them distinct anvil names, and put them in a dedicated storage chest. Do not rearrange or replace focuses while the program is active: OpenComputers stack metadata does not reliably expose destination NBT, so replacing a focus with an identically named one cannot be detected. Press S after changes.

## Validation

Run `lua tests/run.lua` from this directory with Lua 5.2 or newer. Regression checks cover sparse slots, item filtering, successful transfers, invalid input, stale selections, occupied teleposers, insertion/extraction failures, pulse exceptions, percent signs in logs, and pagination after rescanning. Touchscreen checks also exercise all 24 grid positions, page boundaries, partial/empty pages, hit testing, busy/cooldown handling, Unicode label clipping, error display, keyboard controls, and screen precision restoration.

Before regular use in GTNH 2.9.3, test a short-distance destination with sufficient LP. Confirm one activation and a returned focus. Then test two destinations, Q during activation, and a blocked inventory. "Pulse sent" confirms the control sequence, not successful teleportation: this setup has no LP or destination-arrival feedback. Server power loss and component disconnection can prevent cleanup.

The upstream updater and optional Discord integration have not been modernized or validated in-game. Auto-update should remain disabled. Configuration remains compatible with the original three-side constructor.

Source references:
- https://github.com/Navatusein/GTNH-OC-Teleposer-Control
- https://github.com/GTNewHorizons/BloodMagic/blob/master/src/main/java/WayofTime/alchemicalWizardry/ModItems.java
