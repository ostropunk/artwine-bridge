# Nix package for Artwine Bridge, built from this checkout.
#
#   nix-build -E 'with import <nixpkgs> {}; callPackage ./packaging/nix/package.nix {}'
#
# On NixOS, in configuration.nix (path to your clone):
#
#   let artwine-bridge = pkgs.callPackage /path/to/artwine-bridge/packaging/nix/package.nix {};
#   in {
#     environment.systemPackages = [ artwine-bridge ];
#     services.udev.packages = [ artwine-bridge ];
#   }
#
# Wine is only needed to build (its import libraries, Wine 11.2 or newer); the bridge runs in
# whatever Wine you use. libusb stays linked through the store path (RUNPATH): see
# docs/packaging.md.
{ lib
, stdenv
, pkg-config
, libusb1
, pkgsCross
, wineWow64Packages
, buildWine ? wineWow64Packages.staging  # not "wine": callPackage would fill that with pkgs.wine (too old)
}:

let
  src = ../..;
  version = lib.head (lib.match ".*VERSION[[:space:]]*:=[[:space:]]*([0-9.]+).*"
    (builtins.readFile (src + "/Makefile")));
in
stdenv.mkDerivation {
  pname = "artwine-bridge";
  inherit version;

  # The checkout without .git, a local build/ and Nix result links.
  src = lib.cleanSourceWith {
    src = lib.cleanSource src;
    filter = path: type: !(type == "directory" && baseNameOf path == "build");
  };

  nativeBuildInputs = [ pkg-config pkgsCross.mingwW64.buildPackages.gcc ];
  buildInputs = [ libusb1 ];

  makeFlags = [
    "PREFIX=${placeholder "out"}"
    "WINELIB=${buildWine}/lib/wine/x86_64-windows"
  ];

  # No wrapper: "auto" writes the CLI's own path into a systemd user unit, and a wrapper would
  # put its hidden inner script there. NixOS's systemd user PATH already has the tools it needs.

  meta = {
    description = "Connects Arturia's software in Wine to Arturia hardware over USB";
    homepage = "https://github.com/ostropunk/artwine-bridge";
    license = lib.licenses.lgpl21Plus;
    platforms = [ "x86_64-linux" ];
    mainProgram = "artwine-bridge";
  };
}
