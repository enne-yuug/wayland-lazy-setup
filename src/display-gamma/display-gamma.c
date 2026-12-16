/*
 * display-gamma: load an ICC profile's calibration curves (its vcgt tag) onto
 * one output of a wlroots compositor (dwl), through wlr-gamma-control.
 * Part of wayland-lazy-setup: install.sh builds it into /usr/local/bin, and
 * display-gamma.service (system/etc/systemd/user) runs it with
 * ~/.local/share/icc/display.icc, which install.sh links only on a machine
 * whose built-in panel has a profile in machines/ (see setup_panel_profile).
 *
 *   display-gamma PROFILE.icc [OUTPUT]     OUTPUT defaults to eDP-1
 *
 * The compositor drops the curves when this client disconnects, so it stays
 * running. It waits for a compositor, applies the curves, and when that
 * compositor goes away (logout) it waits for the next one.
 *
 * Build: make (needs wayland-scanner and wayland-client: the wayland
 * package); install.sh runs `make install PREFIX=/usr/local`.
 */
#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>
#include <wayland-client.h>
#include "gamma-protocol.h"

#define VCGT_MAX 4096

static float curve[3][VCGT_MAX]; /* 0..1 */
static unsigned curve_len;
static const char *want_name = "eDP-1";

struct out {
	struct wl_output *wl;
	char *name;
	struct zwlr_gamma_control_v1 *gamma;
	struct out *next;
};

static struct zwlr_gamma_control_manager_v1 *manager;
static struct out *outs;
static int failed;

static uint32_t be32(const unsigned char *p) { return (uint32_t)p[0] << 24 | p[1] << 16 | p[2] << 8 | p[3]; }
static uint16_t be16(const unsigned char *p) { return p[0] << 8 | p[1]; }

/* read PATH's vcgt tag into curve[][] */
static int load_vcgt(const char *path)
{
	FILE *f = fopen(path, "rb");
	if (!f) { perror(path); return -1; }
	static unsigned char d[1 << 20];
	size_t n = fread(d, 1, sizeof d, f);
	fclose(f);
	if (n < 132) goto bad;
	uint32_t count = be32(d + 128);
	for (uint32_t i = 0; i < count && 144 + 12 * i <= n; i++) {
		const unsigned char *t = d + 132 + 12 * i;
		if (memcmp(t, "vcgt", 4)) continue;
		uint32_t off = be32(t + 4), len = be32(t + 8);
		if ((uint64_t)off + len > n || len < 18) goto bad;
		const unsigned char *v = d + off;
		uint32_t type = be32(v + 8);
		if (type == 0) { /* table */
			unsigned ch = be16(v + 12), cnt = be16(v + 14), sz = be16(v + 16);
			if (ch != 3 || cnt < 2 || cnt > VCGT_MAX || (sz != 1 && sz != 2)
					|| 18 + 3ul * cnt * sz > len) goto bad;
			const unsigned char *p = v + 18;
			for (int c = 0; c < 3; c++)
				for (unsigned k = 0; k < cnt; k++, p += sz)
					curve[c][k] = sz == 2 ? be16(p) / 65535.f : *p / 255.f;
			curve_len = cnt;
			return 0;
		}
		fprintf(stderr, "%s: vcgt formula type not supported\n", path);
		return -1;
	}
	fprintf(stderr, "%s: no vcgt tag\n", path);
	return -1;
bad:
	fprintf(stderr, "%s: not a usable ICC profile\n", path);
	return -1;
}

static float eval(int c, float x)
{
	float pos = x * (curve_len - 1);
	unsigned i = (unsigned)pos;
	if (i >= curve_len - 1) return curve[c][curve_len - 1];
	float t = pos - i;
	return curve[c][i] * (1 - t) + curve[c][i + 1] * t;
}

static void gamma_size(void *data, struct zwlr_gamma_control_v1 *g, uint32_t size)
{
	struct out *o = data;
	size_t bytes = (size_t)size * 3 * sizeof(uint16_t);
	int fd = memfd_create("display-gamma", MFD_CLOEXEC);
	if (fd < 0 || ftruncate(fd, bytes) < 0) { perror("memfd"); exit(1); }
	uint16_t *tab = mmap(NULL, bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
	if (tab == MAP_FAILED) { perror("mmap"); exit(1); }
	for (int c = 0; c < 3; c++)
		for (uint32_t k = 0; k < size; k++)
			tab[c * size + k] = (uint16_t)(eval(c, size > 1 ? (float)k / (size - 1) : 0) * 65535 + .5f);
	munmap(tab, bytes);
	zwlr_gamma_control_v1_set_gamma(g, fd);
	close(fd);
	fprintf(stderr, "display-gamma: curves applied to %s (%u entries)\n", o->name, size);
}

static void gamma_failed(void *data, struct zwlr_gamma_control_v1 *g)
{
	struct out *o = data;
	fprintf(stderr, "display-gamma: compositor refused gamma on %s (another client holds it?)\n", o->name);
	failed = 1;
}

static const struct zwlr_gamma_control_v1_listener gamma_listener = { gamma_size, gamma_failed };

static void try_attach(struct out *o)
{
	if (o->gamma || !manager || !o->name || strcmp(o->name, want_name)) return;
	o->gamma = zwlr_gamma_control_manager_v1_get_gamma_control(manager, o->wl);
	zwlr_gamma_control_v1_add_listener(o->gamma, &gamma_listener, o);
}

static void out_name(void *data, struct wl_output *wl, const char *name)
{
	struct out *o = data;
	free(o->name);
	o->name = strdup(name);
	try_attach(o);
}
static void out_geometry(void *d, struct wl_output *w, int32_t x, int32_t y, int32_t pw, int32_t ph,
		int32_t sp, const char *mk, const char *md, int32_t tr) {}
static void out_mode(void *d, struct wl_output *w, uint32_t f, int32_t wd, int32_t h, int32_t r) {}
static void out_done(void *d, struct wl_output *w) {}
static void out_scale(void *d, struct wl_output *w, int32_t s) {}
static void out_description(void *d, struct wl_output *w, const char *s) {}

static const struct wl_output_listener out_listener = {
	out_geometry, out_mode, out_done, out_scale, out_name, out_description,
};

static void global(void *data, struct wl_registry *reg, uint32_t id, const char *iface, uint32_t ver)
{
	if (!strcmp(iface, wl_output_interface.name)) {
		if (ver < 4) return; /* needs the name event */
		struct out *o = calloc(1, sizeof *o);
		o->wl = wl_registry_bind(reg, id, &wl_output_interface, 4);
		wl_output_add_listener(o->wl, &out_listener, o);
		o->next = outs;
		outs = o;
	} else if (!strcmp(iface, zwlr_gamma_control_manager_v1_interface.name)) {
		manager = wl_registry_bind(reg, id, &zwlr_gamma_control_manager_v1_interface, 1);
		for (struct out *o = outs; o; o = o->next) try_attach(o);
	}
}
static void global_remove(void *data, struct wl_registry *reg, uint32_t id) {}
static const struct wl_registry_listener reg_listener = { global, global_remove };

/* connect to $WAYLAND_DISPLAY, else to any socket in $XDG_RUNTIME_DIR */
static struct wl_display *connect_any(void)
{
	const char *env = getenv("WAYLAND_DISPLAY");
	struct wl_display *dpy;
	if (env && (dpy = wl_display_connect(env))) return dpy;
	const char *run = getenv("XDG_RUNTIME_DIR");
	DIR *dir = run ? opendir(run) : NULL;
	if (!dir) return NULL;
	struct dirent *e;
	dpy = NULL;
	while (!dpy && (e = readdir(dir))) {
		if (strncmp(e->d_name, "wayland-", 8) || strchr(e->d_name, '.')) continue;
		dpy = wl_display_connect(e->d_name);
	}
	closedir(dir);
	return dpy;
}

static void reset(void)
{
	for (struct out *o = outs, *n; o; o = n) {
		n = o->next;
		free(o->name);
		free(o);
	}
	outs = NULL;
	manager = NULL;
	failed = 0;
}

int main(int argc, char **argv)
{
	if (argc < 2 || argc > 3) {
		fprintf(stderr, "usage: display-gamma PROFILE.icc [OUTPUT]\n");
		return 2;
	}
	if (argc == 3) want_name = argv[2];
	if (load_vcgt(argv[1])) return 1;
	for (;;) {
		struct wl_display *dpy = connect_any();
		if (!dpy) { sleep(2); continue; }
		struct wl_registry *reg = wl_display_get_registry(dpy);
		wl_registry_add_listener(reg, &reg_listener, NULL);
		while (!failed && wl_display_dispatch(dpy) != -1)
			;
		wl_display_disconnect(dpy); /* compositor gone, or refused */
		int wait = failed ? 10 : 2;
		reset();
		sleep(wait);
	}
}
