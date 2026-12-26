# Requirements

Strays 2.0 is a native Mac app, written in Blood, that shows every personal file on the Mac live, the
way Finder does, and helps people move, protect, view and clear them. It works on first open with no setup.

Each requirement has an ID used in [TRACKING.md](TRACKING.md). "Stage" is when it ships.
Phase 1 is Strays 2.0: stages 0 to 4, then the release (stage 5). Phase 2 comes after it and holds Cleanup.

## Library

| ID | Requirement | Done when | Stage |
|---|---|---|---|
| R-01 | All Files lists every file and folder in the standard Mac folders | Files of any kind from Desktop, Documents, Downloads, Pictures, Movies and Music show with no setup beyond macOS permissions. An app or a library is one file | 1 |
| R-02 | Everything is live. There is no scan screen and no refresh button | A file copied into a watched folder shows in under 200 ms after it is written | 1 |
| R-03 | Opening the app is instant and catches up on what changed while it was closed | The saved library paints first; changes made while closed then appear without a visible scan | 1 |
| R-04 | Hidden files, app data, unfinished downloads and what developer tools make are left out | `.DS_Store`, `~/Library`, `a.zip.crdownload` and the `node_modules` of a project never show. The rest of a project shows inside it, see R-127. Its tree also shows what is hidden or made by tools, dimmed, see R-128 | 1 |
| R-05 | A `.strays` file sets rules per folder; `.stray` is accepted too | Existing 1.3 files keep working; edits apply live | 2 |
| R-06 | Missing folder access shows a notice whose button starts the request | Denied access opens the exact System Settings page | 1 |

## Viewing

| ID | Requirement | Done when | Stage |
|---|---|---|---|
| R-10 | Short sidebar, see R-74 | No section headings; counts show on hover | 1 |
| R-11 | No type filters: every place always shows all its files | Nothing in the window hides files by type (D-17) | 1 |
| R-12 | Previews for images, videos and documents | Grid shows real thumbnails and stays smooth while scrolling | 1 |
| R-13 | Viewer over the current context | Walking from a folder, a search or All Files stays in that context | 1 |
| R-14 | Search, sort, thumbnail size, multiple selection, keyboard control | Every action is reachable without the mouse | 1 |
| R-15 | English and Spanish, following the system language | No hard-coded interface text outside `ui/strings.blood` | 1 |

## Organizing

| ID | Requirement | Done when | Stage |
|---|---|---|---|
| R-20 | Move files to any folder, by menu or by dropping on a pinned folder | The move shows at once and can be undone | 2 |
| R-21 | Guard, per folder: hide from global views, and confirm before deleting | Guarded files never show in All Files, global search, the live panel or Cleanup | 2 |
| R-22 | Pin folders to the sidebar | Pins survive a relaunch | 2 |
| R-23 | Trash and delete, with undo for Trash | Command-Z puts trashed files back | 2 |
| R-24 | Drag files out to other apps, right-click menu | Dropping into Finder or Mail works | 2 |

## Live folders

| ID | Requirement | Done when | Stage |
|---|---|---|---|
| R-30 | Any folder can be live: new files open a floating panel | The panel offers Open and AirDrop, with Copy and Move on a right-click, and never takes focus | 3 |
| R-31 | Optional automatic action per live folder | Open, copy to clipboard, or move to a folder runs with no click | 3 |
| R-32 | Live folders keep working with the window closed | The panel shows until the user quits the app | 3 |
| R-33 | Optional open at login | Off by default | 3 |

## Feel and taste

| ID | Requirement | Done when | Stage |
|---|---|---|---|
| R-70 | Scrolling past the end is still | Nothing on screen changes while the wheel keeps turning at the bottom | 4 |
| R-71 | The translucent shell wraps the content as well as the sidebar | The same material shows on every side of the content panel | 4 |
| R-72 | Native macOS controls wherever possible | Search, view, size and sort are AppKit controls; dragging one never moves the window; no tooltip is cut | 4 |
| R-73 | Grid or list, and "Sort by" as a menu | Both choices and the size survive a relaunch | 4 |
| R-74 | Sidebar: pinned folders and groups, the first with the system folders; under Open folder, temporary folders; at the very bottom the Trash and the spaces in one row | No Live row; live folders keep their green dot and right-click menu | 4 |
| R-75 | A folder can be opened for a while without pinning it | It can be pinned or closed from its row; Clear closes them all; its files stay out of All Files | 4 |
| R-76 | See what is in the Trash | Its files show; without access, a notice says how to allow it and offers Finder | 4 |
| R-77 | One click opens a file | Media opens in the viewer, everything else in the reader beside the files, see R-135. Only video macOS cannot play goes to its own app. Command-click and Shift-click select | 4 |
| R-78 | Strays can replace Preview | Opens images, PDF, video and audio from Finder; PDFs scroll and zoom; images zoom; a menu item makes it the default | 4 |
| R-79 | Home shows the files anywhere in the home folder | `Library` and guarded folders stay out; All Files does not change | 4 |
| R-80 | A Select button turns on selecting: clicks and a rectangle drawn with the mouse pick files | Nothing opens while selecting; the list moves along when the rectangle is held past its edge; Done or Escape ends it | 4 |
| R-81 | While selecting, a bar at the bottom offers Select All, Move to, Group, New Folder, Copy, AirDrop and Trash | It says how many files are picked and their size; what needs a selection is dimmed without one | 4 |
| R-82 | Create a folder, empty or for the selected files | Never replaces a folder; undo puts the files back and removes the folder only if nothing else is in it | 4 |
| R-83 | The viewer skips files Strays cannot show | A `.md` between two photos is never on the way; nor is a PDF; they show in the grid, and a click opens the reader. The preview window still walks through PDFs | 4 |
| R-84 | The viewer opens inside the content panel, without slideshow or full screen | The sidebar never moves and stays usable | 4 |
| R-85 | Files opened from Finder show in a preview window, without opening the rest of the app | No main window, no listing and no folder permission asked; an open main window does not change | 4 |
| R-86 | Nothing shifts while a file loads or plays | The small preview, the large one and the video fill the same frame | 4 |
| R-87 | The preview shows everything Strays can show in the file's folder | Previous, next, and the arrow keys walk all of it, starting at the file; a folder includes the ones inside it | 4 |
| R-88 | A `stray` command opens files and folders from the terminal | `stray PATH` opens the preview and `stray -a PATH` the app, running or not, for any path, also in the sandbox | 4 |
| R-89 | A welcome on first open says what Strays is, asks for the home folder and offers live folders | It shows once, can be skipped at any moment, never reads a folder before asking, and opens again from the app menu | 4 |
| R-90 | Things come and go softly, and never in the way | The viewer fades in and out over the files; previous and next are there at once; no movement delays a click | 4 |
| R-91 | Reduce Motion keeps the fades and drops the movement | In the windows, the panel and the welcome | 4 |
| R-92 | The name and size of every file always show | In the grid and in the list | 4 |
| R-93 | Every file has its own AirDrop button | One click sends that file, whatever is selected | 4 |
| R-94 | The viewer has the layout of 1.3 | X, name and position on top; arrows at the sides; details and named actions below; the same in the preview window | 4 |
| R-95 | The welcome opens with fog that comes over the desktop, as if it were weather there | The colours of the desktop come through it, whatever the wallpaper; thick far away, thin in front; still under Reduce Motion; all text on it can be read, over a black desktop too | 4 |
| R-96 | Groups in the sidebar fold; the one with the home folder has the name of this Mac | Folded or not, and the order, survive a relaunch; settings of older versions still load | 4 |
| R-97 | Folders and groups can be dragged into any order, and into groups | No folder is ever lost, no guard is dropped, and a press that does not move is still a click | 4 |
| R-98 | Right-click in the sidebar makes a new group | Anywhere but on the Trash; on a folder it can also put it in one | 4 |
| R-99 | A group can have a real folder | From its menu, in the folder on screen; it takes files; Undo takes the folder back while it is empty; when it cannot be made the group stays | 4 |
| R-100 | The arrows of the viewer never move | Same place for a photo, a video and a PDF, in both windows | 4 |
| R-101 | Folding a group never hides the folder on screen | It folds once another folder is on screen | 4 |
| R-102 | The live panel looks as in 1.3 | Native material, round corners, in the middle over the Dock | 4 |
| R-103 | Empty the Trash, and delete whole folders in it | It asks first and says how many items; outside the Trash a folder is never deleted for good | 5 |
| R-104 | Spaces: several sidebars, each with an emoji and a name, in a row under the Trash with a `+` at its end | A new one starts empty; each comes back as it was left, also after a relaunch; the first one cannot be removed | 5 |
| R-105 | Guards and live folders count in every space | A folder guarded or live in a space that is not on screen is still hidden, asked about, and acted on | 5 |
| R-106 | Back and forward, by the side buttons of the mouse or a swipe, act on what is under the pointer | Over the sidebar they change the space: back is the one before in the row, forward the one after, and both stop at the ends. Over the files they go through the folders seen in this space, each at its scroll; back first leaves the viewer or the Trash. Control-1 to Control-9 go straight to a space, wherever the keyboard is in the window | 5 |
| R-107 | One emoji picker for spaces and groups | It finds emoji in English and Spanish, by mouse and by keyboard, and offers none this macOS cannot draw | 5 |
| R-108 | The `+` in the row of spaces opens a menu with New Space and New Group | New Space goes to a space that is not made yet, whose sidebar is a form: name, icon, theme, Create Space, Cancel. There is one at most, it is a dot in the row, and it is never saved | 5 |
| R-109 | Each space can have a theme: one to three colours, opacity, noise, and automatic, light or dark | It shows on the translucent shell at once while it is edited, and comes back after a relaunch. The files keep their dark ground | 5 |
| R-110 | A space without a theme has the one of the first space | It follows it when that one changes. Without any, the shell is the plain material of macOS | 5 |
| R-111 | The sidebar can be read on any theme | Words turn dark or white by the contrast with the colours; at full opacity never under 4 to 1 | 5 |
| R-112 | The sidebar slides from one space to another | To the left for a later space and to the right for an earlier one, also while the last switch still moves. The row of spaces stays. With Reduce Motion it changes at once | 5 |
| R-113 | Every place shows its folders on top, always as a grid, and then all the files in it at any depth | All Files has the folders of the space, any other place those right inside it, empty ones too. They stay a grid when the files are a list. Guarded folders, projects and the Trash add none | 5 |
| R-114 | Going into a folder starts again with it as the root | Its own folders on top and all its files under them, with its path at the bottom. A search ends there. Command-Up goes to the folder around it | 5 |
| R-115 | Show in Finder opens a folder from the inside, and shows a file in the folder it is in | From the sidebar, the cards above the files, groups and the Trash. A package counts as a file | 5 |
| R-116 | Create Space slides like any other switch | The form goes to the left and the space that came of it comes in, also after New Space from the menu of the `+` | 5 |
| R-117 | Every menu over the files, the sidebar, the bar and the live panel is our own | Dark and rounded, an icon and a name in each row, its key in grey at the right, the row under the pointer lit in the tone of the space. From a button it has a tail that points at it. Arrows, Return, Escape, letters and VoiceOver work. A press outside only closes it | 5 |
| R-118 | The Trash is in the row of spaces, at its left end, and works as a space before the first one | Its page has no folders, only what it is and how many items it holds. Back from the first space goes to it and forward returns, and the space finds what it was showing | 5 |
| R-119 | What is on screen shows its name beside its icon in the row, the Trash too | The name opens and the others glide to make room. They are in the middle, dimmed, and none ever covers another. The others show their name under the pointer | 5 |
| R-120 | The whole app has one look, the one of its menus | Sizes of text, grounds, corners and highlights come from one file, and no view has its own | 5 |
| R-121 | A light space is light everywhere: files, list, viewer, bars, menus | Words keep 4.5 to 1 on every ground, dark and light | 5 |
| R-122 | The path of the folder on screen is always at the bottom of the files | From All Files down, each step goes there; under the bar of a selection; when it does not fit, the steps in the middle leave first | 5 |
| R-123 | The name of a group is typed in its row, without a question | A double press or Rename Group starts it with the name selected; Return or a press anywhere else keeps it, Escape goes back. New Group adds the row that way; Escape takes it away again. The group of this Mac keeps the name macOS gives it | 5 |
| R-124 | Each space can show only photos, videos and audio | Media Only, in the bar beside Sort by, in the menu of the space and in the form for a new one. On in the first space, off in new ones, and saved. Inside a project it makes no difference. A place left empty by it says how many files it hides, with a button to show them | 5 |
| R-125 | Files that open or move by themselves are only of kinds Strays knows | In a live folder a script or an unknown file shows in the panel, and waits for a person. What lands in a project is no news | 5 |
| R-126 | The name of a space is typed in the row | A double press on the one on screen, or Rename Space: it takes the whole row, with the name selected. Return, the check or a press elsewhere keeps it, Escape goes back; its icon opens the picker and keeps what was typed | 5 |
| R-127 | A folder with `.git`, `package.json`, `composer.json` and the like is a project by itself | Its files are left out of All Files and of every folder around it, which show the project as a card. A search from the folder right around it finds them. The folders of macOS and home are never projects themselves | 5 |
| R-128 | A project opens as a tree, as in VS Code | Folders first, then files, by name; a click or the arrows fold and unfold. `.env`, `.github`, `node_modules` and `vendor` are there, dimmed, and read only when unfolded; `.git` never. A search gives the plain list | 5 |
| R-129 | Projects can be told apart at a glance | "Dev" on the tab of the folder, and a pattern of dots on its back, dark and light | 5 |
| R-130 | A folder opens in the app named for it | `open with` in `.strays`, or Open With in the menu of a folder, which writes it. Then Open in that app is in the menu of folders and files, and the button of the reader opens there | 5 |
| R-131 | A folder in the sidebar unfolds to the folders right inside it | An arrow on each one that holds others; folders only, one level, empty ones left out. Click, drop and right-click work on them, and it is as it was after a relaunch | 5 |
| R-132 | Folders above the files look like folders, and their colour says what they hold | Blue, violet for code, pink for photos, video and sound, amber for documents. Name, last change, number of files and a button for the menu; words that can be read, dark and light | 5 |
| R-133 | A group shows in the main area | A click shows its folders and all their files; another folds it. In the path, in Back and Forward, and kept with the space | 5 |
| R-134 | Whole folders can be moved, pinned and trashed | By dragging to the sidebar, by menu or by key. Trashing asks first and says how many files are inside; Undo brings the folder back, and its place in the sidebar. Never those of macOS, never into itself | 5 |
| R-135 | Files that are not media show beside the others | A click, Return, Space or `stray -a` opens the reader: 40 % of the main area at the right, with the name, size and date, and a button for the default app or the one of the folder. Escape, X, Space or another place closes it. The arrows walk every file through it, media as a still picture | 5 |
| R-136 | What is in the reader can be read, not only recognized | Markdown formatted, code coloured, text and PDF to scroll, select and copy; Office documents as their first page; the rest as an icon. The first 1 MB of a text. A file that changes shows again at the same place. Nothing is fetched from the network, and only `http`, `https` and `mailto` links open | 5 |

## Cleanup (phase 2, except the agent skill)

| ID | Requirement | Done when | Stage |
|---|---|---|---|
| R-40 | Measure and clear data left by AI apps | Grouped as caches and logs, histories, downloaded models; each says what is lost | Phase 2 |
| R-41 | Never offer settings, credentials, skills or memories | Only an allowlist of paths is offered, covered by tests | Phase 2 |
| R-42 | Group media that was probably AI-generated | Found by PNG metadata, known names and numbered sequences; labelled "probably" | Phase 2 |
| R-43 | Large, old and duplicate files | Listed in Cleanup instead of the sidebar | Phase 2 |
| R-44 | Cleanup always goes to the Trash, after a confirmation | Nothing in Cleanup deletes permanently | Phase 2 |
| R-45 | Agent skill that writes `.strays` files | The `strays-cleanup` skill matches the current syntax | 5 |

## Release

| ID | Requirement | Done when | Stage |
|---|---|---|---|
| R-50 | One sandboxed build for the Mac App Store and for direct download | The same bundle passes both signing flows | 5 |
| R-51 | Replaces Strays 1.3 as 2.0 (`sh.hyppe.strays`) | Development builds use `sh.hyppe.strays.blood.dev` and never touch the installed app | 5 |

## Performance

| ID | Requirement | Stage |
|---|---|---|
| R-60 | A 100,000-file library opens in under 0.5 s | 1 |
| R-61 | Scrolling is smooth and idle CPU is close to 0% | 1 |

## Out of scope

- Encryption or Touch ID for guarded folders
- AirDrop with no recipient picker (macOS does not allow it)
- Saving clipboard screenshots
- Intel Macs and macOS 14, which stay on 1.3
