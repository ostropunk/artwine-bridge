VERSION   := 0.4.0
PREFIX    ?= /usr
LIBDIR    ?= $(PREFIX)/lib/artwine-bridge
BINDIR    ?= $(PREFIX)/bin
UDEVDIR   ?= $(PREFIX)/lib/udev/rules.d
DOCDIR    ?= $(PREFIX)/share/doc/artwine-bridge
# Wine's PE import libraries (libwinecrt0.a, libntdll.a). Arch: wine;
# Fedora/Nobara: wine-devel; Debian/Ubuntu: libwine-dev; WineHQ builds in /opt.
WINELIB_DIRS := $(wildcard /usr/lib/wine/x86_64-windows /usr/lib64/wine/x86_64-windows \
                /usr/lib64/wine-*/wine/x86_64-windows /usr/lib/*/wine/x86_64-windows \
                /opt/wine*/lib64/wine/x86_64-windows /opt/wine*/lib/wine/x86_64-windows)
WINELIB   ?= $(firstword $(foreach d,$(WINELIB_DIRS),$(if $(wildcard $(d)/libwinecrt0.a),$(d))))
MINGW     ?= x86_64-w64-mingw32-gcc
CFLAGS    ?= -O2
CFLAGS    += -Wall -Wextra
MINGW_CFLAGS ?= -O2 -Wall -Wextra
# Host nm; only used to turn "Wine too old" into a sentence instead of a linker error.
NM        ?= nm
# libusb's flags, split so a packager can override them. To link libusb
# statically, so the built .so has no runtime dependency on it:
#   make USB_LIBS="-Wl,-Bstatic -lusb-1.0 -Wl,-Bdynamic"
USB_CFLAGS  ?= $$(pkg-config --cflags libusb-1.0)
USB_LIBS    ?= $$(pkg-config --libs libusb-1.0)
LDFLAGS_END ?=
B         := build

all: $(B)/libusb.dll $(B)/artwine.so

$(B):
	mkdir -p $@

$(B)/libusb.dll: src/pe.c src/common.h | $(B)
	@test -f "$(WINELIB)/libwinecrt0.a" -a -f "$(WINELIB)/libntdll.a" || { \
	  echo "Wine's x86_64-windows import libraries (libwinecrt0.a, libntdll.a) not found."; \
	  echo "Install them: Fedora/Nobara 'sudo dnf install wine-devel', Debian/Ubuntu 'libwine-dev'."; \
	  echo "Or point to them: make WINELIB=/path/to/wine/x86_64-windows"; \
	  echo "(The .a files in x86_64-unix are the wrong kind and won't link.)"; exit 1; }
# Wine 11.2 added __wine_load_unix_lib, which src/pe.c imports. Catch an older
# Wine here: otherwise the link fails with a bare "undefined reference".
	@if $(NM) -g --defined-only "$(WINELIB)/libwinecrt0.a" >/dev/null 2>&1; then \
	  $(NM) -g --defined-only "$(WINELIB)/libwinecrt0.a" 2>/dev/null | grep -q __wine_load_unix_lib || { \
	    echo "Wine at $(WINELIB) is too old: libwinecrt0.a does not export __wine_load_unix_lib."; \
	    echo "The bridge needs Wine 11.2 or newer; see Requirements in README.md."; \
	    echo "Or point at a newer one: make WINELIB=/path/to/wine/x86_64-windows"; exit 1; }; \
	fi
	$(MINGW) $(MINGW_CFLAGS) -shared -o $@ src/pe.c $(WINELIB)/libwinecrt0.a $(WINELIB)/libntdll.a -lkernel32

$(B)/artwine.so: src/unix.c src/common.h | $(B)
	@pkg-config --exists libusb-1.0 || { \
	  echo "libusb headers not found (pkg-config can't find libusb-1.0)."; \
	  echo "Install them: Fedora/Nobara 'sudo dnf install libusb1-devel' (not 'libusb', that's the old 0.1),"; \
	  echo "Debian/Ubuntu 'sudo apt install libusb-1.0-0-dev', Arch 'sudo pacman -S libusb'."; exit 1; }
	@pkg-config --atleast-version=1.0.27 libusb-1.0 || { \
	  echo "libusb $$(pkg-config --modversion libusb-1.0) is too old; the bridge needs 1.0.27 or newer."; \
	  echo "Update your system or libusb first."; exit 1; }
	$(CC) $(CFLAGS) $(LDFLAGS) -fPIC -shared -o $@ src/unix.c $(USB_CFLAGS) $(USB_LIBS) $(LDFLAGS_END) -lpthread

$(B)/usbtest.exe: test/usbtest.c | $(B)
	$(MINGW) $(MINGW_CFLAGS) -Wno-cast-function-type -o $@ test/usbtest.c

test: all $(B)/usbtest.exe
	ARTWINE_LOG=$(CURDIR)/$(B)/test.log wine $(B)/usbtest.exe 'Z:$(subst /,\,$(CURDIR)/$(B)/libusb.dll)'

# Compare the fallbacks for libusb < 1.0.30 with libusb's own functions on the attached devices.
test-fallback: src/unix.c src/common.h test/fallback_test.c | $(B)
	$(CC) $(CFLAGS) -o $(B)/fallback_test test/fallback_test.c $(USB_CFLAGS) $(USB_LIBS) -lpthread
	$(B)/fallback_test

install: all
	install -Dm644 $(B)/libusb.dll  $(DESTDIR)$(LIBDIR)/libusb.dll
	install -Dm755 $(B)/artwine.so  $(DESTDIR)$(LIBDIR)/artwine.so
	install -Dm755 artwine-bridge   $(DESTDIR)$(BINDIR)/artwine-bridge
	install -Dm644 udev/70-artwine-arturia.rules $(DESTDIR)$(UDEVDIR)/70-artwine-arturia.rules
	install -Dm644 README.md        $(DESTDIR)$(DOCDIR)/README.md
	install -Dm644 -t $(DESTDIR)$(DOCDIR)/docs docs/*.md

# Release download: ready-built bridge + install.sh, no compiler needed to install.
DIST := artwine-bridge-$(VERSION)
dist: all
	rm -rf $(B)/$(DIST) && mkdir -p $(B)/$(DIST)/build $(B)/$(DIST)/udev
	cp $(B)/libusb.dll $(B)/artwine.so $(B)/$(DIST)/build/
	cp -r artwine-bridge install.sh README.md LICENSE docs $(B)/$(DIST)/
	cp udev/70-artwine-arturia.rules $(B)/$(DIST)/udev/
	tar -C $(B) --owner=0 --group=0 -czf $(B)/$(DIST)-x86_64.tar.gz $(DIST)
	cd $(B) && sha256sum $(DIST)-x86_64.tar.gz > $(DIST)-x86_64.tar.gz.sha256

clean:
	rm -rf $(B)

.PHONY: all test test-fallback install dist clean
