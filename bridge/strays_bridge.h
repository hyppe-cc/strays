// Strays native bridge: the macOS features Blood's `ui` does not offer.
// It holds no product rules. Every call is made from the UI thread unless noted.
// Paths are UTF-8 byte slices. Lists of paths are separated by NUL bytes.
#pragma once
#include <stdint.h>

// Events, read with strays_next after the wake descriptor becomes readable.
enum {
    STRAYS_EV_FILE = 1,          // a = STRAYS_FS_* flags, b = event ID, payload = path
    STRAYS_EV_HISTORY_DONE = 2,  // b = event ID: everything from while the app was closed was delivered
    STRAYS_EV_THUMB = 3,         // a = request, b = width << 32 | height, payload = straight-alpha RGBA, then the
                                 // file's own width and height as two uint32, 0 when unknown
    STRAYS_EV_THUMB_FAILED = 4,  // a = request
    STRAYS_EV_RIGHT_CLICK = 5,   // a = host, b = x * 64 << 32 | y * 64, in points from the top left, payload = "c" for the left button with Control
    STRAYS_EV_PLAY_ENDED = 6,
    STRAYS_EV_REOPEN = 7,        // the Dock icon was clicked
    STRAYS_EV_DRAG = 8,          // a drag began: a = host, b = where the button went down, as in RIGHT_CLICK
    STRAYS_EV_DROP = 9,          // files were dropped on a row: a = row, b = STRAYS_DROP_*, payload = paths
    STRAYS_EV_DROP_IN = 31,      // on one of strays_drop_places: a = STRAYS_DROP_*, payload = its folder and the paths
    STRAYS_EV_BAR = 10,          // a control of the bar changed: a = STRAYS_BAR_*, b = its value, payload = the search
    STRAYS_EV_OPEN = 11,         // files or folders were opened from Finder or by `stray`: a = 1 for the main window, payload = paths
    STRAYS_EV_PINCH = 12,        // a = window, b = where, as in RIGHT_CLICK, payload = scale * 65536 as text
    STRAYS_EV_NOT_DEFAULT = 13,  // macOS did not let Strays become the default app
    STRAYS_EV_INTRO = 14,        // the welcome: a = STRAYS_INTRO_*, b = a bit for each folder whose switch is on
    STRAYS_EV_SHELF = 15,        // the live panel: a = STRAYS_SHELF_*, b = 1 when the pointer came, 0 when it left
    STRAYS_EV_SIDE = 16,         // a side button of the mouse: a = window, b = where the pointer is, with a payload for forward and none for back
    STRAYS_EV_NUMBER = 19,       // Control and a number: a = window, b = the number, from 1 to 9
    STRAYS_EV_EMOJI = 17,        // chosen in strays_emoji_pick: payload = the emoji, or nothing for none
    STRAYS_EV_MENU = 20,         // a menu closed: a = window, b = its number << 32 | the place of the choice, from 1, or 0 for none
    STRAYS_EV_TTY = 21,          // a terminal opened: a = the number it was asked for with, b = process << 32 | descriptor, or 0 and payload = why not
    STRAYS_EV_TTY_END = 22,      // its process ended: a = process, b = status as in a shell, or 0xffffffff when nobody knows
    STRAYS_EV_TTY_DIR = 24,      // its shell went to another folder: a = process, payload = path without links
    STRAYS_EV_LINK = 25,         // the same as STRAYS_EV_TTY, for strays_link_open
    STRAYS_EV_PLUGINS = 23,      // b = how many texts come before the facts, payload = folder name and plugin.json of each, ours first with a / before their names,
                                 // and then folder name, print, Git address and commit of the others, all separated by NUL
    STRAYS_EV_PLUGIN_CAME = 26,  // a = the number of the call, payload = where it waits, plugin.json, print, commit and why not, separated by NUL
    STRAYS_EV_PLUGIN_DONE = 27,  // payload = why not, or nothing
    STRAYS_EV_ASKED = 29,        // `stray` in a terminal: a = the number for the answer, b = process, payload = word, path and line, separated by NUL
    STRAYS_EV_NEAR = 30,         // a file in the hand: a = 1 at the left edge or over the sidebar, 0 away from it
    STRAYS_EV_SETTINGS = 28,     // chosen in the app menu
    STRAYS_EV_TYPED = 32,        // in code: a = page, b = the how manieth change, payload = all of the text
    STRAYS_EV_PASTED = 34,       // for strays_tty_paste: a = its number, payload = one or more paths as a shell reads them, or nothing when it failed
    STRAYS_EV_PASTE_IN = 35,     // for strays_paste_in: payload = the folder, and then with a = 0 the files, or with a = 1 where the picture waits, "" when it failed, and the time. All separated by NUL
    STRAYS_EV_FOUND = 36,        // for strays_path_find: a = its number, b = the place of what is there << 1 | 1 for a folder, payload = its path, or nothing
    STRAYS_EV_KEEP = 33,         // Command-S in code: a = page
    STRAYS_EV_THEME = 18,        // changed in strays_theme_edit: payload = the theme as text, or nothing for none
};

enum {
    STRAYS_DROP_DIRS = 1,   // there are folders among them
    STRAYS_DROP_COPY = 2,   // they stay where they are, and a copy comes
    STRAYS_DROP_OPENS = 4,  // on an open file: it opens there
};

// The live panel. Where an event or a call names a window, 0 is this one.
enum {
    STRAYS_SHELF_OPEN = 1,
    STRAYS_SHELF_AIRDROP = 2,
    STRAYS_SHELF_UNDO = 3,
    STRAYS_SHELF_CLOSE = 4,
    STRAYS_SHELF_OVER = 5,
};
enum {
    STRAYS_SHELF_PLAYS = 1,     // it opens a video or a sound
    STRAYS_SHELF_CAN_UNDO = 2,  // the second button takes the move back
};

enum {
    STRAYS_INTRO_ALLOW = 1,  // ask for the home folder, then strays_intro_answer
    STRAYS_INTRO_DONE = 2,   // it ended, and the switches count
    STRAYS_INTRO_SKIPPED = 3,  // it ended before the switches showed
    STRAYS_INTRO_AGAIN = 4,  // chosen from the app menu
};

enum {
    STRAYS_BAR_SEARCH = 1,
    STRAYS_BAR_VIEW = 2,    // which of the parts given to strays_bar_parts
    STRAYS_BAR_SIZE = 3,    // 0 to 65536
    STRAYS_BAR_SORT = 4,    // which of the names given to strays_bar_make
    STRAYS_BAR_SELECT = 5,  // 1 = start selecting, 0 = done
    STRAYS_BAR_MEDIA = 6,   // 1 = only photos, video and sound
    STRAYS_BAR_ITEM = 7,    // which button of a plugin
};

enum {
    STRAYS_FS_DIR = 1,      // the path is a folder
    STRAYS_FS_ARRIVED = 2,  // created or renamed: a folder's contents need a look
    STRAYS_FS_REPLAY = 4,   // happened while the app was closed
    STRAYS_FS_LOST = 8,     // macOS dropped events below this path
};

int32_t  strays_start(void);  // wake descriptor, or -1
int32_t  strays_launched(void);  // -1 = still starting, 1 = opened by itself, 0 = opened to show a file or the like
int32_t  strays_next(uint32_t *kind, uint64_t *a, uint64_t *b, uint64_t *len);  // 1 = an event is current
void     strays_wake(void);   // from any thread: wakes the UI loop
uint64_t strays_payload(uint8_t *out, uint64_t cap);  // copies the current event's payload

int32_t  strays_watch(const uint8_t *paths, uint64_t len, uint64_t since);  // replaces the watched folders
uint64_t strays_event_id(void);
uint64_t strays_journal(const uint8_t *path, uint64_t len, uint8_t *out, uint64_t cap);  // which disk the IDs belong to

void     strays_thumb(uint64_t request, const uint8_t *path, uint64_t len, uint32_t px, uint32_t square);
void     strays_thumb_cancel(uint64_t request);
void     strays_shape(const uint8_t *path, uint64_t len, float *w, float *h);  // a picture's or video's own size, or 0

int32_t  strays_play_open(const uint8_t *path, uint64_t len);
void     strays_play_close(void);
void     strays_play_set(uint32_t playing);
void     strays_play_mute(uint32_t on);  // stays for the next file too
void     strays_play_seek(double seconds);
int32_t  strays_play_info(double *at, double *duration, uint32_t *w, uint32_t *h, uint32_t *playing);
uint64_t strays_play_frame(void);  // a CVPixelBufferRef valid until the next call, or 0 when unchanged

int32_t  strays_track_clicks(uint64_t host);  // report right-clicks in this window
// Opens a menu. Items are NUL-separated: a letter for what it is, its icon, its keys and its title, with "\x1f" between them.
// The letters: "." a command, "!" a greyed one, "+" a checked one, "-" a line, ">" one with more beside it, which lasts until "<".
// With `w` it points at that rectangle; without, it opens at (x, y). The choice comes as STRAYS_EV_MENU. Answers its number.
uint64_t strays_menu(uint64_t host, const uint8_t *items, uint64_t len, float x, float y, float w, float h, uint32_t roomy);
// Rectangles of the main window, each as x, y, width and height from its top left. Only from the first are files dragged. In the others the app
// has its own use for a drag, so there it does not move the window either. Asked at the press: later the panels may lie elsewhere.
void     strays_drag_places(const float *spans, uint64_t len);
void     strays_pages_dim(uint32_t on);  // the text and the PDF let through what lights up under them
int32_t  strays_drag(uint64_t host, const uint8_t *paths, uint64_t len);
// Places of the window that accept files: left, top, width and height of each. `len` counts numbers.
void     strays_drop_rows(uint64_t host, const float *spans, uint64_t len, uint64_t plain);  // the rows after the first `plain` only take folders
// The rest of the window: nine numbers for each place, its rectangle, the one that lights up, and then 1 for only a line around it, 2 when it
// takes nothing that is dragged from Strays, 4 when what is dropped opens. `folders` has where they go. The first one under the pointer counts.
void     strays_drop_places(uint64_t host, const float *spans, uint64_t len, const uint8_t *folders, uint64_t folders_len);

// The bar: search, grid or list, size and sort. `labels`: search, grid, list, size, "sort by", "select", "done", "media only" and what that does, then the name of each order.
// `media`: 0 = all files, 1 = only photos, video and sound, 2 = greyed.
// The search starts `left` points from the left edge, the rest ends `right` points from the right one, centred on `mid`.
void     strays_bar_room(float left, float room);  // where it starts, and what the panels at its right take from it
void     strays_bar_parts(const uint8_t *views, uint64_t views_len, const uint8_t *items, uint64_t items_len);  // the switch and the buttons of plugins: icon, 0x1f and name of each, separated by NUL. A button starts with + when it is lit, else with .
void     strays_cover(float to);  // a floating sidebar lies over everything up to here
void     strays_bar_make(uint64_t host, const uint8_t *labels, uint64_t len, float left, float right, float mid);
void     strays_bar_set(uint32_t has, uint32_t view, uint32_t selecting, uint32_t media, float size, uint32_t sort, const uint8_t *text, uint64_t len);
void     strays_bar_focus(void);  // type in the search

// A new `stamp` means that the file changed. `keys` gives it the keyboard. -1 = not a PDF
int32_t  strays_pdf_show(uint64_t host, const uint8_t *path, uint64_t len, int64_t stamp, uint32_t keys, float x, float y, float w, float h);
void     strays_pdf_hide(uint32_t softly);
void     strays_pdf_zoom(int32_t way);  // 1 = closer, -1 = further, 0 = the whole width
uint32_t strays_pdf_pages(uint32_t *at);  // how many pages, and the one on screen from 1

// The reader. `runs`: how many bytes and their colour as 0xRRGGBB, one after the other. `inks`: words, dimmed words, boxes, links, lines.
// `look`: 1 = Markdown, to be formatted, 2 = lines wrap. `note` goes under the text. `keep` stays where it was scrolled.
void     strays_reader_text(const uint8_t *path, uint64_t path_len, const uint8_t *text, uint64_t len, const uint32_t *runs, uint64_t n, const uint32_t *inks, uint64_t ink_count,
                            const uint8_t *note, uint64_t note_len, uint32_t look, uint32_t keep);
void     strays_reader_place(uint64_t host, float x, float y, float w, float h);  // shows it
void     strays_reader_hide(uint32_t softly);
// The code that plugins show, at the right (0) or at the bottom (1), and which page it is of, so each keeps its place. `lines`: from
// which line, how many, and 1 = new or 2 = gone. `inks`: words, numbers, the grounds and the signs of new lines and of those that are gone, lines, boxes, links.
// `look` as in the reader: formatted there are no numbers, and `path` says where its pictures lie. 4 puts the map of the file at the right, and with 8 people can write in it:
// each change comes as STRAYS_EV_TYPED, and `seen` is the last of those that Strays knows. An older text never takes the place of what was typed.
void     strays_code_text(uint32_t which, uint64_t page, const uint8_t *path, uint64_t path_len, const uint8_t *text, uint64_t len, const uint32_t *runs, uint64_t n, const uint32_t *lines, uint64_t line_n,
                          const uint32_t *inks, uint64_t ink_count, const uint8_t *note, uint64_t note_len, uint32_t look, uint64_t seen);
void     strays_code_unsaved(uint32_t n);  // so many pages have something that is not saved: quitting asks first
void     strays_code_type(uint32_t which, const uint8_t *text, uint64_t len);  // for test runs, see strays_code.m
void     strays_code_line(uint32_t which, uint32_t line);  // by its number, from 1
void     strays_code_place(uint32_t which, uint64_t host, float x, float y, float w, float h, uint32_t softly);  // shows it
void     strays_code_hide(uint32_t which, uint32_t softly);
uint32_t strays_code_state(uint32_t which, uint32_t *top);  // for test runs: how many lines, and which one is at the top
void     strays_leaves(uint32_t side, uint32_t on, float x, float y);  // a panel slides out, and is that far now: what is on it goes along instead of fading
void     strays_bar_thin(uint32_t on, float x, float top, float w);  // over thin files there is only the search, here
uint64_t strays_reader_state(float *scroll);  // for test runs: how much text shows, and how far it was scrolled

// 1 = the person chose `ok`.
// The same with up to three buttons, their names separated by NUL, the last one for Escape. Answers which, from 1.
int32_t  strays_choose(const uint8_t *title, uint64_t title_len, const uint8_t *info, uint64_t info_len, const uint8_t *names, uint64_t names_len);
int32_t  strays_confirm(const uint8_t *title, uint64_t title_len, const uint8_t *info, uint64_t info_len,
                        const uint8_t *ok, uint64_t ok_len, const uint8_t *cancel, uint64_t cancel_len);

// Asks for a name, with `value` to start from. Length of what was typed, 0 = cancelled.
uint64_t strays_ask_name(const uint8_t *title, uint64_t title_len, const uint8_t *info, uint64_t info_len, const uint8_t *value, uint64_t value_len,
                         const uint8_t *ok, uint64_t ok_len, const uint8_t *cancel, uint64_t cancel_len, uint8_t *out, uint64_t cap);

// The three cards on the form for a new space, as RGBA, twice as many pixels as points.
// A folder above the files, in the same way and in three parts: 0 its back, 1 the papers in it, 2 its front.
void     strays_folder(uint8_t *out, uint64_t len, uint32_t w, uint32_t h, uint32_t part, uint32_t hue);
void     strays_cards(uint8_t *out, uint64_t len, uint32_t w, uint32_t h);
// An emoji of `size` points in a square of `w` pixels, for on the shell.
void     strays_emoji_face(const uint8_t *face, uint64_t face_len, uint8_t *out, uint64_t len, uint32_t w, float size);
// Gives the keyboard to the canvas, from the search field for one.
void     strays_focus_canvas(uint64_t host);
// Teaches the canvas of a window to paint grounds with a shadow and the corners of macOS, see strays_plate.m. 0 when it cannot.
uint32_t strays_plates(uint64_t host);
// The colours on the translucent shell, as 0xRRGGBB from top to bottom, three at most; without any only the material shows.
// `light` makes that material light, for dark words.
void     strays_shell(uint64_t host, const uint32_t *colors, uint64_t n, float strength, float noise, uint32_t light);
// The editor of a theme, beside a rectangle of the window. `now` is the theme that shows, and `own` says whether it is the space's own;
// `base` is what shows without one. `words`: automatic, light, dark, opacity, noise, add, remove, code, and the button that takes it off.
void     strays_theme_edit(uint64_t host, float x, float y, float w, float h, const uint8_t *words, uint64_t words_len,
                           const uint8_t *now, uint64_t now_len, const uint8_t *base, uint64_t base_len, uint32_t own);
// The emoji picker. `words`: search, no icon, recent, then its nine groups.
void     strays_emoji_words(const uint8_t *words, uint64_t len, uint32_t spanish);
void     strays_emoji_pick(uint64_t host, float x, float y, float w, float h, uint32_t can_clear);

void     strays_own_app(void);   // makes Quit quit, and reports clicks on the Dock icon
void     strays_activate(void);
void     strays_login_item(const uint8_t *title, uint64_t len);  // adds "Open at Login" to the app menu; off until chosen
void     strays_opener_item(const uint8_t *title, uint64_t len);  // adds the item that makes Strays the default for images and PDF
void     strays_screen(float *w, float *h);  // the room it has for windows

// The live panel, in the middle over the Dock. Shows it, or changes what it says. `words`: title, name, size, open, second button, close.
// `path` is the file whose picture it shows, and a new `stamp` means that the file changed. `look` = STRAYS_SHELF_PLAYS and the like.
void     strays_shelf_show(const uint8_t *words, uint64_t len, const uint8_t *path, uint64_t path_len, int64_t stamp, uint32_t look);
void     strays_shelf_hide(void);

// The welcome. `words` in the order of the T_ names in strays_intro.m, then "symbol/Name" for each folder, "+" first when it is live.
void     strays_intro_veil(uint64_t host);  // hides the main window without a flash, just before the welcome shows
void     strays_intro_show(uint64_t host, const uint8_t *words, uint64_t len, uint32_t granted, uint32_t aside);  // aside = a test run: 1 out of the way, 2 on the other screen
void     strays_intro_answer(int32_t state);  // 1 = home was allowed, 2 = another folder was chosen, 0 = cancelled
void     strays_intro_found(uint64_t count, const uint8_t *paths, uint64_t len);  // files so far, and a few to show
void     strays_welcome_item(const uint8_t *title, uint64_t len);  // adds the item that shows it again
uint32_t strays_calm(void);  // Reduce Motion is on

int32_t  strays_open(const uint8_t *path, uint64_t len);
// Opens these, one path after another as `strays_drag` takes them, in an app by its name or bundle ID. -1 = it is not on this Mac.
int32_t  strays_open_in(const uint8_t *paths, uint64_t len, const uint8_t *app, uint64_t app_len);
// The names of the apps that open folders, with a zero between them. Answers how many bytes.
uint64_t strays_folder_apps(const uint8_t *path, uint64_t len, uint8_t *out, uint64_t cap);
int32_t  strays_open_trash(void);  // in Finder
// Opens a folder in Finder, at what is in it. 0 for a file, a package or on failure: those are shown where they lie.
int32_t  strays_open_folder(const uint8_t *path, uint64_t len);
int32_t  strays_open_url(const uint8_t *url, uint64_t len);
int32_t  strays_airdrop(const uint8_t *paths, uint64_t len);

// Any thread. Neither ever writes over another file.
int32_t  strays_move(const uint8_t *from, uint64_t from_len, const uint8_t *to, uint64_t to_len);  // 0 = done, 1 = name taken, -1 = failed
int32_t  strays_copy(const uint8_t *from, uint64_t from_len, const uint8_t *to, uint64_t to_len);  // the same, and nothing half copied stays
int32_t  strays_make_file(const uint8_t *path, uint64_t len);  // an empty one: 0 = done, 1 = name taken, -1 = failed
int32_t  strays_make_folder(const uint8_t *path, uint64_t len);  // 0 = done, 1 = name taken, -1 = failed
int32_t  strays_drop_folder(const uint8_t *path, uint64_t len);  // 0 = removed; only ever an empty one
int32_t  strays_erase(const uint8_t *path, uint64_t len, uint32_t folders);  // for good. A folder only when `folders` is 1. 0 = gone
uint64_t strays_trash(const uint8_t *path, uint64_t len, uint8_t *out, uint64_t cap);  // length of the new path, 0 = failed

uint64_t strays_resources(uint8_t *out, uint64_t cap);  // where the files that come with the app are
uint64_t strays_home(uint8_t *out, uint64_t cap);     // the real home folder, also inside the sandbox
uint64_t strays_support(uint8_t *out, uint64_t cap);  // where the app keeps its own data
uint32_t strays_sandboxed(void);
int32_t  strays_can_read(const uint8_t *path, uint64_t len);
uint64_t strays_pick_folder(const uint8_t *dir, uint64_t dir_len, const uint8_t *message, uint64_t message_len,
                            const uint8_t *prompt, uint64_t prompt_len, uint8_t *out, uint64_t cap);
int32_t  strays_has_grant(const uint8_t *path, uint64_t len);  // this very folder was picked
void     strays_keep_access(const uint8_t *path, uint64_t len);  // a folder opened with Strays, for the next launch
uint64_t strays_old_list(const uint8_t *key, uint64_t key_len, uint8_t *out, uint64_t cap);  // a list of paths Strays 1.3 kept, separated by NUL
uint64_t strays_restore_access(void);  // re-opens every folder picked before; how many worked
uint64_t strays_mac_name(uint8_t *out, uint64_t cap);  // as in System Settings
uint64_t strays_language(uint8_t *out, uint64_t cap);  // "en", "es", ...
int64_t  strays_now(void);  // nanoseconds since 1970
int32_t  strays_zone(uint32_t i, int64_t *from, int64_t *offset);  // the i-th change of local time; 0 = no more

// Terminals, see strays_tty.m. The shells run in a helper outside the sandbox, which only the download has.
uint32_t strays_tty_there(void);  // 1 = this app has the helper
void     strays_plugins(void);  // answers with STRAYS_EV_PLUGINS, now and whenever the app comes to the front
void     strays_plugins_ask(void);  // the same once more
// For Settings, see helper/strays_terminal.m. The first answers with STRAYS_EV_PLUGIN_CAME, the other two with STRAYS_EV_PLUGIN_DONE.
void     strays_plugin_fetch(uint64_t no, const uint8_t *from, uint64_t from_len, uint32_t git);
void     strays_plugin_settle(const uint8_t *waiting, uint64_t waiting_len, const uint8_t *plugin, uint64_t plugin_len, const uint8_t *print, uint64_t print_len, uint32_t keep);
void     strays_plugin_drop(const uint8_t *plugin, uint64_t len);
void     strays_plugin_show(const uint8_t *plugin, uint64_t len, uint32_t own, uint32_t log);  // in Finder, or what it wrote
void     strays_window_tone(uint64_t host, uint32_t light);  // the look of a window without a shell of its own
void     strays_settings_item(const uint8_t *title, uint64_t len);  // in the app menu, with Command-,. Posts STRAYS_EV_SETTINGS
// Starts the shell in `dir`, or `run` in that shell. `env` has names and values, one after the other, separated by NUL. Answers with STRAYS_EV_TTY.
void     strays_tty_open(uint64_t no, const uint8_t *dir, uint64_t dir_len, const uint8_t *run, uint64_t run_len, const uint8_t *env, uint64_t env_len,
                         uint32_t rows, uint32_t cols);
// Starts the program of a plugin, which is read, written, ended and closed as a terminal is.
void     strays_link_open(uint64_t no, const uint8_t *plugin, uint64_t plugin_len, const uint8_t *program, uint64_t program_len, uint32_t own,
                          const uint8_t *print, uint64_t print_len);  // `print`: of the files that people agreed to
int64_t  strays_tty_read(int32_t fd, uint8_t *out, uint64_t cap);  // how many bytes, 0 = nothing now, -1 = it is over
int64_t  strays_tty_write(int32_t fd, const uint8_t *bytes, uint64_t len);  // how many went, -1 = it is over
void     strays_tty_size(int32_t fd, uint32_t rows, uint32_t cols, uint32_t width, uint32_t height);
uint32_t strays_tty_busy(int32_t fd);  // 1 = a program runs in it. A shell that waits for a command is none
// Asks which of these paths, separated by NUL, is there first. STRAYS_EV_FOUND has the answer.
void     strays_path_find(uint64_t no, const uint8_t *paths, uint64_t len);
void     strays_path_bring(const uint8_t *path, uint64_t len);  // opens it in the window of Strays, from outside the sandbox
// Files and pictures that were copied, for this folder: 1 = they come with STRAYS_EV_PASTE_IN, 0 = there are none.
uint32_t strays_paste_in(const uint8_t *dir, uint64_t len, uint32_t scripted);
// Files and pictures that were copied, for the terminal with this number: 1 = they come as paths with STRAYS_EV_PASTED, 0 = there is only text.
uint32_t strays_tty_paste(uint64_t no, uint32_t scripted);
void     strays_tty_copied(const uint8_t *paths, uint64_t len, uint32_t picture);  // for test runs: copies these files, or what the pictures in them show
void     strays_tty_answer(uint64_t no, uint32_t fine, const uint8_t *text, uint64_t len);  // to STRAYS_EV_ASKED
void     strays_tty_look(int32_t pid);  // asks where its shell is. STRAYS_EV_TTY_DIR comes only if it moved
void     strays_tty_end(int32_t pid);  // hangs up
void     strays_tty_close(int32_t fd);
void     strays_tty_words(const uint8_t *words, uint64_t len);  // the question before quitting while one is busy: title, info, quit, cancel
