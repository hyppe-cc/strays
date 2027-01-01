# Architecture

Index, rules, actions and interface are Blood. A small Objective-C bridge covers the macOS features
that Blood's `ui` package does not offer.

## How a change reaches the screen

```
macOS FSEvents -> bridge queue -> wake fd -> library/live.blood -> index delta -> only the affected view redraws
```

1. **Open:** `library/store.blood` loads the saved library and the window paints it.
2. **Catch up:** FSEvents replays changes since the saved event ID.
3. **Live:** each file event updates that one file in the index.
4. **First run:** folders are listed once in the background, Downloads and Desktop first, filling the grid as it goes.
5. **Dropped events:** only the affected folder is listed again, in the background.

## Folders

One folder per domain, tests beside the code they cover. Every file shares the `strays` namespace, so
moving a file between folders changes no code. A new domain gets its own folder.

| Folder | File | Holds |
|---|---|---|
| (root) | `main.blood` | Entry point: workers, window loop, system requests |
| `rules/` | `kinds.blood` | File types |
| | `rules.blood` | What is left out, what lies in a project, and how folders are listed |
| | `strays_file.blood` | Reading `.strays` files, and changing the line of the app |
| `library/` | `index.blood` | Library in memory: changes, filters, order, and the folders above the files |
| | `store.blood` | Saving it with the last event ID, which folders lie in a project, and the app of each |
| | `live.blood` | Events to changes, first listing, recovery |
| | `sheet.blood` | What the reader shows of a text file: its first part, and where each colour goes |
| | `look.blood` | What the preview walks through for the files and folders someone opened |
| | `settings.blood` | Spaces with their Media Only, pinned folders and guards, saved as `settings.json` |
| `actions/` | `errands.blood` | Move, copy, group in a new folder, a new file, Trash, delete, undo, and naming an app in `.strays` |
| `host/` | `plugin.blood` | What a `plugin.json` says, and which of two with the same name counts |
| | `link.blood`, `api.blood` | The line to a plugin that is a program; what it can ask and what it is told |
| | `roster.blood` | Which plugins may run: what people agreed to, turned on and put in order |
| | `page.blood`, `changes.blood` | What a page can hold; what changed in a project, carried from the plugin that knows to the one that asks |
| | `session.blood`, `tty.blood` | A plugin in a terminal; carrying bytes to and from terminals and programs |
| `plugins/` | `kit/`, `terminal/`, `claude/`, `code/`, `source/`, `env/` | **Not part of Strays:** the plugins that come with it, in a workspace of their own, see below |
| `helper/` | `strays_terminal.{h,m}`, `Info.plist` | The helper outside the sandbox: starts shells and plugins, fetches plugins, and listens for `stray`. A program of its own, only in the download |
| `shelf/` | `shelf.blood` | Live folders: what counts as an arrival, automatic actions, and what the panel says |
| `ui/` | `app.blood` | State, messages and what each one does |
| | `tree.blood`, `view_tree.blood` | A project as a tree: its rows, what is unfolded, the arrow keys; drawing it |
| | `view_main.blood`, `view_viewer.blood`, `view_select.blood` | Main window; viewer; what shows while selecting |
| | `panels.blood`, `view_panel.blood` | The panels around the files: where each lies, their tabs, which is in front, sizes; drawing them |
| | `drag.blood` | Dragging gaps, the corner and tabs: what is held, and what letting go would do |
| | `reader.blood`, `view_reader.blood` | Preview, a tab of a panel: what opens and closes it; drawing it |
| | `pane.blood` | The terminals in the panels: sessions, keys, paste and links |
| | `runs.blood` | What plugins keep open as rows of the sidebar: names, pins, and what a press does |
| | `pages.blood`, `view_page.blood` | Pages of plugins: who opens a file, tabs, thin files; drawing them |
| | `edits.blood` | Writing in code: what is not saved, telling the plugin, saving, and the questions before something typed could go |
| | `actions.blood` | Actions in the sidebar: one list for its menu, the pin and plugins; new files |
| | `paths.blood` | Paths in what a terminal says: what was pressed, where it can lie, and showing it |
| | `compose.blood` | What can be done on a page with a list, the text over it, and asking the plugin to do it |
| | `fields.blood`, `view_fields.blood` | Pages of names and values: the form, what is typed, and asking the plugin to save; drawing them |
| | `views.blood` | The switch over the files, what plugins show in their place or put in the bar, and the options people chose |
| | `sidebar.blood` | Whether the sidebar stays or floats, and when a floating one comes and goes |
| | `settings.blood`, `view_settings.blood` | The Settings window: the sidebar, and adding, reviewing, order, switches and options of plugins; drawing it |
| | `peek.blood` | The preview window: its size, its files, and following them |
| | `style.blood` | Every size of text, ground, corner and highlight. Views take them from here |
| | `motion.blood` | How long things move, and how the viewer comes and goes |
| | `side.blood` | The sidebar: one list of rows, whatever they are, their groups, and where a dragged one lands |
| | `haul.blood` | Whole folders: which may go, what is dropped on the sidebar, a folder, the files or the code, and how the sidebar follows them |
| | `spaces.blood` | Spaces: the one on screen, the ones put away, and what looks at all of them |
| | `plate.blood` | The grounds that lie on the shell, and what stands in for them where the bridge cannot paint them |
| | `faces.blood` | The emoji of spaces and groups, as pictures that keep their colours on the shell |
| | `theme.blood`, `view_space.blood` | Themes: saving, inheriting, and what ink reads on them; the form for a new space |
| | `welcome.blood` | What the welcome says and decides |
| | `menus.blood` | What is in each menu |
| | `row.blood` | The row with the Trash, the spaces and the `+`: where each lies, and drawing it |
| | `grid.blood`, `pics.blood` | Layout arithmetic; preview cache |
| | `strings.blood` | English and Spanish text |
| `bridge/` | `bridge.blood`, `strays_bridge.{h,m}` | Native bridge |
| | `strays_native.m` | Native views over the canvas: the bar and the PDF view |
| | `strays_reader.m` | The text and Markdown of the reader, in AppKit |
| | `strays_code.m` | Code on a page, in AppKit: line numbers, colours, grounds for what changed, the map, search, and what people type, with undo |
| | `strays_intro.m` | The welcome, in Core Animation |
| | `strays_fog.m` | The fog behind the welcome, in Metal |
| | `strays_shelf.m` | The live panel, in AppKit |
| | `strays_emoji.m`, `strays_emoji_data.h` | The emoji picker; every emoji with its words, made by `tools/emoji.py` |
| | `strays_menu.m` | Every menu of the app, in AppKit; what is chosen comes back as an event with the number of the menu |
| | `strays_theme.m` | The colours on the shell, the light and shade along its edge, the editor for the colours, and the cards of the form |
| | `strays_plate.m` | A shader for the canvas: the grounds of panels, viewer and floating sidebar, with their shadows and the corners of macOS |
| | `strays_folder.m` | The folders above the files, painted once as pictures: backs, papers and fronts |
| | `strays_tty.m` | The line to the helper, reading and writing terminals, and the question before quitting |
| | `strays_inside.h` | What the bridge's own files share |
| `assets/` | `intro-choir.m4a`, `CREDITS.md` | The sound of the welcome, CC0; credits, also for the emoji data |
| | `fonts/` | The letters of the terminal, in four faces, with their licence. Only in the download |
| `dev/` | `script.blood`, `bench.blood` | Development only: scripted runs, benchmark |
| | `strays_dev.{h,m}` | Real macOS clicks and keys for our own window, and pictures of it |
| `tools/` | `build-app.sh`, `release.sh` | The development app; what people get, see below |
| | `build-plugins.sh` | Builds what is in `plugins/`, for both of them |
| | `emoji.py` | Makes the data of the emoji picker from a version of Unicode |
| | `strays.rb.in`, `release.env.example` | The Homebrew cask; names of certificates |
| `.claude/skills/` | `strays-design/SKILL.md` | For whoever changes how Strays looks |
| `skills/` | `strays-cleanup/SKILL.md` | For coding agents: writes `.strays` files |
| `store/` | `listing.md`, `privacy-policy.md` | Texts for the App Store |

Planned: `cleanup/` in phase 2.

## What is released

`tools/release.sh` builds from a copy of the last commit, where it sets `DEV` in `dev/script.blood` to false and defines `STRAYS_RELEASE`.
The helper is built by `tools/build-app.sh` and signed before the app; `store` leaves it out and stops if it finds it.
So the program people get has no scripts, no made-up mouse events and no `STRAYS_` switches, and the script stops if it finds any.

The source goes to `main` of `hyppe-cc/strays`: admins may push it directly, everyone else and GitHub apps need a pull request. Make the tag `v…` last,
on the commit that is on `main`, because it cannot be moved afterwards. The cask is still pushed straight to `hyppe-cc/homebrew-tap`. See D-192.
See D-193 for where the history before 2026-12-28 is.

## Coming from 1.3

1.3 has the same bundle ID, so 2.0 opens in its container. On the first launch, while there is no `settings.json`, it reads the pinned
folders, their guards and the live folders of 1.3, and once its bookmarks, so nobody is asked again for access. It changes nothing of 1.3.

## What counts as an arrival

A file event for a path the library did not have. Not: files found by listing or re-reading a folder,
renames inside one folder, anything Strays moved itself, and whatever happened while the app was closed.

## Workers

Four, so none waits for another: one lists folders, one handles live changes and saving, one moves
files, and one reads for the reader, where only the last file asked for counts. Quit waits for the file being moved, so another disk never keeps half a copy.

## Terminals

```
Strays (sandboxed)                          StraysTerminal.xpc (not sandboxed, one for each running app)
 host/, ui/pane.blood     --- open, end -->  forkpty, the login shell of the person, in that folder
          ^    letters and output  <=======  the descriptor of the terminal, handed over once
          `--- ended, moved, the texts of plugin.json files ---'
```

- The loop watches each descriptor, as it does the queue of the bridge. A turn reads at most 256 KB of each, so who writes without end does not stop the window.
  Sessions out of sight are read too, but only those on screen are drawn.
- When a shell said something and waits for a command, Strays asks the helper to look where it is (`tty_look`). The helper answers only
  when that changed, and `State.tty_moved` tells the plugin. What follows is up to that, see below.
- `State.tend_pane` runs once each turn: size, colours, cursor, the pins, and telling plugins when the context changed.
- Whether something runs in a shell is looked at a quarter of a second after it last said something. Nothing asks while all is quiet.
- A descriptor is closed one turn after the window stopped watching it (`Pane.spent`). Its number could come back for another file at once.
- When a tab closes the helper lets go of the terminal at once. A program cannot end, not even killed, while what it said last waits for a reader.
- Each side only talks to a program signed by the same team. When Strays goes away, however it does, the helper ends what it started.
- Without the helper in the bundle `State.plugins` stays empty, and with it every menu, button and key for terminals. Preview stays.

## Plugins

```
 Strays, namespace `strays`                      plugins/, each a package of its own
  host/api.blood   <-- one line, one message -->  a program in any language
  ui/ draws and decides                           knows only docs/PLUGINS.md
```

- `plugins/` has a `workspace.blood`, so nothing in it is compiled into Strays and nothing in it can name anything of Strays. It is checked and built
  from inside: `cd plugins && blood check`. `tools/build-plugins.sh` puts each into the helper, under `Resources/plugins/`.
- The helper starts a program (`startPlugin`) with a socket for its input and output, and hands over the other end, as it does with terminals. The program lies in the
  folder of its plugin, links followed. It has a short `PATH` of its own, not the settings of a shell, whose words would mix with the messages.
- `State.called` takes one line and answers in one. It starts and reads nothing, so `host/api_tests.blood` tries all of it without a process.
- `cd`, as an example: `tty_moved` tells `terminal.moved`, the plugin answers `navigate.open` with the page to bring, and `State.go_along` moves both.
- `Link.asked` is when people last did something that a plugin was told of. What would move people is refused later than 3 seconds after that.
- **A click on a file:** `State.openers` puts those that can open it in order, and `ask_open` asks one after the other with `file.open`. Each has 0.4 s. The last one is Preview.
- **Thin files:** `State.thin()` is the one place that decides it, and `State.side_w()` says how much room the sidebar takes. Nothing else may use `SIDE_W` to lay out the window.
- **What changed:** `changes.set` goes to `State.changes`, which colours the tree. `changes.of` becomes a `Relay`, waits for the answer to `changes.before`, and goes back to who asked.
- `State.tend_disk` gathers what FSEvents says for half a second, and turns `HEAD`, `index` and `refs` of `.git` into one `repo.changed`.
- **Who may run:** the helper sends the text of each `plugin.json` with a fingerprint of all files of its folder. `State.sort_plugins` keeps in `State.plugins` only ours, and those
  with a yes for that fingerprint which are turned on, so nothing else can be reached from anywhere. The helper compares again right before it starts one.
- **Adding:** the helper copies or clones into `waiting/` beside `plugins/`, and answers with the text, fingerprint and commit. After a yes it moves the folder in place if the fingerprint is still the same, and else deletes it.
- **`stray` in a terminal:** the helper makes a socket when the first terminal opens, and gives each terminal a key (`STRAYS_SOCKET`, `STRAYS_KEY`). It finds the terminal by the key,
  and Strays decides in `State.terminal_asked`. `Resources/bin` holds only that command, and is the last folder in the `PATH` of the terminal.

## Panels

`State.lay` gives the rectangles of the files and both panels for the window as it is, also while they glide. Drawing, clicks, native views and
the bar all take them from there. `State.would` says what letting go of something would do now. `draw_lit` shows it and `State.drop` does it.

- The gaps, the corner and the tabs take the press themselves (`hold_input`), and the pointer stays theirs until it is let go. What is held must stay
  in the tree meanwhile, so a dragged tab keeps its dimmed place.
- The bridge has the places where files may be dragged from (`strays_drag_places`) and decides at the press.
- Nothing may be laid around the viewer: while it fades out, a container around it would keep the clicks.
- A terminal gets its new size once the hand rests, so programs do not draw at every step.

## Two windows, two states

`State.peek` holds the state of the preview window while there is one. It is a `State` like the main one, with `alone` set
and only its own files in the library, so the viewer draws both. Its messages arrive wrapped in `Peeked`, and its
requests join the main ones. Undo lives in the main state. There is one player and one PDF view; the preview has them first, and meanwhile the reader shows the first page as a picture.

`main_on` says whether the main window was ever wanted. Until then nothing is listed, watched or saved.

## Opening from Finder or the terminal

`tools/stray` is copied into the app and turns its paths into one `open -a` call, so Finder and the command arrive the same way,
as an `Opened` event. A worker finds the files (`Job.Look`); a file whose folder takes more than 250 ms shows first and its neighbours join it.
With `in-app` among the paths the main window opens instead (`State.bring`).

## Bridge

Thumbnails, video and audio playback, FSEvents with event IDs, AirDrop, open, Trash with its return
path, moves that never overwrite, menus, dragging out and dropping on sidebar folders, confirmations, and the folder picker with security-scoped bookmarks. The bridge
holds no product rules: it reports what happened, and Blood decides.

## Limits to respect

- `ui` holds at most 256 images. Thumbnails use a least-recently-used cache over the visible rows, and the smallest tile is about 120 pt.
- `ui` delivers only left clicks, so right-clicks come from the bridge.
- A native view over the canvas gets the mouse and the keys before `ui` does, so the bridge must hand back what it does not want.
- After anything leaves the library, `shown` must be refreshed before it is read again in the same pass of the loop.
- `ui` gives the keyboard on request only to buttons and fields that nothing covers. Each terminal has a small one in its corner for that. It is larger than the rim of the panel, which would cut it off.
- `ui` makes accents only while it is told where the next letter goes, and its own fields forget that, so `main.blood` says it every turn.
- Meanwhile it holds 16 letters for each turn of the loop and drops more. No hand is that fast; test scripts type with a pause.
- Inside the sandbox, the home folder must be read from the user database, not from `HOME`.
