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
| `actions/` | `errands.blood` | Move, group in a new folder, Trash, delete, undo, and naming an app in `.strays` |
| `shelf/` | `shelf.blood` | Live folders: what counts as an arrival, automatic actions, and what the panel says |
| `ui/` | `app.blood` | State, messages and what each one does |
| | `tree.blood`, `view_tree.blood` | A project as a tree: its rows, what is unfolded, the arrow keys; drawing it |
| | `view_main.blood`, `view_viewer.blood`, `view_select.blood` | Main window; viewer; what shows while selecting |
| | `reader.blood`, `view_reader.blood` | The reader beside the files: what opens and closes it, where it lies; drawing it |
| | `peek.blood` | The preview window: its size, its files, and following them |
| | `style.blood` | Every size of text, ground, corner and highlight. Views take them from here |
| | `motion.blood` | How long things move, and how the viewer comes and goes |
| | `side.blood` | The sidebar: groups, their order, and where a dragged folder lands |
| | `haul.blood` | Whole folders: which may go, what is dropped on the sidebar, and how the sidebar follows them |
| | `spaces.blood` | Spaces: the one on screen, the ones put away, and what looks at all of them |
| | `theme.blood`, `view_space.blood` | Themes: saving, inheriting, and what ink reads on them; the form for a new space |
| | `welcome.blood` | What the welcome says and decides |
| | `menus.blood` | What is in each menu |
| | `row.blood` | The row with the Trash, the spaces and the `+`: where each lies, and drawing it |
| | `grid.blood`, `pics.blood` | Layout arithmetic; preview cache |
| | `strings.blood` | English and Spanish text |
| `bridge/` | `bridge.blood`, `strays_bridge.{h,m}` | Native bridge |
| | `strays_native.m` | Native views over the canvas: the bar and the PDF view |
| | `strays_reader.m` | The text and Markdown of the reader, in AppKit |
| | `strays_intro.m` | The welcome, in Core Animation |
| | `strays_fog.m` | The fog behind the welcome, in Metal |
| | `strays_shelf.m` | The live panel, in AppKit |
| | `strays_emoji.m`, `strays_emoji_data.h` | The emoji picker; every emoji with its words, made by `tools/emoji.py` |
| | `strays_menu.m` | Every menu of the app, in AppKit; what is chosen comes back as an event with the number of the menu |
| | `strays_theme.m` | The colours on the shell, the editor for them, and the cards of the form |
| | `strays_folder.m` | The folders above the files, painted once as pictures: backs, papers and fronts |
| | `strays_inside.h` | What the bridge's own files share |
| `assets/` | `intro-choir.m4a`, `CREDITS.md` | The sound of the welcome, CC0; credits, also for the emoji data |
| `dev/` | `script.blood`, `bench.blood` | Development only: scripted runs, benchmark |
| | `strays_dev.{h,m}` | Real macOS clicks and keys for our own window, and pictures of it |
| `tools/` | `build-app.sh`, `release.sh` | The development app; what people get, see below |
| | `emoji.py` | Makes the data of the emoji picker from a version of Unicode |
| | `strays.rb.in`, `release.env.example` | The Homebrew cask; names of certificates |
| `.claude/skills/` | `strays-design/SKILL.md` | For whoever changes how Strays looks |
| `skills/` | `strays-cleanup/SKILL.md` | For coding agents: writes `.strays` files |
| `store/` | `listing.md`, `privacy-policy.md` | Texts for the App Store |

Planned: `cleanup/` in phase 2.

## What is released

`tools/release.sh` builds from a copy of the last commit, where it sets `DEV` in `dev/script.blood` to false and defines `STRAYS_RELEASE`.
So the program people get has no scripts, no made-up mouse events and no `STRAYS_` switches, and the script stops if it finds any.

## Coming from 1.3

1.3 has the same bundle ID, so 2.0 opens in its container. On the first launch, while there is no `settings.json`, it reads the pinned
folders, their guards and the live folders of 1.3, and once its bookmarks, so nobody is asked again for access. It changes nothing of 1.3.

## What counts as an arrival

A file event for a path the library did not have. Not: files found by listing or re-reading a folder,
renames inside one folder, anything Strays moved itself, and whatever happened while the app was closed.

## Workers

Four, so none waits for another: one lists folders, one handles live changes and saving, one moves
files, and one reads for the reader, where only the last file asked for counts. Quit waits for the file being moved, so another disk never keeps half a copy.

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
- Inside the sandbox, the home folder must be read from the user database, not from `HOME`.
