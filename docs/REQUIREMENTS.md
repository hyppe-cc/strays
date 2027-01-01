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
| R-24 | Drag files out to other apps, right-click menu | Dropping into Finder, Mail, a browser or Transporter works. From the files, the tree of a project, Source Control and the viewer | 2 |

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
| R-77 | One click opens a file | Media opens in the viewer, everything else in the reader beside the files, see R-135. Only video macOS cannot play goes to its own app. Command-click and Shift-click select; in a project Shift-click opens one more tab instead, see R-173 | 4 |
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
| R-90 | Things come and go softly, and never in the way | The picture in the viewer grows out of its tile and goes back into it; between folders and projects the panels glide, and nothing blinks, jumps or stays behind; previous and next are there at once; no movement delays a click | 4 |
| R-91 | Reduce Motion keeps the fades and drops the movement | In the windows, the panel and the welcome | 4 |
| R-92 | The name and size of every file always show | In the grid and in the list | 4 |
| R-93 | Every file has its own AirDrop button | One click sends that file, whatever is selected | 4 |
| R-94 | The viewer has the layout of 1.3 | X, name and position on top; arrows at the sides; details and named actions below; the same in the preview window | 4 |
| R-95 | The welcome opens with fog that comes over the desktop, as if it were weather there | The colours of the desktop come through it, whatever the wallpaper; thick far away, thin in front; still under Reduce Motion; all text on it can be read, over a black desktop too | 4 |
| R-96 | Groups in the sidebar fold; the one with the home folder has the name of this Mac | Folded or not, and the order, survive a relaunch; settings of older versions still load | 4 |
| R-97 | Folders and groups can be dragged into any order, and into groups | No folder is ever lost, no guard is dropped, and a press that does not move is still a click | 4 |
| R-98 | Right-click in the sidebar makes a new group | Anywhere but on the Trash; on a folder or a terminal it can also put it in one | 4 |
| R-99 | A group can have a real folder | From its menu, in the folder on screen; it takes files; Undo takes the folder back while it is empty; when it cannot be made the group stays | 4 |
| R-100 | The arrows of the viewer never move | Same place for a photo, a video and a PDF, in both windows | 4 |
| R-101 | Folding a group, or a folder, never hides the folder on screen | One row stays: the folder on screen, or the one right inside a folder of the sidebar that people are in. It folds once another folder is on screen | 4 |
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
| R-123 | The name of a group is typed in its row, without a question | A double press or Rename Group starts it with the name selected; Return or a press anywhere else keeps it, Escape goes back. New Group adds the row that way; Escape takes it away again. The group of this Mac has the name macOS gives it until people type another | 5 |
| R-124 | Each space can show only photos, videos and audio | Media Only, in the bar beside Sort by, in the menu of the space and in the form for a new one. On in the first space, off in new ones, and saved. Inside a project it makes no difference. A place left empty by it says how many files it hides, with a button to show them | 5 |
| R-125 | Files that open or move by themselves are only of kinds Strays knows | In a live folder a script or an unknown file shows in the panel, and waits for a person. What lands in a project is no news | 5 |
| R-126 | The name of a space is typed in the row | A double press on the one on screen, or Rename Space: it takes the whole row, with the name selected. Return, the check or a press elsewhere keeps it, Escape goes back; its icon opens the picker and keeps what was typed | 5 |
| R-127 | A folder with `.git`, `package.json`, `composer.json` and the like is a project by itself | Its files are left out of All Files and of every folder around it, which show the project as a card. A search from the folder right around it finds them. The folders of macOS and home are never projects themselves | 5 |
| R-128 | A project opens as a tree, as in VS Code | Folders first, then files, by name; a click or the arrows fold and unfold. `.env`, `.github`, `node_modules` and `vendor` are there, dimmed, and read only when unfolded; `.git` never. A search gives the plain list, with hidden files in it, see R-182 | 5 |
| R-129 | Projects can be told apart at a glance | "Dev" on the tab of the folder, and a pattern of dots on its back, dark and light | 5 |
| R-130 | A folder opens in the app named for it | `open with` in `.strays`, or Open With in the menu of a folder, which writes it. Then Open in that app is in the menu of folders and files, and the button of the reader opens there | 5 |
| R-131 | A folder in the sidebar unfolds to the folders inside it, and those too | An arrow on each one that holds others, at any depth; folders only, empty ones left out. Click, drop and right-click work on them, and it is as it was after a relaunch | 5 |
| R-132 | Folders above the files look like folders, and their colour says what they hold | Blue, violet for code, pink for photos, video and sound, amber for documents. Name, last change, number of files and a button for the menu; words that can be read, dark and light | 5 |
| R-133 | A group shows in the main area | A click shows its folders and all their files; another folds it. In the path, in Back and Forward, and kept with the space | 5 |
| R-134 | Whole folders can be moved, pinned and trashed | By dragging to the sidebar, by menu or by key. Trashing asks first and says how many files are inside; Undo brings the folder back, and its place in the sidebar. Never those of macOS, never into itself | 5 |
| R-135 | Files that are not media show beside the others | A click, Return, Space or `stray -a` opens Preview, a tab in the right panel, see R-141, unless a plugin opens such files, see R-147: the name, size and date, and a button for the default app or the one of the folder. Escape, X, Space or another place closes it, and the tab before it comes back. The arrows walk every file through it, media as a still picture, but never bring it over another tab | 5 |
| R-136 | What is in the reader can be read, not only recognized | Markdown formatted, code coloured, text and PDF to scroll, select and copy; Office documents as their first page; the rest as an icon. The first 1 MB of a text. A file that changes shows again at the same place. Nothing is fetched from the network, and only `http`, `https` and `mailto` links open | 5 |
| R-137 | A terminal beside the files, for a project or any folder | From the menu of a folder, the button at the end of the path or Control-`. The shell of the person, as in any terminal, with their tools. In a project it is in its root. A `cd` in it takes Strays along, see R-143. Not in the App Store build, see R-50 | 5 |
| R-138 | Plugins: any command can run there | Terminal and Claude come with Strays, and are plugins like any other, see R-144. A `plugin.json` in `~/.config/strays/plugins/NAME/` adds one or changes one of ours, and shows as soon as Strays comes to the front, see [PLUGINS.md](PLUGINS.md). What makes something run waits for a yes, see R-151. A broken one is named in a message. Nothing in a project or a `.strays` file can add one | 5 |
| R-139 | What runs goes on while people are elsewhere | As many terminals of a plugin in a folder as people open, see R-164, each with a row in the sidebar, see R-145. Closing one that is busy asks, and so does quitting; after that nothing is left running | 5 |
| R-140 | In the terminal the keyboard belongs to the program | Escape, Tab and Control too. Strays keeps Control-`, Control with a number, and Command: copy, paste, search and the path. No key acts on the files meanwhile. Accents work. Several lines are asked about before pasting when they could run by themselves | 5 |
| R-141 | Panels around the files | The files are always there. A right and a bottom panel hold tabs: Preview and plugins. The shell shows between them. People size them, put them away without ending anything, and choose which of the two has the corner; all of it is remembered, and which panel each tab is in | 5 |
| R-142 | Panels and tabs are dragged | Gaps size them, the corner where they meet chooses the layout, and a tab moves within its row or to the other panel while its program goes on. What will happen shows before letting go, Escape puts it back, and no file is ever picked up. The menu of a tab does the same without dragging | 5 |
| R-143 | Strays follows the shell | It is the plugin Terminal that asks for it, see R-144. After `cd` in a terminal on screen Strays shows that folder, and the terminal stays in front with the keyboard. Only a folder that this space has, only after someone gave a command, and only the terminal, not other plugins. Nothing has to be set up in the shell | 5 |
| R-144 | Plugins lie outside Strays and use an API | Strays has the files, panels, sidebar and drawing; plugins say what is in them. A program in any language hears where people are, goes to folders and adds rows to the sidebar, see [PLUGINS.md](PLUGINS.md). What it may do is in its `plugin.json`, and the rest is refused. It never takes people anywhere by itself. One that fails takes nothing along | 5 |
| R-145 | No terminal gets lost | Each has a row in the sidebar of its space, see R-166, also with its panel put away. A press goes to its folder and brings it to the front. They are in no group until people put them in one, see R-158. Pinned, a row stays with the pinned folders of its space, also when nothing runs, and a press starts it again | 5 |
| R-146 | Plugins show pages, and a large one makes the files thin | A page is a tab with code or a tree, drawn by Strays. It starts at the side and size its plugin asks for, and what people drag counts from then on. Beside one with `"files": "thin"` the files are a tree of 240 points, and the sidebar stays as it is. Closing the last one, or dragging the gap past 400 points, brings everything back as it was. A terminal at the bottom goes under the page meanwhile | 5 |
| R-147 | Several files open at once, and the right plugin opens each | A click opens a file in the place of the one before, or goes to the tab it has, see R-173. The tab in front is always in sight, and the rest are in a menu. Which plugin opens a file is what people chose by the order in Settings, else the highest `priority`; one that does not answer in 0.4 s is passed over, and Preview is the last. Open With in the menu of a file has all of them | 5 |
| R-148 | Code, a plugin over Preview in projects | Up to 90 % of the window, with line numbers, colours, search with Command-F, and the file as it is now: new lines green with `+`, only a tick where lines are gone, and a switch that hides both. PHP, Blade, HTML and CSS have colours of their own. It can be written in, see R-178. Up to 2 MB. Markdown opens in it too, see R-161 | 5 |
| R-149 | Source Control, a plugin for repositories | The branch, and what is staged, changed, new or in conflict, with lines added and taken away. A press opens the file. It follows commits, branches and files within a second. It looks without developer tools, and changes a repository only as in R-170. What is ignored does not show, and each group has regular files first, see R-179 | 5 |
| R-150 | A Settings window | Command-, opens it. General: the panels as they started, the welcome again. Plugins: a row for each with what it may do and where it is from, a switch, a menu with Update, Show in Finder, Show Log and Remove, and the order by dragging | 5 |
| R-151 | No plugin runs before a yes | Added from a folder or a Git address, or found in the home folder, it says what it may do in Strays and what it runs, and that a program can read files like any app. A no leaves nothing behind. When any of its files changes it does not start until people agree again. An update says what is new in what it may do. Removing goes to the Trash | 5 |
| R-152 | What runs in a terminal can use Strays too | `stray go`, `stray open FILE:LINE` and `stray context`, only in terminals of Strays, only what the plugin of that terminal may, and moving people only while that terminal is on screen. Never by what a program prints | 5 |
| R-153 | The sidebar stays, or floats | Nothing folds it. People choose, by the button on it, its menu or Settings: always open, or floating. A floating one leaves its place to the panels and comes over them, as a card with a ground of its own, when the pointer, or a file in the hand, is at the left edge. It goes when the pointer leaves, but not while something is named, dragged or chosen there. The choice is kept | 5 |
| R-154 | The switch over the files has what there is to choose | Grid and list; in a project Files and the plugins that show in the place of the files, such as Source Control with its number of changes. What does nothing there is not in the bar, instead of greyed | 5 |
| R-155 | A project opens as code at once | Sidebar, narrow files and the panel of Code, before any file is open; the panel says what can be opened. An option of Code, on at first; the other choice is when a file opens | 5 |
| R-156 | Plugins have options | Up to eight in `plugin.json`, each with two or three choices, shown in Settings behind a button on their row. `panel` and `open` are followed by Strays, the rest by the plugin, which hears them | 5 |
| R-157 | Plugins change the bar over the files | With `bar` in `may`: up to three buttons of their own, parts left out where they can be used, and another view, order or Media Only after something people did. The search always stays. What a plugin asked for ends with it | 5 |
| R-158 | People make the groups of the sidebar | Dropping a row on another makes a group of both there, and its name can be typed at once; Escape takes it back. The same for folders, terminals and rows of plugins, also mixed, above and under the line. Every group folds, and can get another name and icon, the one of this Mac too. Over the line it goes with all that is in it | 5 |
| R-159 | Every tab in sight can be brought to the front and closed | Also with little room, when its X shows under the pointer, and with others in the `…` menu | 5 |
| R-160 | Code never lies under its line numbers | Neither wrapped nor scrolled to the side, at any width of the panel | 5 |
| R-161 | Markdown in a project opens as code, with a button that shows it formatted | A click on a `.md` opens it in Code, with numbers and what changed; Preview over it shows it formatted as it is now, and once more goes back to the same place. Outside projects Preview opens it, as before | 5 |
| R-162 | Groups in the sidebar keep what is in them | Also after an older copy of Strays opened and saved the settings | 5 |
| R-163 | A `.env` in a project opens as a list of keys and values that can be edited | Search, add one or several, also by pasting a whole `.env`, change, note and remove. Only the lines that were edited change in the file. A key that is there twice is marked. `.env.local` and the like too | 5 |
| R-164 | More than one terminal in a folder | The `+` of a panel always offers Terminal, Claude and any other that opens terminals, and opens one more there. Each has a number, a tab, a row, a side and a place of its own, also pinned and after it starts again. The menu of a folder shows the one that is there | 5 |
| R-165 | The scratch folder of a Claude session opens in Strays | Open Scratch Folder, in the menu of the tab and of the row, opens the folder of the session in that terminal as a folder for now. When there is none it says so | 5 |
| R-166 | Terminals belong to a space, and spaces show where something is at work | A terminal has its row and its tab only in the space it was opened in. The emoji of a space has a small dot while something is at work there, whichever space is on screen. A space that is removed hands its terminals to the one before it, still running | 5 |
| R-167 | The panels lie on the shell as one piece with the window | Their corners have the curve of a Mac window, no light shows at their edges on any theme, and they have a shadow, a rim and an inset shade. The same for the viewer and the floating sidebar | 5 |
| R-168 | What is shown can be used on every macOS | The switch between grid and list, the emoji with their search and the editor of a theme take presses and keys, also on macOS 27 | 5 |
| R-169 | Nothing on the shell looks washed out | Emoji keep their colours, on screen or not, and what floats has no pale or grey line around it, in a light and in a dark space | 5 |
| R-170 | Commit from Source Control | A message, a button and Command-Return. It takes what is staged, or everything when nothing is, and the button says which. Return puts a new line in the message. Amend and undo the last commit. When Git or a hook says no, its reason shows, and the message and what was staged stay as they were | 5 |
| R-171 | Stage, unstage, revert, restore and delete in Source Control | For one file or a whole group, with buttons and a menu. What would lose something asks first, and the file as it is goes to the Trash; when it cannot, nothing is changed. A conflict can be marked as resolved | 5 |
| R-172 | A map of the file beside the code | The whole file in small with its colours, what changed marked, and what is on screen lit. A press or a drag goes there. It can be hidden in the options of Code | 5 |
| R-173 | The open file is replaced until people keep it | A click on another file takes the place of the tab, whichever plugin shows it. A double press on the tab, Keep Open in its menu, or writing in the file keeps it. Shift-click opens one more tab, which is kept | 5 |
| R-174 | Tabs scroll | With the wheel or a trackpad, point by point. Names stay whole, the tab in front comes into sight, and `+` and `…` stay where they are | 5 |
| R-175 | Actions in the sidebar | The row that was Open folder. Its `+` opens a menu: Open Folder, Open Terminal, Open Claude and others that plugins open, each in the words of its plugin, New File, New Folder, and what plugins add. Pin as Default gives the row the name of one of them, and a press on the name does it | 5 |
| R-176 | New files, and files dropped anywhere | New File and New Folder in Actions and in the menus of folders. Files dropped on a folder, in the tree, among the files or on the code go there: on the code into the folder of the open file, where they open. They move, and with Option they are copied. Nothing is ever replaced, and Undo works for all of it | 5 |
| R-177 | Plugins add actions | In the menu of Actions, from `plugin.json` or while they run, and they can do those of Strays. Only with `actions` in `may`, and after something people did | 5 |
| R-178 | Write in the code | With undo for each file, Tab, and Return that keeps the indent. Command-S saves, and a dot on the tab says that it is not saved yet. Links, permissions and line ends stay. Closing, quitting and a file that changed on disk ask first: nothing typed goes by itself. Only to read: over 2 MB, line ends that are not all alike, and Markdown while it shows formatted | 5 |
| R-179 | Order in Source Control | In each group regular files, then Tests, then Hidden files, each under a heading. Headings and files are all on one level. By folder or without groups in its options. Files that Git ignores, also by the settings of the person, do not show | 5 |
| R-180 | Paste pictures and files in a terminal | Command-V with a copied picture gives the program a file with it: Claude Code shows `[Image #1]`. Copied files go by their path, as a shell reads it. Text stays as it was, also when a picture of it was copied along | 5 |
| R-181 | Paste pictures and files in a folder | Command-V, or Paste in the menus of folders. A copied picture becomes a PNG with the time as its name, and copied files are copied, as Finder does: in the folder on screen, in a project beside what the cursor is on. Nothing is replaced, and Undo works | 5 |
| R-182 | A search in a project finds hidden files | `.env` finds `.env`, `.env.local` and those in folders further in, and `ci.yml` the one in `.github`. What git keeps and what tools fill, such as `.next`, stays out. All Files and the counts stay as they are | 5 |
| R-183 | Control-click, or Command-click, on a path in a terminal shows it | From any program, Claude Code too: with or without a line, from the folder of the shell, from the project or whole, and a bare name is looked for in the project. A file opens at its line with the tree unfolded to it, a folder is gone to. What no folder in Strays holds is brought in, as with `stray -a`. On blank ground Control-click opens the menu. A double press opens a path too, and still selects the word; on other words and on pages it does nothing more | 5 |
| R-184 | A window that fills the screen, or a part of it, keeps its size when it is dragged | macOS would give it back the size it had before | 5 |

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
| R-50 | One sandboxed app for the Mac App Store and for direct download | The same program passes both signing flows. The download also has the helper that runs shells outside the sandbox; the App Store build has none, and shows no plugins anywhere | 5 |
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
