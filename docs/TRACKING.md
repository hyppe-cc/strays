# Tracking

Status: `todo`, `doing`, `done`, `blocked`. A task is `done` only after its check has passed.

**Now: stage 5, the release.** The owner approved stage 4 on 2026-12-25. 2.0.0 is out on GitHub and Homebrew since 2026-12-26, and 2.0.1 with the reader since the same day; the App Store and the website are left, listed there. Stages 1 to 3 wait only
for the checks by hand listed below. Cleanup is in phase 2.

## Stage 0: prove the risky parts

| Task | Status | Notes |
|---|---|---|
| Project docs | done | |
| Native bridge compiles and links from Blood | done | `bridge/` |
| Signed, sandboxed app bundle | done | `tools/build-app.sh`, Apple Development certificate |
| Thumbnail on screen | done | |
| Video with sound | done | Sound confirmed by the owner |
| FSEvents event triggers a redraw | done | Also replays what happened while the app was closed |
| Floating panel | done | Native since task 29, see D-71 |
| Right-click | done | The owner's first 9 menus closed with nothing chosen, the last 4 worked. Switched to `popUpContextMenu` afterwards; try it again in stage 1 |
| One Allow on Home covers Desktop, Documents and `~/.claude` | done | Survives a relaunch and a rebuild. macOS asks once more for Desktop and for Documents at the next launch, see D-13 |

## Stage 1: live All Files

| Task | Requirement | Status | Left to check |
|---|---|---|---|
| File kinds and ignore rules | R-01, R-04 | done | |
| Index and deltas | R-02 | done | |
| Saved library | R-03, R-60 | done | |
| First listing and live updates | R-02, R-03 | done | |
| Sources in one folder per domain | | done | |
| Folder access and notices | R-06 | doing | Allow Home from the notice in the sandboxed build |
| Sidebar, search, sort | R-10, R-11, R-14 | doing | Sidebar over the real translucent window; hover |
| Thumbnail grid | R-12, R-61 | doing | Smoothness with a real trackpad; jumps across 30,000 files already work |
| Viewer | R-13 | done | |
| English and Spanish | R-15 | done | |
| Right-click menu, Quit, reopening from the Dock | R-24 | doing | Real clicks |

Cleanup joins the sidebar in phase 2.

## Stage 2: organize

| Task | Requirement | Status |
|---|---|---|
| `.strays` files | R-05 | done |
| Move and undo | R-20 | doing: the menu, and dropping on the sidebar, need real clicks |
| Guard | R-21 | doing: the confirmation window needs a real click |
| Pins | R-22 | doing: the folder picker needs a real click |
| Trash and delete | R-23 | done |
| Drag out and right-click menu | R-24 | doing: needs a real drag |

## Stage 3: live folders

| Task | Requirement | Status |
|---|---|---|
| Floating panel | R-30 | doing: the new panel, see task 29, needs a real look |
| Automatic actions | R-31 | doing: move is checked in the real app; open and copy only by tests |
| Runs with the window closed | R-32 | done |
| Open at login | R-33 | doing: in the app menu, needs a real click. The window also opens at login; it should start hidden |

## Stage 4: feel and taste

The owner's changes after using the app. In the order they are built:

| # | Task | Requirement | How | Status |
|---|---|---|---|---|
| 1 | Test with real clicks, drags and wheel | | Script steps that send real macOS events to our own window, and pictures that include native controls | done; the wheel and moving a window need the system pointer |
| 2 | No flicker at the end of a scroll | R-70 | Reproduce it in the live window first | done; the jumps that remain come from the owner's mouse |
| 3 | Translucent shell around the content too | R-71 | The sidebar material covers the whole window; the content is a rounded panel on it | done |
| 4 | Native bar: search, grid or list, size, sort | R-72, R-73 | AppKit controls over the canvas. Dragging the size slider no longer moves the window; Sort by is a menu; Play leaves the bar | done |
| 5 | List view | R-73 | Name, folder, date and size, with headers that sort | done |
| 6 | Tooltips stay inside the window | R-72 | | done |
| 7 | Sidebar: system, pinned, temporary, Trash | R-74, R-75 | No Live row. Temporary folders can be pinned or cleared, as in Arc | done |
| 8 | Trash | R-76 | Its own place at the bottom. macOS may ask for Full Disk Access | done, approved by the owner |
| 9 | One click opens | R-77 | Media opens in Strays, anything else in its default app | done |
| 10 | Good enough to replace Preview | R-78 | PDF pages and zoom, image zoom, "Open with Strays" from Finder, and a menu item that makes it the default | done, confirmed by the owner |
| 11 | Home, and own folders under Open folder | R-74, R-79 | Home is read when opened, see D-35 | done |
| 12 | Selecting, with a bar at the bottom | R-80, R-81 | A native Select button; by click, by rectangle and by key | done, not yet seen by the owner |
| 13 | New folder and Group | R-82 | A native question for the name | done, not yet seen by the owner |
| 14 | The viewer skips what it cannot show | R-83 | It walks its own list of files | done, not yet seen by the owner |
| 15 | The viewer inside the content panel; no slideshow, no full screen | R-84 | It takes the place of the grid | done, not yet seen by the owner |
| 16 | Preview window for files opened from Finder | R-85 | A second window with a state of its own | done, not yet seen by the owner |
| 17 | Nothing shifts while loading | R-86 | The file's own size comes with its small preview | done, not yet seen by the owner |
| 18 | The preview walks the whole folder, with previous and next buttons | R-87 | A worker finds the neighbours, see `library/look.blood` | done, approved by the owner |
| 19 | The `stray` command | R-88 | A script inside the app, linked by `tools/install-cli.sh` | done, approved by the owner |
| 20 | The welcome | R-89 | Core Animation in a sheet of its own over the whole screen, see `bridge/strays_intro.m` | done, not yet seen by the owner; the sound needs an ear |
| 21 | Movement over the whole app; the travelling picture gave way to a fade, see 24 | R-90, R-91 | The toolkit's springs, see `ui/motion.blood` and the table in DESIGN.md | done, not yet seen by the owner |
| 22 | Names always, and AirDrop on each file | R-92, R-93 | | done, not yet seen by the owner |
| 23 | The viewer as in 1.3 | R-94 | `ui/view_viewer.blood`; no filmstrip | done, not yet seen by the owner |
| 24 | The viewer fades in and out | R-90 | `State.opening` and `State.closing`, see `ui/motion.blood` | done, not yet seen by the owner |
| 25 | A nebula in the welcome | R-95 | Metal, see `bridge/strays_nebula.m` | done, not yet seen by the owner |
| 26 | Groups that fold, dragging and the name of the Mac in the sidebar | R-96, R-97, R-98, R-99 | `ui/side.blood`, `actions/errands.blood` | done, not yet seen by the owner |
| 27 | Arrows that never move, and the open folder in sight in a folded group | R-100, R-101 | `ui/view_viewer.blood`, `ui/side.blood` | done, not yet seen by the owner |
| 28 | The nebula is transparent and grows from the middle | R-95 | `bridge/strays_nebula.m`, `bridge/strays_intro.m` | done, approved by the owner |
| 29 | The live panel of 1.3, native | R-30, R-102 | `bridge/strays_shelf.m` | done, approved by the owner |
| 30 | Empty Trash, in the bar and the right-click menu of the Trash | R-103 | `actions/errands.blood`, `ui/view_select.blood`, `ui/menus.blood` | done, not yet seen by the owner |
| 31 | Spaces, in a row under the Trash | R-104, R-105 | `ui/spaces.blood`, `library/settings.blood`, `ui/view_main.blood` | done, not yet seen by the owner |
| 32 | Side buttons of the mouse | R-106 | `bridge/strays_bridge.m` | done with made-up events. Left to check: a real mouse, since drivers differ |
| 33 | Emoji picker, for spaces and groups | R-107 | `bridge/strays_emoji.m`, `tools/emoji.py` | done, not yet seen by the owner |
| 34 | Menu of the `+`, and the form for a new space | R-108 | `ui/view_space.blood`, `ui/spaces.blood` | done, not yet seen by the owner |
| 35 | Themes and their editor | R-109, R-110, R-111 | `ui/theme.blood`, `bridge/strays_theme.m` | done, not yet seen by the owner |
| 36 | Room between the icons of spaces; Control and a number from anywhere | R-104, R-106 | `ui/grid.blood`, `bridge/strays_bridge.m` | done, asked for by the owner |
| 37 | The sidebar slides between spaces | R-112 | `ui/view_main.blood`, `ui/spaces.blood` | done, asked for by the owner |
| 38 | Folders above the files, and going into them and back | R-113, R-114 | `ui/view_main.blood`, `ui/grid.blood`, `library/index.blood` | done, asked for by the owner |
| 39 | Show in Finder opens folders from the inside | R-115 | `main.blood`, `bridge/strays_bridge.m` | done, asked for by the owner |
| 40 | Create Space slides; New Space from the `+` slides whole | R-116 | `ui/spaces.blood` | done, asked for by the owner |
| 41 | Our own menus, also for Sort by | R-117 | `bridge/strays_menu.m`, `ui/menus.blood` | done, asked for by the owner |
| 42 | The Trash in the row of spaces, as a page before the first | R-118 | `ui/row.blood`, `ui/spaces.blood` | done, asked for by the owner |
| 43 | The name of the one on screen in the row, and the others make room | R-119 | `ui/row.blood` | done, asked for by the owner |
| 44 | One look for the whole app, and the skill that explains it | R-120 | `ui/style.blood`, `.claude/skills/strays-design` | done, asked for by the owner; the welcome, the live panel, the emoji picker and the theme editor keep theirs |
| 45 | Light spaces are light everywhere | R-121 | `ui/style.blood`, `strays_menu.m`, `strays_native.m` | done, asked for by the owner |
| 46 | Back and forward by what is under the pointer, and the path always at the bottom | R-106, R-122 | `ui/app.blood`, `ui/view_main.blood`, `strays_bridge.m` | done with made-up events, asked for by the owner. Left to check: a real mouse and trackpad |
| 47 | Name groups in their row, new ones too | R-123, R-99 | `ui/side.blood`, `ui/view_main.blood` | done, asked for by the owner |
| 48 | List every file, with projects flagged and what tools make left out | R-01, R-04, R-125 | `rules/`, `library/`, `shelf/shelf.blood` | done, asked for by the owner. The library is listed again once, as its file changed |
| 49 | Media Only for each space, in the bar, its menu and its form | R-124 | `library/index.blood`, `ui/app.blood`, `strays_native.m` | done, asked for by the owner |
| 50 | Name spaces in their row, and a clearer look while typing | R-126, R-123 | `ui/row.blood`, `ui/side.blood`, `ui/style.blood` | done, asked for by the owner |
| 51 | Folders with `.git`, `package.json` and the like are projects by themselves: their files show only inside them, with nothing to set up | R-127 | `rules/rules.blood`, `library/index.blood` | done, asked for by the owner |
| 52 | A project opens as a tree, as in VS Code | R-128 | `ui/tree.blood`, `ui/view_tree.blood` | done, asked for by the owner |
| 53 | Projects say Dev: first with a ribbon, now on the tab of the folder, with a pattern of dots on its back | R-129 | `ui/view_main.blood`, `bridge/` | done, asked for by the owner |
| 54 | Open a folder in the app its `.strays` file names, such as VS Code, and choose it from the menu | R-130 | `rules/strays_file.blood`, `ui/menus.blood`, `strays_bridge.m` | done, asked for by the owner |
| 55 | Folders in the sidebar unfold to the folders inside them | R-131 | `ui/side.blood`, `ui/view_main.blood`, `library/index.blood` | done, asked for by the owner |
| 56 | Folders drawn as folders, in the colour of what they hold | R-132, R-129 | `bridge/strays_folder.m`, `ui/view_main.blood` | done, asked for by the owner |
| 57 | A group opens in the main area | R-133 | `ui/app.blood`, `ui/spaces.blood` | done, asked for by the owner |
| 58 | Delete folders after a question, and drag them to the sidebar | R-134 | `ui/haul.blood`, `actions/errands.blood`, `strays_bridge.m` | done, asked for by the owner. Dragging with a real mouse is still to be tried |
| 59 | Fog in the welcome instead of the nebula | R-95 | `bridge/strays_fog.m`, `bridge/strays_intro.m` | done, asked for by the owner |
| 60 | A reader beside the files for everything that is not media, and the viewer only for media | R-135, R-136, R-77, R-83 | `ui/reader.blood`, `ui/view_reader.blood`, `library/sheet.blood`, `bridge/strays_reader.m` | done, asked for by the owner. Not yet seen by them; a trackpad, selecting and copying, links and iCloud are still to be tried by hand |

## Stage 5: release

| Task | Requirement | Status |
|---|---|---|
| Agent skill | R-45 | done: `skills/strays-cleanup`, rewritten for 2.0 |
| Icon, bundle and release scripts | R-50, R-51 | doing: `tools/release.sh check` and `direct` work; `store` waits for its certificates |
| Settings and access of 1.3 | R-51 | doing: covered by a test; the bookmarks need a Mac that had 1.3 |
| Store texts and privacy policy | R-50 | doing: drafts in `store/`, for the owner to review |
| Developer ID certificate and notary password, for the direct download | R-50 | done 2026-12-26: a new certificate, until 2028-01-25, and the password is saved as `strays-notary` |
| Apple Distribution and installer certificates, profile and API key, for the App Store | R-50 | blocked: not in the keychain |
| Confirm the App Store accepts dropping Intel in an update | R-51 | open: Apple engineers say on the forums that it wants universal apps. `UPLOAD=1` asks App Store Connect itself |
| Try the Intel half on an Intel Mac or with Rosetta | R-51 | todo, only if the App Store demands it |
| New screenshots for the store and the website | R-50 | todo |
| Publish: GitHub release and cask | R-50 | done 2026-12-26: 2.0.0, build 6, from `cf3a6d3`, Apple silicon only |
| Publish: 2.0.1 with the reader | R-135, R-136 | done 2026-12-26: build 7, from `42fc1fd`, on GitHub and Homebrew, Apple silicon only |
| Publish: website, App Store | R-50 | todo, with the owner's word. The website still describes 1.3 |

## Phase 2: cleanup

Postponed by the owner until after 2.0, see D-25. Nothing here is started.

| Task | Requirement | Status |
|---|---|---|
| AI app data | R-40, R-41, R-44 | todo |
| AI-generated media | R-42 | todo |
| Large, old, duplicates | R-43 | todo |

## Bugs and follow-ups

| Found | Bug | Fixed |
|---|---|---|
| 2026-12-25, by the owner | Some videos played with sound but showed only a file icon: their size was read only while they loaded, and one that was ready sooner stayed at zero | 2026-12-25 |
| 2026-12-25 | No large preview for videos whose pixels are not square: Quick Look refuses them above their own size, so it now tries again smaller | 2026-12-25 |
| 2026-12-25 | Closing or unpinning a folder could crash the app: previews were asked for files that had just left the library | 2026-12-25 |
| 2026-12-25 | An `.avi` with a codec macOS lacks plays with no picture and does not say why | open |
| 2026-12-25 | The length of an `.ogg` read 0:00 one second after it opened | open, not looked into |
| 2026-12-25, by the owner | Dragging the size slider moved the window. The first two fixes failed with a real pointer; the third passed | 2026-12-25 |
| 2026-12-25, by the owner | Folders in the Trash could not be deleted, and the message spoke of moving: deleting only knew single files | 2026-12-25, tried on a temporary Trash |
| 2026-12-26 | A click in another app while one of the new menus was open crashed the app: the menu let go of itself halfway through closing. Never released | 2026-12-26, 3 of 3 before and 0 of 3 after |
| 2026-12-26 | A test copy crashed once on 2026-12-25, a second after it opened, while macOS drew a shadow | open, cause unknown, not seen again |
| 2026-12-26, by the owner | With a submenu open, the menu it came from did not follow the pointer until it rested | 2026-12-26, tried with made-up movements: 3 of 6 failed before, none after |
