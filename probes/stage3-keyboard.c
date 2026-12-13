// Keep the headless seat's virtual keyboard and XKB map alive between test steps.
#define _GNU_SOURCE
#include <linux/input-event-codes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>
#include "virtual-keyboard.h"

static struct wl_seat *seat;
static struct zwp_virtual_keyboard_manager_v1 *manager;

static void global(void *data, struct wl_registry *registry, uint32_t id,
                   const char *interface, uint32_t version) {
    if (!strcmp(interface, wl_seat_interface.name) && !seat)
        seat = wl_registry_bind(registry, id, &wl_seat_interface, 1);
    else if (!strcmp(interface, zwp_virtual_keyboard_manager_v1_interface.name))
        manager = wl_registry_bind(registry, id, &zwp_virtual_keyboard_manager_v1_interface, 1);
}
static void removed(void *data, struct wl_registry *registry, uint32_t id) {}

static uint32_t now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint32_t)(ts.tv_sec * 1000u + ts.tv_nsec / 1000000);
}

int main(void) {
    struct wl_display *display = wl_display_connect(NULL);
    if (!display) return 1;
    struct wl_registry *registry = wl_display_get_registry(display);
    const struct wl_registry_listener listener = {global, removed};
    wl_registry_add_listener(registry, &listener, NULL);
    if (wl_display_roundtrip(display) < 0 || !seat || !manager) return 1;

    struct xkb_context *context = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
    if (!context) return 1;
    struct xkb_keymap *map = xkb_keymap_new_from_names(context, NULL, XKB_KEYMAP_COMPILE_NO_FLAGS);
    if (!map) return 1;
    char *text = xkb_keymap_get_as_string(map, XKB_KEYMAP_FORMAT_TEXT_V1);
    FILE *file = tmpfile();
    if (!text || !file) return 1;
    size_t length = strlen(text) + 1;
    if (fwrite(text, 1, length, file) != length || fflush(file)) return 1;
    rewind(file);
    struct zwp_virtual_keyboard_v1 *keyboard =
        zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(manager, seat);
    zwp_virtual_keyboard_v1_keymap(keyboard, WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1, fileno(file), length);
    if (wl_display_roundtrip(display) < 0) return 1;
    free(text);
    fclose(file);

    setvbuf(stdout, NULL, _IOLBF, 0);
    puts("ready");
    char line[48];
    uint32_t modifiers = 0;
    while (fgets(line, sizeof(line), stdin)) {
        unsigned code, down;
        if (sscanf(line, "%u %u", &code, &down) != 2 || down > 1) return 1;
        zwp_virtual_keyboard_v1_key(keyboard, now_ms(), code, down);
        const char *modifier = code == KEY_LEFTALT ? XKB_MOD_NAME_ALT :
                               code == KEY_LEFTSHIFT ? XKB_MOD_NAME_SHIFT : NULL;
        if (modifier) {
            xkb_mod_index_t index = xkb_keymap_mod_get_index(map, modifier);
            if (index >= 32) return 1;
            uint32_t bit = 1u << index;
            modifiers = down ? modifiers | bit : modifiers & ~bit;
            zwp_virtual_keyboard_v1_modifiers(keyboard, modifiers, 0, 0, 0);
        }
        if (wl_display_roundtrip(display) < 0) return 1;
        puts("ok");
    }
    zwp_virtual_keyboard_v1_destroy(keyboard);
    wl_display_flush(display);
    wl_display_disconnect(display);
    xkb_keymap_unref(map);
    xkb_context_unref(context);
    return 0;
}
