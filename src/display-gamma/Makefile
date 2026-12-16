# display-gamma (see display-gamma.c). install.sh: make && make install
# PREFIX=/usr/local DESTDIR=...; the generated protocol files stay out of git.
PREFIX ?= /usr/local
CFLAGS ?= -O2 -Wall

display-gamma: display-gamma.c gamma-protocol.c gamma-protocol.h
	$(CC) $(CFLAGS) -o $@ display-gamma.c gamma-protocol.c $$(pkg-config --cflags --libs wayland-client)
gamma-protocol.h: wlr-gamma-control-unstable-v1.xml
	wayland-scanner client-header $< $@
gamma-protocol.c: wlr-gamma-control-unstable-v1.xml
	wayland-scanner private-code $< $@
install: display-gamma
	install -Dm755 display-gamma $(DESTDIR)$(PREFIX)/bin/display-gamma
clean:
	rm -f display-gamma gamma-protocol.c gamma-protocol.h
.PHONY: install clean
