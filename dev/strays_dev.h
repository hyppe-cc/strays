// Development only, see strays_dev.m. Points are from the window's top left. `mods`: 1 = Command, 2 = Shift, and for a key 32 = Control. `host` 1 is the live panel, 2 the emoji picker, 3 the editor of a theme.
#pragma once
#include <stdint.h>

void strays_dev_press(uint64_t host, float x, float y, float to_x, float to_y, uint32_t mods);
void strays_dev_side(uint64_t host, uint32_t forward, float x);  // a side button of the mouse
// Files as from another app, held over (x, y) or dropped there with `go`. `mask` as in NSDragOperation.
void strays_dev_drop(uint64_t host, float x, float y, uint32_t mask, uint32_t go, const uint8_t *paths, uint64_t len);
void strays_dev_hover(uint64_t host, float x, float y);
void strays_dev_key(uint64_t host, const uint8_t *chars, uint64_t len, uint32_t code, uint32_t mods);
void strays_dev_compose(uint64_t host, const uint8_t *chars, uint64_t len);
void strays_dev_aside(uint64_t host);
void strays_dev_place(uint64_t host, float *x, float *y);
void strays_dev_shot(uint64_t host, const uint8_t *path, uint64_t len);
void strays_intro_press(int32_t which);  // in strays_intro.m: a switch, -1 = the main button, -2 = Skip
void strays_dev_film(uint64_t host, const uint8_t *path, uint64_t len, uint32_t count, uint32_t every);  // host 0 = the welcome
void strays_dev_choose(uint64_t host, uint32_t item);
void strays_dev_next_menu(uint32_t item, const uint8_t *path, uint64_t len);
