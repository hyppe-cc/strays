// What the bridge's own files share. Blood never calls these.
#pragma once
#import <Cocoa/Cocoa.h>
#include <stdint.h>

NSWindow *strays_window(uint64_t host);
NSString *strays_text(const uint8_t *p, uint64_t n);
NSArray<NSString *> *strays_list(const uint8_t *p, uint64_t n);
BOOL strays_over_native(NSWindow *win, NSPoint p);  // a control or the PDF lies there, and the mouse is theirs
NSWindow *strays_shelf_window(void);  // the live panel, while it shows
NSWindow *strays_intro_window(void);  // the welcome, while it shows
BOOL strays_less_motion(void);  // macOS asks for less movement
void strays_pdf_dim(BOOL on);
void strays_code_dim(BOOL on);
void strays_fade(NSView *v, BOOL in);  // shows or hides it softly
void strays_at_once(NSView *v, BOOL in);  // the same without fading, also when it is just doing that
void strays_leave(NSView *v, uint32_t side);  // it goes along with its panel, 0 at the right and 1 at the bottom, or fades
// The part of a view that a floating sidebar lies over: it is not drawn, and takes no clicks.
void strays_cover_view(NSView *v);
BOOL strays_covered(NSView *v, NSPoint p);  // p as in hitTest:
// Markdown as the reader shows it. `inks` as in `strays_reader_text`, `path` is the file, for its pictures, and `room` how wide those may be.
NSAttributedString *strays_marked(NSString *text, NSString *path, const uint32_t *inks, double room);
void strays_drop_front(void);  // what takes files lies over every native view, or those would take them
void strays_open_link(id link);  // in the browser or in Mail, and nothing else
void strays_code_cover(void);
void strays_reader_cover(void);
// While the keyboard is in `v`, it keeps what `wants` says and the app gets the rest. Then `focus` takes the keyboard back, if there is one.
void strays_share_keys(NSView *v, BOOL (^wants)(NSEvent *e), void (^focus)(void));
BOOL strays_moves_page(NSEvent *e);  // up, down, Home, End, Page Up or Page Down
void strays_let_keys_go(NSView *v);  // to the canvas, if they are in `v`
// The fog behind the welcome. A little comes by itself, `open` brings all of it, and `clear` lets it go from the middle outwards.
@interface StraysFog : NSView
@property (weak) NSView *frost;  // blurs what is behind, as far as the fog says
- (void)begin;
- (void)open:(double)seconds;
- (void)clear:(double)seconds;
- (void)end;
@end
// Offers every emoji beside `at` in the view `by`. The block hears the one chosen, or "" for none when `can_clear`; closing it says nothing.
void strays_emoji_show(NSView *by, NSRect at, NSRectEdge edge, BOOL can_clear, void (^picked)(NSString *face));
NSWindow *strays_emoji_window(void);  // while it shows
NSView *strays_canvas_of(NSWindow *win);  // where the toolkit draws
NSWindow *strays_theme_window(void);  // the editor of a theme, while it shows
BOOL strays_bar_shown(NSWindow *win);  // the bar above the files shows in this window
// A menu of our own, see strays_menu.m. `at` is on the screen: a button to point at, or a point. The block hears the place of the
// choice among `items`, or -1. Each item is a letter for its kind, an icon, keys and a title, with "\x1f" between them.
void strays_menu_open(NSWindow *over, NSRect at, BOOL button, BOOL roomy, NSArray<NSString *> *items, void (^done)(NSInteger));
BOOL strays_menu_eats(NSEvent *e);  // it was only for the menu that is open
NSWindow *strays_menu_window(BOOL side);
void strays_menu_away(void);
void strays_menu_try(NSInteger i, BOOL take);
// Pixels for the canvas, at twice the size that `draw` works in, from the lower left.
void strays_paint(uint8_t *out, uint64_t len, uint32_t w, uint32_t h, void (^draw)(double w, double h));
NSColor *strays_shell_color(void);
// The corners of a panel inside its rim, see ROUND_SHELL in ui/style.blood.
enum { SHELL_ROUND = 15 };
BOOL strays_shell_light(void);  // everything is light, not only the shell
void strays_popover_keys(NSPopover *pop);  // while it shows, what is typed goes to it
void strays_bar_tone(void);  // after the look of the window changed
void strays_pdf_tone(void);  // of the theme on the shell, or nil without one
void strays_post(uint32_t kind, uint64_t a, uint64_t b, NSData *payload);  // from any thread
BOOL strays_tty_leave(void);
uint32_t strays_code_waiting(void);  // how many pages have something that is not saved  // before quitting: nothing runs in a terminal, or the person said that it may end
