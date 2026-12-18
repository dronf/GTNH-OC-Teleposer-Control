# GTNH Teleposer Control

Use one Blood Magic teleposer to reach a chest full of destinations. Version **1.2.0** shows 24 one-tap destinations per page on a 3×3 Tier 3 screen wall. It works with a keyboard too. Targeted at GTNH 2.9.3. Tested with Lua 5.2 and simulated hardware. In-game verification is still pending.

[Install](#installation) · [Wire the station](#wiring) · [Configure](#configuration) · [Recover a focus](#recovery) · [Troubleshoot](#troubleshooting)

![A 4 by 6 touchscreen with three favorites, example category colors, page controls and Recover](docs/touch-interface.png)

The preview uses the real drawing code with sample names and colors. The screen uses 100×50 character cells. A star marks a favorite. The number on each button is its **physical chest slot**. Tapping any active destination sends a pulse immediately. Anyone with access to the screen can use it.

## Installation

Use an OpenOS computer with a writable disk. For online installation add an Internet Card and allow HTTPS access to raw.githubusercontent.com. Stop any running controller. Run these commands in OpenOS, one at a time.

```sh
cd /home
wget -f https://raw.githubusercontent.com/dronf/GTNH-OC-Teleposer-Control/main/install.lua install-teleposer.lua
install-teleposer
```

If wget fails, stop and check the connection before running the installer. The application lives in `/home/teleposer-control`. The commands live in `/home/bin`. The installer checks the byte count, Adler-32 checksum and Lua syntax of a single pinned revision before switching files. It leaves unrelated installations alone.

**Moving from 1.1.0 or the original layout?** Replace the last command with `install-teleposer --migrate` on the first install to copy your old `/home/config.lua`. The old files remain in place. Remove the old controller's `main` line from `/home/.shrc` if present. Use `teleposer` going forward. Old configs use the new defaults for absent fields. The old auto-update flag is ignored.

**Offline install.** Extract the [main branch ZIP](https://github.com/dronf/GTNH-OC-Teleposer-Control/archive/refs/heads/main.zip) or the offline tar into a separate temporary folder on the OpenOS disk. From the directory containing `install.lua`, run `./install.lua --offline`. Use a staging folder separate from the application directory. To bring an old config over offline, copy only that config into the new application directory after installation.

## Wiring

Use one primary transposer and one primary Redstone I/O on a dedicated OpenComputers network. Connect the computer, screen and both components with OC cable. Leave the teleposer inventory empty. No entity detector is needed.

This side view matches the defaults for new installations. The chest is directly **below the transposer**. The pad is east of the transposer. The Redstone I/O is directly below the pad, powering upward. Connect cables to the exposed backs or sides. Leave the chest front accessible.

```text
Looking north                                  East -->

                                      [ Player on pad ]
                                               |
 [ Transposer ] --- teleposerSide = east ---> [ Teleposer ]
        |                                      ^
        | storageSide = down                   | redstoneSide = up
        v                                      |
 [ Iron Chest ]                         [ Redstone I/O ]

 OC cable connects the transposer, Redstone I/O, computer and screen.
```

A **54-slot Iron Chest** should open under an OC transposer. [Iron Chests checks the bottom face of the block above it](https://github.com/GTNewHorizons/ironchest/blob/6.1.13/src/main/java/cpw/mods/ironchest/BlockIronChest.java#L116). [The OC transposer reports all faces as non-solid](https://github.com/GTNewHorizons/OpenComputers/blob/1.12.72-GTNH/src/main/scala/li/cil/oc/common/block/Transposer.scala#L39). A [vanilla Forge chest uses the same check](https://github.com/MinecraftForge/MinecraftForge/blob/1.7.10/patches/minecraft/net/minecraft/block/BlockChest.java.patch). Keep the other half of a double chest clear. With a solid block overhead instead, place the chest beside the transposer and set the matching side.

```lua
teleposerSide = sides.east,
storageSide = sides.down,
redstoneSide = sides.up
```

Older configs may have `storageSide = sides.up`. Update that field if you move the chest.

### Clearance at both pads

[Blood Magic moves blocks and entities above both pads](https://github.com/GTNewHorizons/BloodMagic/blob/1.9.21/src/main/java/WayofTime/alchemicalWizardry/common/tileEntity/TETeleposer.java#L135). Keep the computer, screen, chest and cables outside the affected volume. Its bottom layer starts one block above the teleposer.

| Focus | Width × height × depth | Sideways reach from pad center |
| --- | --- | --- |
| Basic | 1×1×1 | Center only |
| Enhanced | 3×3×3 | 1 block each way |
| Reinforced | 5×5×5 | 2 blocks each way |
| Demonic | 7×7×7 | 3 blocks each way |

For larger tiers keep the screen, computer and exposed cable runs clear of both volumes. Only then enable `allowAreaFocuses`. Buttons for larger focuses show 3x, 5x or 7x for the cube width. They are locked by default.

## First trip

1. Place the destination teleposer. Right-click it with a basic focus to bind it. Check the owner, target coordinates and dimension on the tooltip. Give it a short, unique anvil name and put it in the departure chest.
2. Run `edit /home/teleposer-control/config.lua`. Set the three sides according to your wiring. The redstone direction is relative to the Redstone I/O.
3. Run `teleposer --check`. This only reads the hardware. Verify the transposer and redstone addresses, storage name, pad status, output level, screen capability and focus count. Expect an empty pad and zero output. Check the physical redstone connection separately.
4. Run `teleposer`. Stand on the departure pad with sufficient LP and tap the nearby test destination once. Verify arrival and the focus returning to its original slot. Arrange a way back before trying a distant trip.

## Controls

| Touch | Keyboard | Behavior |
| --- | --- | --- |
| Destination | In text mode, enter the list index and press Enter | Activates once |
| Previous / Next | Left / Right | Move between pages. Text mode also accepts `p2` + Enter |
| Scan storage | S | Rescan and return to page one |
| Recover | R | Recheck a locked station and attempt a verified return |
| Quit | Q | Exit after any in-progress transfer finishes |

The chest refreshes every five seconds when idle. The current page stays selected if it still exists. A failed scan disables destinations until a successful scan. A short input guard suppresses repeat taps after activation and taps aimed at a recently changed grid. Only rearrange focuses when idle. In text mode the number in brackets is the physical slot and the first number is the selection index.

## Configuration

Run `edit /home/teleposer-control/config.lua`. Edit the existing values inside the config table, then relaunch. If you migrated an older config, add these fields just below `local config = {` and keep a single copy of each setting. This example pins three exact anvil names and adds optional colors. Unlisted destinations stay blue and follow chest slot order. Favorites appear first in the order listed.

```lua
touchInterface = true,
refreshSeconds = 5,
allowAreaFocuses = false,
favorites = {"Main Base", "Factory", "Blood Altar"},
categories = {
  ["Factory"] = "Industry",
  ["Moon Base"] = "Space",
  ["Oil Field"] = "Outpost"
},
colors = {Industry=0x276750, Space=0x554582, Outpost=0x854E2A},
```

Each key in `categories` is an exact anvil name. Its value selects a category in `colors`, where each background uses `0xRRGGBB`. For example, Factory uses the green Industry color. Pick dark colors so white labels stay readable.

Set `touchInterface = false` for the keyboard menu. Set `refreshSeconds = 0` for manual scans. Otherwise use at least one second. Keep names short enough to distinguish on one line. When a name is shortened, use the slot number to check it. Duplicate names without item tags cannot activate.

Optional Discord warnings use the webhook in your local config. Leave it empty to disable. File logs rotate to `logs.log.1` at 64 KiB. Keep configs and installation backups containing webhooks private.

## Updates and startup

- Stop the controller and run `teleposer-update` for an online update. Alternatively rerun the installer. It preserves the existing config and retains the old directory under the printed backup path. Check disk space and remove older backups once you have verified the new version.
- Run `teleposer --autostart` to add the launcher to the OpenOS shell startup file. Run `teleposer --no-autostart` to remove it. The launcher saves the previous startup file before changing it.
- For a rollback, stop the controller and inspect the backup directory. Its `previous/` folder contains the old application. Save the current folder elsewhere before restoring `previous/` as `/home/teleposer-control` and the two saved launchers into `/home/bin`. Resolve pending transfers first.

## Recovery

**Pulse sent** means the controller observed its output turn on. It cannot verify arrival, LP or power at the destination. If you see **Pulse uncertain** or **OUTPUT MAY BE HIGH**, check the pad and redstone before attempting another trip.

1. Inspect the station and remove any external power. Keep the original chest slot free.
2. Tap **Recover** or quit and run `teleposer --recover`. Recovery requests zero output and checks it. It never sends another high pulse.
3. If an item remains, automatic return requires the saved component addresses, sides, slot, item information and tag to match. A full slot, missing tag or unknown item requires manual inspection. After checking power, return the correct focus by hand if needed. Run Recover again with an empty pad.
4. A successful recovery clears `pending.dat` and refreshes the list. Updates pause while this file exists. Keep the file until recovery finishes.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Wrong pad or missing inventory | Run `teleposer --check`. Verify the two transposer sides. The controller expects one slot and the block name `tile.bloodTeleposer`. Record the exact detected name if it differs. |
| No destinations | Check that the storage side points to the chest, that item inspection is enabled, and that each focus occupies a single slot. Press S. |
| Missing NBT | The server may hide item tags. Use unique names. Same-name replacements cannot be distinguished reliably without tags. Automatic recovery of an occupied pad requires tag data. |
| Pulse sent but no arrival | Check target coordinates, binding, available LP, destination availability, player position and whether the teleposer is already receiving power. |
| No touch input | Check the bound screen and Tier 3 GPU. Try a left click inside the screen GUI or activate the wall directly without a keyboard. Switch to text mode if needed. |
| Download or checksum failure | Check Internet Card, server HTTP policy, free space and access to raw.githubusercontent.com. Download a fresh installer or use the offline package. |
| Old menu still opens | Quit the old program, check `/home/.shrc` and start with `teleposer`. Check the version shown at startup. |

[Release notes and local checks](LOCAL-UPDATE.md) · [Original project](https://github.com/Navatusein/GTNH-OC-Teleposer-Control) · [MIT license](LICENSE)
