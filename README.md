# Artwine Bridge

Artwine Bridge connects Arturia's software running in Wine to Arturia hardware over USB on Linux.

With it, **Link / Sync**, preset transfer and firmware updates work between apps such as MiniFreak V
or Arturia Software Center and hardware such as the MiniFreak. Without it, the software runs in
Wine and plays over MIDI, but never finds the hardware.

How it works: the software talks to the hardware through `libusb.dll`, which on Windows relies on
WinUSB drivers. Wine has no WinUSB, so Artwine Bridge replaces that `libusb.dll` with one that
forwards each call to the Linux libusb already on your system. Neither the software nor the
synth's firmware is changed.

```
MiniFreak V.exe ──► libusb.dll (Artwine, Windows side)
                        │  Wine unix call
                        ▼
                    artwine.so (Linux side) ──► libusb-1.0 ──► USB ──► MiniFreak
```

> **Unofficial and unsupported.** Use it at your own risk. Artwine Bridge isn't affiliated with or
> endorsed by Arturia, Wine or anyone else. See [Disclaimer](#disclaimer).

## Status

**Works**

| Setup | Result |
| --- | --- |
| MiniFreak V 5.1.1 standalone with MiniFreak firmware 5.0.1 (the latest) | Sync works, plays |
| MiniFreak V VST3 in REAPER, [vstbridge](https://github.com/rations/vstbridge) 0.0.5 | Sync works, plays |
| MiniFreak V VST3 in REAPER, yabridge nightly 5.1.1-72-g7529c2d6 | Sync works, plays, window takes clicks ([details](#yabridge-and-vstbridge)) |
| MiniFreak V VST3 in Ardour 9.10, same yabridge nightly | Sync works, plays ([details](#yabridge-and-vstbridge)) |
| Arturia Software Center 2.13 agent | Loads and sees devices |
| Firmware update 5.0 → 5.0.1 from MiniFreak V 5.1.1 | Worked once, with false errors ([details](#firmware-updates)) |

**Partly works or untested**

| Setup | Result |
| --- | --- |
| Turning the synth off and on while MiniFreak V is linked | MiniFreak V reconnects, then shows "Update required". Restart MiniFreak V to link again ([details](#known-issues)) |
| libusb 1.0.27 to 1.0.29 (Ubuntu 24.04, Fedora 44 without updates, Flatpak runtimes) | Probably works: tested only with the fallback forced on a newer libusb ([details](docs/how-it-works.md#older-libusb)) |
| Bottles 67.7 (Flatpak) with a Wine 11.2+ runner | Probably works: the bridge loads and sees USB devices with a kron4ek wine-11.22 staging runner, tested in a VM without an Arturia device. The default runner (soda 11.0) is too old |

**Doesn't work**

| Setup | Result |
| --- | --- |
| yabridge 5.1.1 (latest release) on Wine 9.22 or newer | The bridge works, but the plugin window ignores mouse clicks ([choose a bridge](#choose-a-bridge)) |
| MIDI Control Center (BeatStep Pro and other controllers) | Can't be bridged: libusb is built into the program, and it finds devices through Windows device APIs that Wine doesn't provide |

**Distributions**

- **Used for real**, with MiniFreak V and a MiniFreak: Arch Linux (the author's system).
- **Reported working:** Debian, with MiniFreak V, and Nobara 44.
- **NixOS 26.11:** tested in a virtual machine with a real MiniFreak, using a test program instead
  of MiniFreak V (version 0.4.0, December 2026). The Nix package builds, the udev rule gives your
  user access, the bridge opens the synth, transfers data and handles hotplug, and it re-applies
  itself after an app update.
- **Automated tests only, not real-world use:** a scripted test passes in a virtual machine on
  Arch Linux, Debian 13, Fedora 44, Fedora Jam 44, Nobara 44, AV Linux MX-25.3, Ubuntu Studio
  26.04.1, Pop!_OS 26.04, Linux Mint 22.3 and Zorin OS 18.1 (version 0.4.0, December 2026). It
  covers `install.sh`, `artwine-bridge install`, uninstall and automatic reinstall, but runs
  without an Arturia device, without Arturia's software and without a desktop session. It shows
  the bridge installs and keeps itself in place there, not that sync works. If you use one of
  these, a report helps ([Contributing](#contributing)).

## Requirements

- **Wine 11.2 or newer** with a 64-bit prefix. Older Wine loads the bridge, but the app sees no
  hardware. `wine --version` shows your version, and `artwine-bridge install` warns if it's too old.
  - **Works:** Arch's `wine` and `wine-staging`; Nobara 44 (wine-staging 11.17); WineHQ's
    `winehq-devel` and `winehq-staging` on Fedora, Ubuntu and Debian. Tested with 11.2 to 11.23.
  - **Too old:** WineHQ stable (11.0), Ubuntu 24.04's Wine (9.0) and Bottles' default runner
    (soda 11.0). Wine 12.0, the next stable release, should work but isn't out yet.
  - **Bottles:** in the bottle's settings, choose a runner with Wine 11.2 or newer, for example a
    kron4ek wine-11.x staging runner.
- **The Arturia app**, already installed in that Wine prefix (for example MiniFreak V through Arturia
  Software Center).
- **libusb 1.0.27 or newer.** 1.0.30 or newer is best; with 1.0.27 to 1.0.29 the bridge uses its
  own [fallback](docs/how-it-works.md#older-libusb).

  | Distribution | Package | Check with |
  | --- | --- | --- |
  | Arch | `libusb` | `pacman -Q libusb` |
  | Fedora, Nobara | `libusb1` (not `libusb`, which is the old 0.1 library) | `rpm -q libusb1` |
  | Debian, Ubuntu | `libusb-1.0-0` | `dpkg -s libusb-1.0-0` |

## Install

Type the commands below in a terminal (Konsole on KDE, Console or Terminal on GNOME). On NixOS,
follow [NixOS](#nixos) instead of steps 1 and 2.

1. **Download** `artwine-bridge-<version>-x86_64.tar.gz` from the
   [latest release](https://github.com/ostropunk/artwine-bridge/releases/latest) into `~/Downloads`,
   then unpack it and go into the new folder:

   ```sh
   cd ~/Downloads
   tar xzf artwine-bridge-*-x86_64.tar.gz
   cd artwine-bridge-*/
   ```

2. **Install.** No compiler is needed:

   ```sh
   sudo ./install.sh
   ```

   `sudo` asks for your password; nothing shows while you type, which is normal. The script installs
   to `/usr/local`, plus a udev rule in `/etc/udev/rules.d` that lets your user open the device.
   It should end with **"Artwine Bridge installed in /usr/local"**. If it stops earlier, it says why,
   usually that libusb is missing or too old (see [Requirements](#requirements)). Fix that and run
   it again.

3. **Connect the synth** with a USB cable and turn it on. If it was already on, turn it off and on
   again so the new udev rule applies. Then check that you can reach it:

   ```sh
   artwine-bridge devices
   ```

   | Output | Meaning |
   | --- | --- |
   | `ok         1c75:0602 MiniFreak` | Ready |
   | `no access` | Turn the device off and on again (or replug it), then try again |
   | `no Arturia USB device found` | Check the cable and that the device is on |

4. **Bridge your Arturia apps:**

   ```sh
   artwine-bridge install
   ```

   This bridges every Arturia app in `~/.wine`, Wine's default prefix. If the app is in another
   prefix (your own `WINEPREFIX` or a Lutris prefix), add `--prefix /path/to/that/prefix`. Each line
   should say `bridged`.

   You only do this once per prefix. After that, the bridge re-applies itself whenever an Arturia
   app is installed or updated there, and a desktop notification tells you to restart the app if
   it's open (see `auto` under [Usage](#usage)). Without systemd, run `artwine-bridge install`
   again each time you install or update Arturia software.

5. **Restart the Arturia app.** Close it if it's running, then start it from your app menu, or for
   example with:

   ```sh
   wine "C:\Program Files\Arturia\MiniFreak V\MiniFreak V.exe"
   ```

**Updating:** first remove the old download, so the commands in step 1 find only the new one:
`rm -rf ~/Downloads/artwine-bridge-*`. Then follow steps 1, 2, 4 and 5. Don't skip step 4: each Wine
prefix keeps its own copy of the bridge, and `artwine-bridge status` shows `outdated` until you run
`artwine-bridge install` again.

**Uninstall:** run `artwine-bridge uninstall` (puts the original DLLs back), then
`sudo ./install.sh --uninstall` from the unpacked folder.

### Build it yourself

You need `mingw-w64-gcc`, `gcc`, `make`, `pkg-config`, the libusb headers, and Wine's
`x86_64-windows` import libraries (`libwinecrt0.a`, `libntdll.a`):

- **Arch:** `sudo pacman -S --needed mingw-w64-gcc base-devel libusb wine`
- **Fedora/Nobara:** run **one** of these two commands, depending on which Wine you have.
  `readlink -f "$(command -v wine)"` tells you: a path under `/opt` means WineHQ's Wine.
  - **WineHQ's Wine** (under `/opt`; it already includes Wine's libraries):

    ```sh
    sudo dnf install mingw64-gcc gcc make pkgconf libusb1-devel
    ```

  - **Fedora's Wine** (not under `/opt`):

    ```sh
    sudo dnf install mingw64-gcc gcc make pkgconf libusb1-devel wine-devel
    ```

  **Don't run both.** Fedora's `wine-devel` conflicts with WineHQ's Wine.

Wine's libraries must be from **Wine 11.2 or newer** (see [Requirements](#requirements)). If they're
older, `make` stops and says so.

`make` finds the Wine libraries itself. If it can't, run `make WINELIB=/path/to/wine/x86_64-windows`.
Don't use the `.a` files in `x86_64-unix` instead: they have the same names but are the wrong kind.

```sh
make
sudo make install            # or build the PKGBUILD in packaging/arch
sudo udevadm control --reload
```

Then continue with [step 3 of Install](#install).

### NixOS

`install.sh` and `make install` write to `/usr` and `/etc`, which NixOS manages itself. Build a Nix
package from the source instead:

1. **Get the source:**

   ```sh
   nix-shell -p git --run "git clone https://github.com/ostropunk/artwine-bridge ~/src/artwine-bridge"
   ```

2. **Add it to `/etc/nixos/configuration.nix`:**

   ```nix
   { pkgs, ... }:
   let
     artwine-bridge = pkgs.callPackage /home/YOU/src/artwine-bridge/packaging/nix/package.nix {};
   in {
     environment.systemPackages = [ artwine-bridge ];
     services.udev.packages = [ artwine-bridge ];   # the udev rule that lets your user open the device
   }
   ```

   Replace `YOU` with your user name, and merge these lines into what's already there.

3. **Apply it:** `sudo nixos-rebuild switch`. Then continue with [step 3 of Install](#install).

To update, run `git pull` in `~/src/artwine-bridge`, then steps 3 and 4. More for packagers:
[Packaging](docs/packaging.md).

## Usage

```
artwine-bridge [--prefix DIR] [--no-auto] status | install | uninstall | check | auto [on|off] | devices
```

| Command | What it does |
| --- | --- |
| `status` | Lists every libusb DLL in the prefix as `original`, `bridged`, `outdated` or `broken` |
| `install` | Bridges them, keeping each original next to it as `libusb.dll.orig`. Safe to run again. On systems with systemd it also turns on `auto`, unless you pass `--no-auto` or have run `auto off` |
| `uninstall` | Puts the originals back and removes the `auto` units |
| `check` | Lists libusb functions an app uses that the bridge doesn't provide yet. Run it after app updates: an app that calls a missing function may crash instead of reporting an error |
| `auto` | Re-runs `install` whenever an app update replaces a bridged DLL, which Arturia's installers do on every update, and when you install another Arturia app that brings its own DLL (uses a systemd user path unit that also watches the prefix's `system.reg`). It waits until the install has stopped changing files for 5 seconds, so one install is one run, and shows a desktop notification when it bridged something, since an open app needs a restart. On by default. Without systemd (OpenRC, runit), run `install` again each time you install or update Arturia software. `auto off` turns it off and is remembered by later installs; `auto on` turns it back on; `auto` alone shows the setting |
| `devices` | Shows Arturia USB devices and whether your user can open them |

The prefix is `$WINEPREFIX`, or `~/.wine` if that isn't set. `--notify` and `--settle` exist for
the `auto` service; `artwine-bridge --help` lists them.

## yabridge and vstbridge

To use the MiniFreak V plugin in a Linux DAW, you need a plugin bridge that runs Windows VST plugins
through Wine: [yabridge](https://github.com/robbert-vdh/yabridge) or its fork
[vstbridge](https://github.com/rations/vstbridge). Artwine Bridge works with both.

### Choose a bridge

yabridge's latest release, 5.1.1 (November 2024), doesn't work with Wine 9.22 or newer: plugin
windows draw but ignore the mouse ([yabridge#432](https://github.com/robbert-vdh/yabridge/issues/432)).
This isn't caused by Artwine Bridge. yabridge's development version fixes it, but hasn't been
released yet. Since Artwine Bridge needs Wine 11.2 or newer, use one of the first two:

| Bridge | With MiniFreak V | Maintenance | Where to get it |
| --- | --- | --- | --- |
| yabridge nightly build | Links, syncs and plays in REAPER and Ardour (tested with 5.1.1-72-g7529c2d6 on Wine 11.23) | Actively developed by its original author; no release since 5.1.1 | Download for any distribution ([steps below](#install-a-yabridge-nightly)) |
| vstbridge 0.0.5 | Links, syncs and plays in REAPER (tested built from source) | New fork (2026) by one developer, with releases every week or two | Download for any distribution ([steps below](#install-vstbridge)), or the AUR package `vstbridge` |
| yabridge 5.1.1 | Plugin window ignores the mouse | Release from November 2024 | Arch, Manjaro, Nix, Guix and others; not in Fedora's, Debian's or Ubuntu's own repositories |

Package availability was checked in December 2026.

**Use one bridge, not both.** Each puts its plugins in its own folders (`~/.vst3/yabridge/` or
`~/.vst3/vstbridge/`, and the same under `~/.vst` and `~/.clap`). With both installed, your DAW
finds MiniFreak V twice, and REAPER lists each VST3 filename only once, so it may pick the wrong
copy. To switch, uninstall the old bridge or remove its folders from your DAW's plugin paths.

### Install a yabridge nightly

The nightly builds are made on Ubuntu 20.04, so they run on most distributions.

1. Remove any yabridge installed from your distribution. yabridge finds `yabridge-host.exe` through
   `PATH` before `~/.local/share/yabridge`, and a 5.1.1 host doesn't work with nightly plugin files.
2. From the newest successful
   [Automated builds](https://github.com/robbert-vdh/yabridge/actions/workflows/build.yml) run on
   `master`, download `yabridge-…tar.gz` and `yabridgectl-…tar.gz` (needs a GitHub login).
3. Unpack both into `~/.local/share/yabridge`.
4. Check with `yabridgectl status`.

### Install vstbridge

On Arch, install the AUR package `vstbridge`. On other distributions:

1. Download `vstbridge-<version>-x86_64.tar.gz` from vstbridge's
   [latest release](https://github.com/rations/vstbridge/releases/latest), unpack it, and run
   `./install.sh` in the unpacked folder (no `sudo` needed). It installs to
   `~/.local/share/vstbridge`.
2. Open **vstbridgectl** from your app menu, add your Windows plugin folder, and run a sync.

See [vstbridge's README](https://github.com/rations/vstbridge#installation) for details.

### Bridge the plugin's prefix

The MiniFreak V plugin loads the same `C:\ProgramData\Arturia\Shared\x64\libusb.dll` as the
standalone app, so bridging the Wine prefix your plugin bridge uses is enough:

```sh
artwine-bridge --prefix <plugin bridge prefix> install
```

### Tips

- **Plugin or standalone app.** Only one process can hold the synth's sync interface. Close the
  standalone app before you open the plugin, as on Windows.
- **Synth on first.** Turn the synth on before you start the DAW or add MiniFreak V. If you turn it
  on after the plugin has loaded, MiniFreak V might not link until you restart the DAW.
- **Ardour.** By default, Ardour doesn't look for new plugins when it starts, not even the first
  time. If MiniFreak V isn't in its plugin list:
  - **Once:** open **Window → Plugin Manager** and click **Re-scan All**. Restart Ardour if it
    still doesn't appear.
  - **Every time:** turn on **Edit → Preferences → Plugins → Scan for [New] Plugins on Application
    Start**, so Ardour finds new plugins whenever it starts.

## Firmware updates

> [!CAUTION]
> **Never turn off the synth, unplug its USB cable or let the computer sleep during a firmware
> update, even when MiniFreak V shows an error.** The errors described below are expected, and the
> synth is still working. Cutting the power halfway can leave it unable to start.

> **You flash firmware entirely at your own risk.** The author takes no responsibility whatsoever
> for a broken, unbootable or otherwise damaged device. If you can, update from Windows or macOS
> instead.

This has been tested once: a MiniFreak went from firmware 5.0 to 5.0.1 through MiniFreak V 5.1.1
standalone, and every block was written without errors. Flashing is still the riskiest thing you
can do through the bridge: if it fails halfway, the device may not start. Know your device's
recovery mode before you try (on the MiniFreak, hold **Shift + Oct −** while powering on).
Firmware updates haven't been tried at all with libusb older than 1.0.30.

What to expect:

1. MiniFreak V downloads the firmware from Arturia and restarts the synth into its updater, which
   shows up as *Arturia Firmware Updater*. MiniFreak V may not find it and stop with *update error*.
   **Don't turn off the synth.** Restart MiniFreak V instead, and it finds the updater.
2. Start the update again. Writing takes about **8 minutes**, with no visible progress for long
   stretches. **Don't turn off the synth**; leave it alone.
3. The synth installs the firmware and restarts, which takes about a minute. MiniFreak V gives up
   before that and shows *device reboot timeout*. **Don't turn off the synth** while it installs.
4. Restart MiniFreak V. It should report the firmware as up to date. Only now is it safe to turn the
   synth off: if Link doesn't connect, restart both the synth and MiniFreak V once more.

The errors in steps 1 and 3 happen because MiniFreak V doesn't find the synth after it restarts.
Up to 0.3.0, the bridge passed the "device left" and "device arrived" events in a way the app
ignored. Since 0.3.1 MiniFreak V reacts to them, which may also help firmware updates, but no
update has been tried with 0.3.1 or later yet, so expect the errors above.

## Known issues

- **"Update required" after a synth restart.** Since 0.3.1, if you turn the synth off and on while
  MiniFreak V 5.1.1 is linked, MiniFreak V notices it leave and come back, closes the old connection
  and opens the new one. It then shows "Update required", although the synth answers exactly as it
  does at a normal start. This seems to happen inside MiniFreak V; Arturia also advises restarting
  MiniFreak V after the synth restarts. Restart MiniFreak V to link again.
- **yabridge 5.1.1 ignores mouse clicks.** Use a yabridge nightly build or vstbridge; see [Choose a bridge](#choose-a-bridge).

## Troubleshooting

| Problem | Fix |
| --- | --- |
| `artwine-bridge: command not found` | `sudo ./install.sh` didn't finish. Run it again from the unpacked folder and read what it prints; it names the problem. (0.2.0 could stop without a message on systems with many libraries, such as Nobara; 0.2.1 fixes that.) |
| The app sees no hardware, and the log is empty or starts with a failing `init_context` | Check `wine --version`: Wine older than 11.2 can't load the bridge's Linux half (see [Requirements](#requirements)). In Bottles, check the bottle's runner |
| `open ... LIBUSB_ERROR_ACCESS` | The udev rule isn't active. Run `artwine-bridge devices`, then turn the device off and on again (or replug it) |
| The app crashes on start after an update | Run `artwine-bridge check` and open an issue with its output |
| The app no longer finds the synth after installing or updating Arturia software | Run `artwine-bridge status`. If a DLL says `original`, run `artwine-bridge install`, and check that `artwine-bridge auto` says on. `journalctl --user -u 'artwine-bridge-*'` shows what automatic reinstall did |
| "Unsupported sample rate" in MiniFreak V | Not a bridge problem; see [Multichannel audio interfaces](docs/audio-interfaces.md) |

### Logging

Log every USB call an app makes:

```sh
ARTWINE_LOG=/tmp/artwine.log wine "C:\Program Files\Arturia\MiniFreak V\MiniFreak V.exe"
```

Log only while debugging. A linked MiniFreak makes about 1,000 USB calls a second, and logging them
slows the app noticeably: for example, the first on-screen key press after a preset change gets lost.

Add `ARTWINE_TRACE=1` to also log every other libusb call (with its first arguments and result),
what the app's hotplug callbacks return, and the first 64 bytes of each bulk transfer. The log grows
fast, so keep the test short.

## More documentation

- [How it works](docs/how-it-works.md): the two halves, hotplug events, safety, and the fallback for
  libusb older than 1.0.30.
- [Multichannel audio interfaces](docs/audio-interfaces.md): fixing "Unsupported sample rate" with
  a stereo PipeWire device.
- [Packaging](docs/packaging.md): the make variables, `ARTWINE_LIBDIR`, where udev reads rules from,
  and how the Wine process finds `artwine.so` and libusb.

## Project status

Artwine Bridge is a hobby project by one developer. It's developed and tested with a MiniFreak
only. Other Arturia hardware that its software reaches through `libusb.dll` may work, but hasn't
been tried; reports either way are welcome. The [Status](#status) table lists what's been tested.

## Contributing

Report problems and test results in
[GitHub issues](https://github.com/ostropunk/artwine-bridge/issues). Please include:

- `artwine-bridge --version`, `wine --version`, your distribution, and your libusb version
  (see [Requirements](#requirements))
- the Arturia app and its version, and the device and its firmware version
- the output of `artwine-bridge status`, `artwine-bridge devices` and `artwine-bridge check`
- if the app misbehaves, a short [log](#logging) of the problem

Pull requests are welcome. Before you send one, run `make` and, with a MiniFreak connected,
`make test`. If you change the libusb fallback, also run `make test-fallback`.

## Disclaimer

Artwine Bridge is unofficial, unsupported software, provided as is, without warranty of any kind.
It's unlikely to damage your hardware or your computer, but it could: it talks directly to USB
devices and replaces files inside your Wine prefix. You install and use it at your own risk. The
author takes no responsibility whatsoever for any damage or loss it may cause, including devices
broken by a firmware update through the bridge.

Artwine Bridge isn't affiliated with, supported or endorsed by Arturia, the Wine project, libusb,
yabridge, vstbridge or any other third party, and the author doesn't endorse or represent any of
them. Arturia, MiniFreak, MiniFreak V, BeatStep Pro, REAPER and other product names are trademarks
of their owners, used here only to say what the software works with. The author claims no rights to
them or to any third party's copyrighted work.

Don't take problems to Arturia's support while the bridge is installed. Run
`artwine-bridge uninstall` first and check whether the problem is still there.

## Acknowledgements

- [libusb](https://libusb.info), which does the real USB work on the Linux side and which Arturia's
  apps already use.
- [Wine](https://www.winehq.org), whose unix-library interface makes the bridge possible.
- [yabridge](https://github.com/robbert-vdh/yabridge) by Robbert van der Helm and its fork
  [vstbridge](https://github.com/rations/vstbridge), which run Windows plugins in Linux DAWs.
- [arti5an](https://github.com/arti5an), for the packaging options, the Wine version check and the
  NixOS testing that led to the Nix package.
- Arturia, for the MiniFreak and MiniFreak V. (Thanks only, not an affiliation.)

## License

Artwine Bridge's own code is LGPL-2.1-or-later (see `LICENSE`), like libusb and Wine.

- The repository holds no Arturia code, files or firmware. The bridge changes files only in your
  own Wine prefix, and keeps the originals.
- The `libusb.dll` it replaces is the stock open-source libusb (1.0.30) that Arturia ships under
  LGPL-2.1-or-later. That license explicitly lets users replace the library with a compatible one.
- The built `libusb.dll` includes Wine's `winecrt0` startup code (LGPL-2.1-or-later) and the
  MinGW-w64 runtime (permissive licenses). If you distribute built binaries, offer the source with
  them, as the LGPL requires.
