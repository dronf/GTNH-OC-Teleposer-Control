# GTNH OpenComputers Teleposer Control

A Blood Magic teleposer controller with **24 touchscreen destinations per page**, designed for a **3x3 Tier 3 screen wall and Tier 3 GPU**. Select a destination and the controller inserts its focus, pulses redstone, and returns the focus to storage.

This fork's current version is **1.1.0** on [`main`](https://github.com/dronf/GTNH-OC-Teleposer-Control/tree/main). Target: GTNH **2.9.3**; in-game compatibility remains unverified. Lua 5.2 regression checks pass.

## Interface

![Current touchscreen interface with example destinations](docs/touch-interface.png)

This preview is rendered from the current interface's GPU drawing commands, using example destination names. It shows page 1 of a 54-destination collection. It is not a Minecraft screenshot. The interface uses **100x50 character cells** to suit the square screen wall; the physical wall size is not detected or enforced.

- **Destination:** one tap immediately activates that destination.
- **Previous / Next:** move between pages of 24 destinations. Unavailable page controls and empty cells are disabled.
- **Scan storage:** refresh the focuses and return to page 1.
- **Quit:** stop the program and attempt to reset redstone output.
- **Keyboard:** Left/Right change pages, S scans, and Q quits.

All buttons are disabled during a transfer. Destination and scan actions are ignored for one second afterward to suppress rapid repeat taps. Status and error messages appear below the grid. Long labels are shortened to fit. There are no player access restrictions and no entity detector is required.

Set `touchInterface = false` for the original keyboard menu: enter a destination number, `p2` for page 2, `s` to scan, or Q to quit. Older configs without `touchInterface` default to touch mode.

## Hardware and setup

Use an OpenOS computer with a Tier 3 GPU and Tier 3 screen for touch mode. A 3x3 wall is the intended layout. The computer needs enough CPU, RAM, disk space, and power to run OpenOS and this program; the original author's suggested build used a Tier 3 CPU, two Tier 3.5 memory modules, and a Tier 3 disk. Those are suggested parts, not measured minimum requirements.

Connect one transposer, a chest for focuses, and a Blood Magic teleposer. Connect a redstone I/O component so its configured output powers the teleposer. Use a dedicated computer/network with one transposer and one redstone component: the program uses their primary component proxies.

The chest and teleposer connect to different transposer sides. The redstone side is relative to the redstone component, independently of the transposer sides. An Internet Card is needed for downloads or optional Discord logging, not for the local teleport control sequence.

Original author's physical setup examples (not screenshots of the new interface):

![Transposer and inventory setup](docs/setup-1.png)
![Redstone setup](docs/setup-2.png)

## Installation

Install OpenOS and connect an Internet Card. Stop any running Teleposer Control program before installing or updating. From the OpenOS shell, run:

```sh
cd /home
wget -f https://raw.githubusercontent.com/dronf/GTNH-OC-Teleposer-Control/main/install.lua install-teleposer.lua
install-teleposer
```

The installer downloads all runtime files, including the touchscreen modules, directly from this fork's `main` branch. It downloads and checks the files before replacing the installation. Existing `config.lua` is preserved; other program files are updated. If replacing a file fails, the installer attempts to restore the previous files. If restoration fails, it reports where the remaining backups are stored.

For a new installation, edit `/home/config.lua` and set the three component sides. For an existing configuration, ensure `enableAutoUpdate = false` before starting. Touch mode defaults on when the setting is absent; set `touchInterface = false` to keep the text menu.

Start the controller from `/home`:

```sh
main
```

To update later, stop the controller and rerun the download and installer commands above. The installer does not configure automatic startup or launch the controller for you.

### Manual installation

Download the [source ZIP for main](https://github.com/dronf/GTNH-OC-Teleposer-Control/archive/refs/heads/main.zip). Back up any existing installation. Copy `main.lua`, `config.lua`, `version.lua`, `src/`, and `lib/` from the extracted repository into `/home`, preserving subdirectories. Preserve your existing `config.lua` when upgrading. Edit the configuration and run `main` from `/home`.

## Configuration

In `config.lua`, keep these defaults for the touchscreen:

```lua
enableAutoUpdate = false,
touchInterface = true,
```

The retained updater targets the original upstream repository. Leave it disabled to preserve the fork's fixes. The optional upstream Discord integration has not been modernized or validated in-game; leave its webhook URL empty if unused. The file logger writes to `logs.log`; its timezone and handlers remain configurable in `config.lua`.

Edit the existing teleposer configuration for your setup. These are examples, not automatic hardware detection:

```lua
teleposer = teleposer:newFormConfig({
  teleposerSide = sides.east, -- Transposer side facing the teleposer
  storageSide = sides.up,    -- Transposer side facing the focus chest
  redstoneSide = sides.up    -- Redstone I/O side powering the teleposer
})
```

The supplied `config-descriptor.yml` generates the fork's defaults. Configure the three sides in your actual `config.lua` before starting. The original web configurator's upstream link does not describe this fork.

## Adding destinations

Bind each focus to its destination and your blood network, and give it a distinct anvil name. Put it in the storage chest and tap **Scan storage** (or press S). The controller lists the four Blood Magic teleposition focus tiers, sorted by chest slot. Each recognized stack is one destination. A chest with 54 individual focuses produces three pages: 24, 24, and 6.

Do not replace or rearrange focuses while a transfer is running. Scan after changes. The controller detects changed item types and labels before activation, but cannot reliably distinguish destination NBT when a focus is replaced by an identically named one.

## Failure handling and validation

The controller rejects occupied teleposers and failed focus insertions before pulsing. It holds the pulse for 0.2 seconds, attempts to lower output before extracting the focus, and reports return failures. Quit during activation can leave the focus in the teleposer; inspect and remove it before restarting. Normal exit restores resolution, colors, and the screen's previous precision setting. Power loss or component disconnection can prevent cleanup.

**"Pulse sent; focus returned" confirms the control sequence, not teleport arrival or sufficient LP.** Test a nearby destination with sufficient LP before regular use, followed by multiple destinations, page navigation, rescanning, and quitting during activation.

From the repository root, run the automated checks with Lua 5.2 or newer:

```sh
lua tests/run.lua
```

The suite has **174 assertions**, including transfer failures, pulse cleanup, text-menu regressions, all 24 grid positions, pagination, touch hit testing, repeat-tap suppression, error display, Unicode clipping, and startup/cleanup wiring. Installer tests cover fresh installs, config preservation, download and syntax failures, empty responses, installation rollback, and backup retention when restoration fails. GPU writes in the touchscreen checks are also checked for bounds. These tests use mocked OpenComputers hardware; they do not establish in-game compatibility.

See [change notes and additional validation details](LOCAL-UPDATE.md). Original project: [Navatusein/GTNH-OC-Teleposer-Control](https://github.com/Navatusein/GTNH-OC-Teleposer-Control). License: [MIT](LICENSE).
