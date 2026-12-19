# GTNH Teleposer Control

Use one Blood Magic teleposer to reach a chest full of destinations. Version **1.2.4** shows 36 one-tap destinations per page on a 3×3 Tier 3 screen wall. It works with a keyboard too. Targeted at GTNH 2.9.3. Tested with Lua 5.2 and simulated hardware, and used successfully in a live GTNH 2.9.3 world.

[Parts](#parts) · [Build and boot](#build-and-boot-the-computer) · [Install the controller](#installation) · [Wire the station](#wiring) · [Configure](#configuration) · [Recover a focus](#recovery) · [Troubleshoot](#troubleshooting)

![A 4 by 9 touchscreen with three favorites, example category colors, page controls and Recover](docs/touch-interface-124.png)

The preview uses the real drawing code with sample names and colors. The screen uses 100×50 character cells. A star marks a favorite. The number on each button is its **physical chest slot**. Tapping any active destination sends a pulse immediately. Anyone with access to the screen can use it.

## Parts

Use NEI in your GTNH installation for the current crafting recipes. This is a suggested build for the touchscreen, not a tested minimum specification.

| Computer | Quantity | Purpose |
| --- | ---: | --- |
| Tier 3 computer case | 1 | Holds the components and has a built-in floppy drive |
| Tier 3 CPU | 1 | Runs the computer |
| Tier 3.5 memory | 2 | RAM, following the original author's recommended build |
| Tier 3 hard disk drive | 1 | Stores OpenOS, the controller and its configuration |
| EEPROM with Lua BIOS | 1 | Boots the computer. A blank EEPROM will not boot it |
| Tier 3 graphics card | 1 | Drives the touchscreen |
| Internet Card | 1 | Downloads and updates the controller |
| OpenOS floppy disk | 1 | Boots and installs OpenOS |
| Tier 3 screen blocks | 9 | Form one 3×3 touchscreen |
| OpenComputers keyboard | 1 | Needed to install and configure the software |
| OpenComputers cables | As needed | Connect the case, screen and station components |

The station also needs one OpenComputers **transposer**, one OpenComputers **Redstone I/O**, one **Iron Chest** or other compatible inventory, one Blood Magic **teleposer** at the departure pad, and a destination teleposer with a bound focus. The chest, I/O and teleposers are separate blocks outside the computer case. The Internet Card is needed for online installation and updates. A manual offline installation is described below.

## Build and boot the computer

1. **Place the case and screen.** Put the nine Tier 3 screen blocks edge to edge in a 3×3 wall facing the same direction so they merge. Keep the computer and screen outside the affected volume above both teleposers. Place an OC keyboard adjacent to the screen, for example on its side. Connect the case and screen with OC cable, or place them directly adjacent.
2. **Fill the case.** Right-click the case and insert the Tier 3 CPU, both memory modules, hard disk, Lua BIOS EEPROM, Tier 3 graphics card and Internet Card into their corresponding slots. Check the item names and slot tooltips. Use the EEPROM labeled **Lua BIOS**, rather than an unprogrammed EEPROM.
3. **Prepare the boot disk.** Craft the OpenOS floppy by combining an empty floppy disk with the OpenComputers manual, as shown in NEI. Insert it into the Tier 3 case's built-in floppy drive. Lower-tier cases need a separate disk drive connected to the computer.
4. **Connect power.** Connect a suitable EU supply directly to an accepting face of the computer case. Alternatively, feed EU into an OC Power Converter and connect the converter to the case using OC cable. OC cable carries the converted OC energy and data. Budget roughly 12 EU/t for the running 3×3 display and computer, with headroom for activity. A 32 EU/t LV supply is a reasonable starting point. Actual use depends on the display, activity and server settings. The teleposer also needs LP in the bound blood network.
5. **Start it.** Open the case interface and click its power button. Open the screen's GUI to type using the attached keyboard. You should see the OpenOS floppy boot to a shell prompt. If it does not, check power, the CPU, memory, graphics card, Lua BIOS and floppy, plus the case-to-screen connection.
6. **Install OpenOS to the hard disk.** At the shell prompt, enter `install` and press Enter. Follow the prompts and choose the computer's hard disk as the target. Let the installation finish and accept the reboot prompt. Once the computer is rebooting, remove the OpenOS floppy. Confirm that the shell starts from the hard disk. The floppy is read-only, so completing this step gives you a writable installation.

The [OpenComputers OpenOS guide](https://github.com/GTNewHorizons/OpenComputers/blob/1.12.72-GTNH/src/main/resources/assets/opencomputers/doc/en_US/general/openOS.md) describes the boot disk and installation process. If you already have a working OpenOS computer, continue with the controller installation.

## Installation

With OpenOS running from the hard disk and the Internet Card installed, stop any running controller. In the OpenOS screen, enter these commands one at a time.

```sh
cd /home
wget -f https://raw.githubusercontent.com/dronf/GTNH-OC-Teleposer-Control/main/install.lua install-teleposer.lua
install-teleposer
```

Press Enter after each line. If `wget` fails, stop and check the Internet Card, server HTTP settings and connection before running the installer. The application lives in `/home/teleposer-control`. The commands live in `/home/bin`. The installer checks the byte count, Adler-32 checksum and Lua syntax of a single pinned revision before switching files. It leaves unrelated installations alone.

**Moving from 1.1.0 or the original layout?** Replace the last command with `install-teleposer --migrate` on the first install to copy your old `/home/config.lua`. The old files remain in place. Remove the old controller's `main` line from `/home/.shrc` if present. Use `teleposer` going forward. Old configs use the new defaults for absent fields. The old auto-update flag is ignored.

**Offline install.** Extract the [main branch ZIP](https://github.com/dronf/GTNH-OC-Teleposer-Control/archive/refs/heads/main.zip) or the offline tar into a separate temporary folder on the OpenOS disk. From the directory containing `install.lua`, run `./install.lua --offline`. Use a staging folder separate from the application directory. To bring an old config over offline, copy only that config into the new application directory after installation.

## Wiring

[Open the north-chest floor plan and underfloor wiring diagram at full size](docs/station-north-underfloor.svg)

Use one primary transposer and one primary Redstone I/O on a dedicated OpenComputers network. Connect the computer, screen and both components with OC cable. Leave the teleposer inventory empty. No entity detector is needed.

![Floor plan and cutaway. The Iron Chest sits north of the transposer and the teleposer sits east. The cable under the transposer connects to the Redstone I/O under the pad.](docs/station-north-underfloor.svg)

1. **Under the floor**, place the Redstone I/O directly beneath the future pad. Place an OC cable one block west of the I/O. Continue the cable under the floor to the computer and screen.
2. **At floor level**, place the transposer on top of that cable and the teleposer on top of the I/O. The teleposer touches the east face of the transposer.
3. Place the **Iron Chest one block north of the transposer**, flush with the floor. Keep the space above it clear. Stand on the pad and look down toward the northwest to open the chest.

Fresh installs use these settings in `/home/teleposer-control/config.lua`.

```lua
teleposerSide = sides.east,
storageSide = sides.north,
redstoneSide = sides.up
```

Updates preserve your config. If you move the chest from below the transposer to its north face, quit the controller, change `storageSide` to `sides.north`, then run `teleposer --check`. Verify that storage appears on the north side before restarting. If a transfer is pending, recover the focus with the original wiring first.

### Clearance at both pads

![Basic, enhanced, reinforced and demonic focuses affect cubes of 1, 3, 5 and 7 blocks per side, centered above each pad.](docs/clearance.svg)

[Blood Magic moves blocks and entities above both pads](https://github.com/GTNewHorizons/BloodMagic/blob/1.9.21/src/main/java/WayofTime/alchemicalWizardry/common/tileEntity/TETeleposer.java#L135). Keep the computer, screen, chest and cables outside the affected volume. Its bottom layer starts one block above the teleposer.

| Focus | Width × height × depth | Sideways reach from pad center |
| --- | --- | --- |
| Basic | 1×1×1 | Center only |
| Enhanced | 3×3×3 | 1 block each way |
| Reinforced | 5×5×5 | 2 blocks each way |
| Demonic | 7×7×7 | 3 blocks each way |

For larger tiers keep the screen, computer and exposed cable runs clear of both volumes. Only then enable `allowAreaFocuses`. Buttons show 3x, 5x or 7x immediately after the chest slot number. Larger focuses are locked by default.

## First trip

1. **Bind a test focus.** Place a destination teleposer nearby. Right-click it with a basic focus to record that destination and bind its owner. Check the owner, coordinates and dimension in the tooltip. Give the focus a short, unique anvil name and put it in the departure chest. Leave the departure teleposer's own inventory empty and make sure your blood network has LP.
2. **Check the configuration.** In OpenOS, run `edit /home/teleposer-control/config.lua`. The defaults match the diagram above. If your blocks face other directions, change the three sides. The transposer sides are relative to the transposer. The redstone side is relative to the Redstone I/O. Press **Ctrl+S** to save and **Ctrl+W** to close the editor.
3. **Check the hardware.** Run `teleposer --check`. This reads the hardware without activating the pad. Verify the transposer and redstone addresses, storage name, pad status, output level, screen capability and focus count. Expect an empty pad and zero output. Check the physical redstone connection separately.
4. **Start the controller.** Run `teleposer`. The touchscreen should show the named focus. If the focus was added afterward, wait for the automatic refresh or tap **Scan storage**.
5. **Test one trip.** Stand on the departure pad and tap the nearby destination once. Verify that you arrive and that the focus returns to its original chest slot. Arrange a way back before trying a distant trip. **Pulse sent** confirms that the controller activated its output, but it does not confirm arrival or sufficient LP.
6. **Add the rest.** Bind, name and place your remaining focuses in the chest. Tap **Scan storage** or wait for the automatic refresh. Use Previous and Next for additional pages. Basic focuses are enabled by default. Check the clearance section and configuration before using larger focuses.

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
| Computer does not start or the screen is blank | Check EU supply, case power button, CPU, both RAM modules, GPU, Lua BIOS EEPROM, case-to-screen connection and the floppy or installed OpenOS disk. |
| OpenOS disappears or the disk is read-only after boot | Boot from the OpenOS floppy, run `install`, select the hard disk and reboot. Remove the floppy once rebooting. |
| Cannot type | Attach the OC keyboard adjacent to the screen and open the screen GUI. Use the keyboard attached to the screen you are viewing. |
| `wget` fails | Check that the Internet Card is in the case, the server permits HTTP requests, raw.githubusercontent.com is reachable and the hard disk has free space. |
| Wrong pad or missing inventory | Run `teleposer --check`. Verify the two transposer sides. The controller expects one slot and the block name `tile.bloodTeleposer`. Record the exact detected name if it differs. |
| No destinations | Check that the storage side points to the chest, that item inspection is enabled, and that each focus occupies a single slot. Press S. |
| No pulse / Storage changed after scanning | Stop the controller and run `teleposer-update`. Version 1.2.1 compares the decoded focus data, accounting for differences in the way OpenComputers serializes NBT. Restart and scan again. |
| Missing NBT | The server may hide item tags. Use unique names. Same-name replacements cannot be distinguished reliably without tags. Automatic recovery of an occupied pad requires tag data. |
| Pulse sent but no arrival | Check target coordinates, binding, available LP, destination availability, player position and whether the teleposer is already receiving power. |
| No touch input | Check the bound screen and Tier 3 GPU. Try a left click inside the screen GUI or activate the wall directly without a keyboard. Switch to text mode if needed. |
| Download or checksum failure | Check Internet Card, server HTTP policy, free space and access to raw.githubusercontent.com. Download a fresh installer or use the offline package. |
| Old menu still opens | Quit the old program, check `/home/.shrc` and start with `teleposer`. Check the version shown at startup. |

[Release notes and local checks](LOCAL-UPDATE.md) · [Original project](https://github.com/Navatusein/GTNH-OC-Teleposer-Control) · [MIT license](LICENSE)
