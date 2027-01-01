# Tracking

Status: `todo`, `doing`, `done`, `blocked`. A task is `done` only after its check has passed.

**Now: stage 5, the release.** The owner approved stage 4 on 2026-12-25. 2.0.0 is out on GitHub and Homebrew since 2026-12-26, 2.0.1 with the reader since the same day, and 2.1.0 with the plugins, 2.1.1 with more terminals and 2.1.2 with better borders since 2026-12-28, 2.2.0 with commits and the map since 2026-12-29, and 2.3.0 with editing, Actions and drag and drop and 2.4.0 with paths in terminals since 2027-01-01; the App Store and the website are left, listed there. Stages 1 to 3 wait only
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
| Drag out and right-click menu | R-24 | doing: real drags reach another app, also sandboxed. Chrome and Transporter themselves are still to be tried |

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
| 61 | Plugins, and first a terminal beside the files with Claude in it | R-137 to R-140, R-50 | `host/`, `helper/`, `ui/pane.blood`, `ui/view_panel.blood`, `bridge/strays_tty.m` | done, asked for by the owner. Not yet seen by them, not in a release; what is left to try by hand is in `TESTING.md` |
| 62 | Panels: files, a right and a bottom one with tabs, dragged by gaps, corner and tabs | R-141, R-142, R-135, R-137 | `ui/panels.blood`, `ui/drag.blood`, `ui/view_panel.blood`, `strays_native.m` | done, asked for by the owner. How it feels with a real mouse and trackpad is still to be tried; the distances are at the top of `ui/drag.blood` |
| 63 | Strays goes along with `cd` in a terminal | R-143 | `ui/pane.blood`, `host/tty.blood`, `helper/strays_terminal.m` | done, asked for by the owner. Tried with zsh |
| 64 | Plugins outside Strays, with an API: context and going to folders. Terminal and Claude are the first | R-144, R-138, R-143 | `host/`, `plugins/`, `helper/strays_terminal.m`, `tools/build-plugins.sh` | done, asked for by the owner. Programs of others start since task 69 |
| 65 | Open terminals as rows in the sidebar, and rows of plugins | R-145, R-139 | `ui/runs.blood`, `ui/side.blood`, `ui/view_main.blood` | done, asked for by the owner. Not yet seen by them |
| 66 | Pages of plugins with a tab for each file, and the files as a thin tree beside a large one | R-146, R-147 | `ui/pages.blood`, `ui/view_page.blood`, `ui/panels.blood` | done, asked for by the owner. Not yet seen by them |
| 67 | Code: a plugin that shows code over Preview in projects | R-148 | `plugins/code/`, `bridge/strays_code.m` | done, asked for by the owner. Not yet seen by them |
| 68 | Source Control: a plugin that shows what changed, and colours it in Code | R-149 | `plugins/source/`, `host/changes.blood` | done, asked for by the owner. Not yet seen by them. It does not find renames; LFS and `autocrlf` are not tried |
| 69 | A settings window with the plugins: on and off, order, what each may do, adding from a folder or Git | R-150, R-151 | `ui/settings.blood`, `ui/view_settings.blood`, `host/roster.blood`, `helper/strays_terminal.m` | done, asked for by the owner. Not yet seen by them; adding from a real Git server is left to try |
| 70 | The API from a terminal: `stray go`, `stray open`, `stray context` | R-152 | `tools/stray`, `helper/strays_terminal.m`, `host/api.blood` | done, from the plan the owner approved. Not yet seen by them |
| 71 | A sidebar that stays or floats, Source Control in the switch over narrow files, code view at once, options of plugins, and the bar for plugins | R-153 to R-157, R-146 | `ui/sidebar.blood`, `ui/views.blood`, `ui/view_main.blood`, `strays_native.m`, `host/api.blood` | done, asked for by the owner. Not yet seen by them; the edge with a real pointer, and a file dragged to it, are still to be tried |
| 72 | One list for the whole sidebar, and groups that people make by dropping a row on another, for folders, terminals and rows of plugins | R-158, R-145, R-98, R-123 | `ui/side.blood`, `ui/runs.blood`, `ui/view_main.blood`, `ui/menus.blood`, `library/settings.blood` | done, asked for by the owner. Not yet seen by them |
| 73 | A floating sidebar as a card, with its button beside the window buttons | R-153 | `ui/sidebar.blood`, `ui/view_main.blood`, `ui/theme.blood` | done, asked for by the owner. Not yet seen by them |
| 74 | Markdown opens in Code, with a button Preview | R-161, R-148 | `plugins/code/`, `ui/pages.blood`, `ui/view_page.blood`, `bridge/strays_code.m` | done, asked for by the owner. Not yet seen by them; a panel over 760 points and a light theme are still to be looked at |
| 75 | The numbers of code beside the scroll area, not over it | R-160 | `bridge/strays_code.m` | done, asked for by the owner. Not yet seen by them; the wheel over the numbers and the search are left to try |
| 76 | Files dragged to apps that ask for a link, as Transporter does, and out of Source Control | R-24 | `bridge/strays_bridge.m`, `ui/pages.blood`, `main.blood` | done, asked for by the owner. Not yet seen by them |
| 77 | Changed files as they will be sent, without the old lines | R-148 | `plugins/code/shown.blood`, `plugins/source/main.blood`, `bridge/strays_code.m` | done, asked for by the owner. Not yet seen by them |
| 78 | From folders to code and back without flicker | R-90 | `ui/panels.blood`, `ui/tree.blood`, `ui/view_panel.blood`, `main.blood`, `bridge/strays_native.m` | done, asked for by the owner. Not yet seen by them. The first visit to a project still has one frame before its files are read |
| 79 | The media viewer zooms in and out of the tile | R-90 | `ui/motion.blood`, `ui/view_viewer.blood` | done, asked for by the owner. Not yet seen by them; a video that plays and the list are left to look at |
| 80 | Groups stay when an older copy of Strays opens the settings | R-162 | `library/settings.blood` | done, reported by the owner. Not yet seen by them. What was lost before has to be put back by hand |
| 81 | Environment: a plugin that edits `.env` files with inputs, and pages with fields for any plugin | R-163 | `plugins/env/`, `ui/fields.blood`, `ui/view_fields.blood`, `host/page.blood` | done, asked for by the owner. Not yet seen by them |
| 82 | More terminals with the `+`, each with a number and a side of its own | R-164, R-139 | `ui/pane.blood`, `ui/panels.blood`, `ui/runs.blood`, `ui/menus.blood` | done, asked for by the owner. Not yet seen by them |
| 83 | Open Scratch Folder for Claude, and actions of plugins | R-165 | `plugins/claude/`, `host/plugin.blood`, `host/api.blood`, `helper/strays_terminal.m` | done, asked for by the owner. Not yet seen by them; the folder was found for a real session, and opening it from the menu in the sandboxed app is left to try |
| 84 | Terminals only in their space, and a dot on the spaces where something is at work | R-166, R-145 | `ui/runs.blood`, `ui/row.blood`, `ui/spaces.blood`, `ui/pane.blood`, `host/tty.blood`, `host/session.blood` | done, asked for by the owner. Not yet seen by them |
| 85 | Corners as on the Mac, shadows and inset shadows for the shell | R-167 | `bridge/strays_plate.m`, `bridge/strays_theme.m`, `ui/plate.blood` | done, asked for by the owner. Seen in pictures with a light and a dark theme; not over a whole screen, and not yet seen by them |
| 86 | The switch of the bar and the emoji picker on macOS 27, and a bar that is less plain | R-168 | `bridge/strays_native.m`, `bridge/strays_emoji.m` | done, reported by the owner. Tried with made-up presses and keys, not yet by them |
| 87 | Emoji and labels on the shell in their right colours | R-169 | `ui/faces.blood`, `ui/plate.blood`, `bridge/strays_theme.m`, `bridge/strays_plate.m` | done, reported by the owner. Seen in pictures, light and dark, not yet by them |
| 88 | Changes in Source Control: message, commit, amend, undo, stage, revert, delete | R-170, R-171, R-149 | `plugins/source/act.blood`, `ui/compose.blood`, `ui/view_page.blood`, `host/page.blood` | done, asked for by the owner with a picture of VS Code. Tried in temporary repositories, not yet by them. Signing with a passphrase, LFS and submodules are not tried |
| 89 | A map of the file beside the code | R-172 | `bridge/strays_code.m`, `plugins/code/` | done, asked for by the owner with a picture of VS Code. Seen in pictures, dark and light, not yet by them |
| 90 | The folder people are in stays in sight under a folded group or folder, also one level further in | R-101, R-131 | `ui/side.blood`, `ui/view_main.blood` | done, asked for by the owner. Not yet seen by them, in 2.3.0 |
| 91 | Folders inside folders of the sidebar unfold too | R-131, R-101 | `ui/side.blood`, `ui/view_main.blood`, `library/index.blood`, `library/settings.blood` | done, asked for by the owner. Not yet seen by them, in 2.3.0 |
| 92 | Source Control without ignored files, and with small headings | R-179 | `plugins/source/` | done, asked for by the owner. Not yet seen by them, in 2.3.0 |
| 93 | Labels beside their button and never over others | R-90 | `ui/view_main.blood`, `ui/view_viewer.blood`, `ui/view_page.blood` | done, asked for by the owner. Not yet seen by them, in 2.3.0 |
| 94 | A click replaces the open file, Shift-click opens one more, and tabs scroll | R-173, R-174 | `ui/pages.blood`, `ui/panels.blood`, `ui/view_panel.blood` | done, asked for by the owner. Not yet seen by them, in 2.3.0. Left: the wheel with a real trackpad |
| 95 | Actions in the sidebar, with a pin, and the same for plugins | R-175, R-177 | `ui/actions.blood`, `host/api.blood`, `host/plugin.blood` | done, asked for by the owner. Not yet seen by them, in 2.3.0 |
| 96 | New files and folders, and files dropped on folders, the tree, the files and the code | R-176 | `actions/errands.blood`, `ui/haul.blood`, `bridge/strays_bridge.m` | done, asked for by the owner. Not yet seen by them, in 2.3.0. Left: a drag from Finder by hand, tried only with made-up ones |
| 97 | Writing in the code | R-178 | `bridge/strays_code.m`, `ui/edits.blood`, `plugins/code/` | done, asked for by the owner. Not yet seen by them, in 2.3.0. Left: accents of two keys, and a file near 2 MB |
| 98 | Terminals in the sidebar by their folder only | R-131 | `ui/runs.blood`, `ui/view_main.blood` | done, asked for by the owner. Not yet seen by them, in 2.3.0 |
| 99 | Pictures and files pasted in a terminal | R-180 | `bridge/strays_tty.m`, `helper/strays_terminal.m`, `ui/pane.blood` | done, asked for by the owner. Not yet seen by them, in 2.3.0 |
| 100 | Headings of Source Control on one level | R-179 | `plugins/source/main.blood` | done, asked for by the owner. Not yet seen by them, in 2.4.0 |
| 101 | Pictures and files pasted in a folder | R-181 | `bridge/strays_tty.m`, `actions/errands.blood`, `ui/actions.blood` | done, asked for by the owner. Not yet seen by them, in 2.4.0 |
| 102 | Actions that read as buttons: Open Terminal, Open Claude | R-175 | `host/plugin.blood`, `ui/actions.blood`, `plugins/` | done, asked for by the owner. Not yet seen by them, in 2.4.0 |
| 103 | Hidden files in a search | R-182 | `library/index.blood`, `library/live.blood`, `ui/tree.blood` | done, asked for by the owner. Not yet seen by them, in 2.4.0 |
| 104 | Paths in terminals open with Control-click or a double press | R-183 | `ui/paths.blood`, `helper/`, `bridge/` | done, asked for by the owner. Not yet seen by them, in 2.4.0 |
| 105 | A filled window keeps its size when dragged | R-184 | `bridge/strays_bridge.m` | done, asked for by the owner. They saw it work with a real pointer. In 2.4.0 |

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
| Publish: source code | R-50 | done 2026-12-26: the code of 2.0.0 is on GitHub, without `ref/`, see D-124. MIT license, see D-131 |
| Publish: source code with the plugins | R-50 | done 2026-12-28: panels, terminals, the API and `plugins/` are on `main` in `hyppe-cc/strays`, without `ref/`, see D-124 |
| Publish: 2.1.0 with panels, terminals and plugins | R-50, R-163 | done 2026-12-28: build 8, from `d3139f7`, on GitHub and Homebrew, Apple silicon only. The README there has the plugins |
| Publish: 2.1.1 with more terminals and the scratch folder of Claude | R-50, R-164, R-165 | done 2026-12-28: build 9, from `46a5b75`, on GitHub and Homebrew, Apple silicon only |
| Publish: 2.1.2 with the borders, the bar and the emoji | R-50, R-167 to R-169 | done 2026-12-28: build 10, from `76b2e65`, on GitHub and Homebrew, Apple silicon only |
| Publish: 2.2.0 with commits in Source Control and the map | R-50, R-170 to R-172 | done 2026-12-29: build 11, from `2796637`, on GitHub and Homebrew, Apple silicon only |
| Publish: 2.3.0 with editing, Actions, drag and drop and pictures in terminals | R-50, R-173 to R-180 | done 2027-01-01: build 12, from `29d1120`, on GitHub and Homebrew, Apple silicon only |
| Publish: 2.4.0 with paths in terminals, hidden files in a search and pasting into folders | R-50, R-181 to R-184 | done 2027-01-01: build 13, from `8c34770`, on GitHub and Homebrew, Apple silicon only |
| Rules on GitHub for branches, pull requests, release tags and secrets | R-50 | done 2026-12-28: read back from GitHub as active, see D-192. No pull request has gone through them yet |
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
| 2026-12-27 | Shells of closed terminals could hang while ending, and keep the helper after Strays quit. Never released | 2026-12-27, tried in the app: the old build left one behind, the new one none in 2 of 2 |
| 2026-12-27 | A PHP file of 2 MB kept Strays busy for minutes, and a line far down was missed: colours were written into the text one by one, and lines were asked for before they were laid out. Never released | 2026-12-27, see D-165 |
| 2026-12-27 | After dragging a gap the tab in front could be out of sight, in the `…` menu. Never released | 2026-12-27 |
| 2026-12-27 | A plugin whose files changed while Strays ran did not start, and nothing said why. Never released | 2026-12-27 |
| 2026-12-27 | The first terminal of a second copy of Strays could end the helper of the first, with all its terminals: it looks for sockets nobody listens at and hangs up at once, and the answer to that raised SIGPIPE. Never released | 2026-12-27, by connecting and hanging up over and over: the old helper ended within 19 times, the new one stayed |
| 2026-12-27, by the owner | Only the tab in front could be pressed or closed once a row had more than fit. Never released | 2026-12-27, see R-159 |
| 2026-12-27, by the owner | Text that wraps lay under its line numbers. Never released | 2026-12-27, see R-160 |
| 2026-12-27 | After closing tabs a scrolled row could show only one, with the others in the `…` menu. Never released | 2026-12-27 |
| 2026-12-28, by the owner | Code scrolled sideways showed through its line numbers. Never released | 2026-12-28, see D-183 |
| 2026-12-28, by the owner | Transporter took no file dragged out of Strays: it asks for a drag that allows Link. Also in 2.0.1 | 2026-12-28, see D-184. Tried with a window that asks for the same |
| 2026-12-28, by the owner | Folders left their groups, twice. An older development copy had opened the same settings: it did not know version 3, and saved every folder without a group. Never released | 2026-12-28, see D-188. Shown with the code of 2.0.1 before the fix |
