# Teleposer Control 1.2.4

Version 1.2.4 displays 36 destinations per touchscreen page in four columns and nine rows. Each destination button is three character rows high, with its label centered vertically.

Version 1.2.3 displays a larger focus's area size after its chest slot number, for example `25  3x Titan`. When larger focuses are disabled, `LOCK` appears after the size and the button remains inactive.

Version 1.2.2 displays 32 destinations per touchscreen page in four columns and eight rows. A full 54-slot chest fits on two pages. Text-mode pagination remains based on screen height.

Version 1.2.1 compares decoded NBT values rather than the raw compressed bytes. OpenComputers may serialize the same focus with its compound fields in a different order between bulk and individual reads. The earlier raw-byte comparison could incorrectly report `Storage changed. Scan again`. Destination changes still prevent a pulse. The bundled DEFLATE implementation is from [TohruMKDM/lua-inflate](https://github.com/TohruMKDM/lua-inflate) and its [MIT license](lib/inflate-LICENSE.txt) is included.

[Setup, migration and recovery](README.md) · [Screen preview](docs/touch-interface-124.png)

This edition targets the [GTNH 2.9.3 mod list](https://github.com/GTNewHorizons/DreamAssemblerXXL/blob/master/releases/manifests/2.9.3.json), including OpenComputers 1.12.72-GTNH and Blood Magic 1.9.21. Compatibility was checked against code and mocked components, and the controller has been used successfully in a live GTNH 2.9.3 world.

## Changes from 1.1.0

- A dedicated installation directory, explicit config migration, retained backups, a pinned installer, offline setup, two launchers and optional shell startup replace the upstream updater. Fresh installs put storage north of the transposer so OC cable can reach it from below. Existing configurations retain their settings.
- The station checks the inventory type, slot count, focus identity and redstone output. A pending transfer record supports recovery after interruption. A failed reset locks the controller and leaves the focus in place until power can be checked.
- The event loop waits for transfer cleanup on ordinary quit. It ignores unrelated thread exits. Logging errors are isolated by handler, the log rotates and optional webhook responses are consumed.
- The touchscreen shows the version, chest slot, favorites, categories, duplicate names and missing tag warnings. Idle scans refresh changed destinations. Larger focuses require explicit configuration. Empty or stale cells are inactive. Changed rectangles repaint independently.
- The keyboard menu supports direct selection, page navigation, refresh, recovery and quit. The old terminal libraries and historical screenshots have been removed.

## Local validation

Run from a clean checkout with Lua 5.2 or 5.3 and Python 3.10 or later.

```sh
lua tests/run.lua
python tools/package.py
```

The suite prints its check count. It covers simulated chest changes, pulses, stale data, loss of redstone during cleanup, interrupted returns, recovery across restarts, UI events through the controller, startup file changes, migration and installer rollback. The filesystem, network, timing and physical components are simulated.

To rebuild the sample screen, install Pillow and lupa, ensure a supported monospace font is available, then run `python tools/preview.py`. It uses the live Lua drawing code and example data.

For a manual release, commit the runtime changes first. Run `python tools/package.py --refresh` to pin the runtime revision and regenerate lengths and checksums in `install.lua`. Rerun both checks above, commit the installer, tests and docs, then run `python tools/package.py --out ../dist` from a clean checkout. This writes a plain tar for offline installation and a source ZIP. Publish both commits together so the pinned files are available. No CI is required.

## In-game checks before regular use

1. Start on a dedicated OpenOS disk. Run `teleposer --check`. Confirm the expected teleposer identifier, screen, output and focus count. Stand on the pad and open the chest diagonally northwest. Check that the cable below the transposer connects to the I/O below the pad.
2. Use one named basic focus bound to a nearby pad. Check that activation occurs once, output drops and the original slot refills. Confirm the stack tag stays stable across moves. [GTNH defaults](https://github.com/GTNewHorizons/GT-New-Horizons-Modpack/blob/2.9.3/config/OpenComputers.cfg#L618) allow item tags, but servers can change that setting.
3. Check page boundaries, an empty chest, favorites, color assignments and duplicate labels. Move a focus while idle and verify the screen updates before selecting it.
4. In a disposable station, test an occupied pad, interrupted transfer and recovery. Check both the output and chest before another attempt. Test reboot and optional startup separately.

Source lineage follows [Navatusein's original controller](https://github.com/Navatusein/GTNH-OC-Teleposer-Control) at commit 3fcbebf. The [MIT license](LICENSE) remains included.
