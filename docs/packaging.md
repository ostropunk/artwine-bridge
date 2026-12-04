# Packaging artwine-bridge

Everything the build installs is driven by make variables, so a package can place it without
touching `/usr`:

| Variable | Default | Notes |
| --- | --- | --- |
| `PREFIX` | `/usr` | root of the installed tree |
| `LIBDIR` | `$(PREFIX)/lib/artwine-bridge` | where the CLI looks for `libusb.dll` and `artwine.so` |
| `BINDIR` | `$(PREFIX)/bin` | |
| `UDEVDIR` | `$(PREFIX)/lib/udev/rules.d` | already right for a Nix store path |
| `DOCDIR` | `$(PREFIX)/share/doc/artwine-bridge` | |
| `DESTDIR` | empty | staging root for `make install` |
| `WINELIB` | autodetected | Wine's `x86_64-windows` import libraries, Wine 11.2 or newer |
| `MINGW` | `x86_64-w64-mingw32-gcc` | cross compiler for `libusb.dll` |
| `USB_CFLAGS`, `USB_LIBS` | from `pkg-config libusb-1.0` | override to change how libusb is linked |
| `LDFLAGS_END` | empty | extra linker flags, placed after libusb's |
| `NM` | `nm` | only used for the Wine version check |

The Wine version check: `libusb.dll` imports `__wine_load_unix_lib`, which Wine 11.2 added to
`libwinecrt0.a`. Before linking, `make` looks for that symbol with `nm` and stops with a message if
it's missing, instead of failing with an undefined reference.

`artwine-bridge` honours `ARTWINE_LIBDIR`, which overrides where it looks for its two files. It
falls back to `$HERE/build`, `$HERE/../lib/artwine-bridge` and `/usr/lib/artwine-bridge`, so
installing into `$out/bin` plus `$out/lib/artwine-bridge` needs no patching of the script.

For Arch Linux, [`packaging/arch/PKGBUILD`](../packaging/arch/PKGBUILD) is a working example: it
runs `make`, then `make DESTDIR="$pkgdir" PREFIX=/usr install`, and links libusb dynamically.

For Nix, [`packaging/nix/package.nix`](../packaging/nix/package.nix) builds the checkout it's in
(use it with `callPackage`; the README's [NixOS](../README.md#nixos) section shows the NixOS
configuration). Three choices in it:

- Wine is a build input only, for its import libraries. The argument is `buildWine` (default
  `wineWow64Packages.staging`), not `wine`: `callPackage` would fill `wine` with Nixpkgs' default
  Wine, which is too old and 32-bit.
- libusb stays linked through its store path (RUNPATH), which works as described below.
- The CLI isn't wrapped. `auto` writes the CLI's own path into a systemd user unit, and a wrapper
  would put its hidden inner script there. NixOS's systemd user `PATH` already has the tools the
  CLI uses.

## The udev rule

udev only reads rules from `/etc`, `/run` and `/usr/lib`. A package that installs the rule under
its own prefix has to register it: on NixOS, list the package in `services.udev.packages` rather
than copying the rule into `/etc/udev/rules.d`.

## What the Wine process has to find

`artwine-bridge install` copies `artwine.so` out of the package into the Wine prefix, and the Wine
process `dlopen`s it. The library therefore has to be findable by the **Wine process**, not by the
shell that runs the CLI. `artwine.so` links `libusb-1.0.so.0`.

- Leaving the package's RUNPATH in place is the simplest option and works: the package depends on
  libusb, so the path it points at stays alive for as long as the package is installed. If the Wine
  process can see the package's store — it did under Bottles on NixOS — that is all it needs.
- If the Wine process cannot see that path (a stricter sandbox, or a prefix used on another
  machine), either provide `libusb-1.0.so.0` some other way, or link it statically. When the unix
  half cannot be loaded at all, the bridge reports `LIBUSB_ERROR_NOT_SUPPORTED` (-12) from
  `libusb_init`, which looks like a libusb problem but isn't.

Static linking uses the flags the Makefile splits out:

```sh
make USB_LIBS="-Wl,-Bstatic -lusb-1.0 -Wl,-Bdynamic"
```

or a specific archive:

```sh
make USB_CFLAGS="-I/path/to/libusb-1.0/include/libusb-1.0" \
     USB_LIBS=/path/to/libusb-1.0.a
```

Debian's `libusb-1.0-0-dev` ships `libusb-1.0.a`. Arch's `libusb` and Nixpkgs' `libusb` do not, so
the `-Wl,-Bstatic` form fails there; point `USB_LIBS` at an archive, or keep the RUNPATH.

## Leave the install to the user

`install` and `auto` stay runtime steps by design: they rewrite files inside a prefix the user
chooses and generate systemd user units from whatever DLLs are in it. A package should ship the
CLI, `libusb.dll`, `artwine.so` and the udev rule, and not bridge a prefix at build time.
