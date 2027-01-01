# Design

Keeps the translucent shell and the viewer of 1.3 (screenshots in [`ref/`](../ref)), with far less text.

## One look

- Taken from the menus, and the same everywhere. The values are in `ui/style.blood`; how to use them is in `.claude/skills/strays-design/SKILL.md`.
- Five kinds of text: 15 semibold for a title, 13 semibold for what is pressed or on, 13 medium to read, 12 medium to explain, 11 medium under a name. Nothing lighter than medium.
- Dark or light as the theme of the space is (`State.tone`): near-black or near-white under the files, the viewer and the menus; one ground a step away for cards and bars; a thin rim around what floats.
- What the pointer is on lights up in the tone of the space. Blue is for what is picked and the one thing to do, red for what takes something away, green for live.

## Sidebar

- It is always open, or floats, by the button right beside the window buttons, which stays there also while the sidebar is away.
- A floating one is a card over the panels, `SIDE_AROUND` from the edges of the window, with a shadow and the corners of the window (`ROUND_SHELL`). It has the colours of the space from top to bottom, solid
  (`State.solid_shell`), as the shell cannot show through panels. It slides in from the left edge in 0.25 s, and the panels stay where they are. With Reduce Motion it is there at once.
- The translucent material covers the whole window. The files lie on a rounded panel on top of it.
- All Files; then pinned folders and groups, in the order people give them; a divider; Actions, with the folders open for now; at the bottom one row
  with the Trash, the spaces and the `+`.
  Cleanup joins in phase 2.
- The first group has the name of this Mac ("Karen" for "Karen's MacBook Pro") and holds the system folders. A click on its name shows the
  home folder, and its arrow folds it.
- A click on any other group shows it in the main area, as All Files with only its folders: those on top, then all their files. One that was folded unfolds.
  Once it is there, a click folds it; the arrow always does. It is a step of the path (`All Files › Work › Clients`), and Back, Forward and the space remember it.
- The folder on screen stays in sight when its group folds, and folds too once another one is on screen. Inside a folder of the group, the one people are in stays instead,
  right under the group: in Dev › Blood › strays a folded Dev shows only strays, also from further in. It is always one row, without an arrow. Unfolded, all is back in its place.
- Right-click anywhere in the sidebar makes a group: its row comes with the name selected, ready to type over. A double press on a group, or Rename Group, does the same.
  Return or a press anywhere else keeps the name, and Escape goes back, or takes the new row away. When a group is removed its folders stay.
- Dropping a row on the middle of another, which lights up, makes a group of both in its place, with its name ready to type over. It is the same for folders and terminals, over and under the divider.
  Under it a group is there for now, and goes with the last row in it.
- A new group is only a place in the sidebar, with a tray for icon, or an emoji. Create Folder in its menu makes a real folder for it too, in the folder on
  screen or else in Downloads. Then its icon is a full folder, unless it has an emoji, a click on its name shows the files in it, and files dropped on it move there.
- Names keep to one line and lose their middle when they do not fit.
- All rows are dragged into another order, into a group or out of it: near the edge of a row is the place beside it. A blue line shows the place, and the row that would
  take it lights up. Escape lets go. Over the divider a folder open for now is pinned; under it a pinned one is let go, but never one that
  is guarded or live. The right-click menu does the same.
- A folder open for now shows a pin and a cross under the pointer. Clear, on the divider, closes them all.
- A folder that holds others has an arrow, which shows the folders right inside it, never files. Those have an arrow too when they hold others, at any depth; from the fourth level on they are drawn no further in, so names keep their room. One of them shows its files with a click, takes what is dropped on it,
  and has the menu of a folder. The one on screen, or around it, is lit instead of the folder around it, and stays in sight when that folds, as one row right under what is folded. What was unfolded inside a folded one is so again when it unfolds. What is unfolded is saved with the space.
- Each terminal, and what else plugins keep open, has a row under Actions, in the order they were opened, or as people drag them. It has the icon of its plugin and the
  name of its folder, and not the name of the plugin too: the icon says that. Several in one folder have a number from the second on, the same as on their tabs: "Terminal 2" there, "shop 2" here. The one with the keyboard stays when its group folds.
  A terminal is only in the space it was opened in, there and in the panels: the same folder in another space has its own. When a space is removed, its terminals go to the one before it. Rows of plugins are in every space until they are pinned.
- A press goes to its space and its folder and brings it to the front with the keyboard. It is lit while it has that, and its folder is not then. A green dot says that something is at work: a command in a shell, or Claude and the like while they go on writing by themselves. Waiting for people shows none.
- Under the pointer it shows the pin and the cross of a folder open for now. The cross ends it, and asks when something runs. Clear closes only folders.
- Pinned, by the button, the menu or by dragging it over the divider, it lies among the pinned folders. When nothing runs it is dimmed, and a press starts it again.
- Counts show on hover. A lock marks guarded folders and a green dot marks live ones.
- Actions has a `+` at its right end, which always opens its menu. With one pinned the row has the icon and the name of that, such as Terminal, and a press on it does it. Without one, or when it cannot be done here, the row opens the menu too.
  In the menu: what Strays does, a line and what plugins add, and after another line Pin as Default, with a check at the one that is pinned.
- Open Folder adds one for now. Dropping files on a folder moves them there. Right-click sets its guards, makes it live, adds it to another space, or unpins it.

### Spaces

- The Trash at the left end, one emoji for each space in the middle, and a `+` at the right end.
- A small green dot at the lower right corner of an emoji says that something is at work in that space, see the rows of terminals. It is never dimmed, and VoiceOver says it.
- The one on screen has a light ground and its name beside it, the Trash too. The others show their name under the pointer. The Trash is dimmed then, but an emoji never is: it would only look washed out.
  On a switch the name opens, the last one closes, and the rest glide to make room.
- The Trash is like a space before the first one: a click or the back button goes there and forward returns. Its page only says what it is and how much it holds.
- A click goes there, and so do Control-1 to Control-9, and the side buttons of the mouse over the sidebar. Over the files these go back and forward through the folders seen. Each space keeps its order, its place and its scroll.
- Right-click on one renames it, changes its icon, edits its theme, turns Media Only on or off, or removes it; on the rest of the row it lists them all by name.
- A double press on the one on screen, or Rename Space, types its name there. It takes the whole row until it is done.
- What is being named, a group or a space, looks the same: its row with a blue line around it, the name selected, its icon at the left, which can be pressed
  to change it, and a check at the right. Return, the check or a press elsewhere keeps the name; Escape goes back.
- Four fit, with room between them. With more, the row shows those around the one on screen.
- The `+` opens a menu: New Space, New Group. The same is on a right-click on the empty sidebar, with Edit Theme.
- New Space goes to a space that is only a dot in the row. Its sidebar is a form: three cards, a line of why, the name with its icon, Choose a Theme, Media Only,
  and at the bottom Create Space, dim until there is a name, and Cancel. The keyboard is in the name; Return makes it and Escape cancels.
  Without an icon it gets one nobody has. Going to another space keeps the form for later.
- An empty space says so, with a button to open a folder. Removing one asks first when it has folders, and nothing changes on disk.
- The emoji picker points at what it changes: search, recent ones, then every emoji by group. The arrows and Return work while typing.
  A group can go back to no icon; a space always has one.

### Themes

- The colours go from the top of the window to the bottom, over its material and under the sidebar, with grain on top. Between spaces they fade.
- The editor is a popover: automatic, light or dark; a wheel with a dot for each colour, hue around and pale in the middle; the code of the colour;
  `−` and `+` for up to three; three pages of nine colours; opacity as a wave that grows; noise as a dial. Every change shows at once.
- Its last button takes the theme off: "Same as 🏠 Personal", or "No Color" in the first space.
- Automatic keeps the colours and picks the ink that reads best on them. Light and dark move the colours that way.

## Grid

- The buttons of the bar are grey capsules with a hairline and a trace of shadow. What is on is a darker grey, in the switch between grid and list as in Media Only; Select turns blue.
- Above it, native controls: search on the left; thumbnail size, grid or list, Media Only and Sort by on the right.
- Media Only is lit while it is on, and only an icon in a narrow window. It belongs to the space. Without it every file shows; in the Trash it is greyed, as everything there always shows.
- When it leaves a place empty, the page says how many files it hides, with Show All Files. A folder with nothing to show under it reads "No media".
- The list shows name, folder, date and size, and its headers sort.
- On top, the folders of the place on screen, drawn as folders: a dark back with a tab, papers when there is something in it, and a pale front with the name,
  when something in it last changed, how many files are in it at any depth, and a `…` with its menu. The papers rise a little under the pointer and for the arrow keys.
- Their colour says what they hold: blue for any, violet for code, pink when three in four files are photos, video or sound, amber when they are documents.
  The words are the same colour, very dark.
- They are always a grid,
  by name, also over a list, and scroll away with the files. In All Files they are those of the sidebar. The Trash has none.
- A click goes into a folder, which is then the root: its folders on top, and all its files. The path is always at the bottom (`All Files › Downloads › Trip › Day 2`),
  with a step for the group it is in, each step a button, and the folder of the sidebar stays lit. Command-Up goes one up, with the keys on the folder it leaves.
- From the first row of files, the up arrow reaches the folders; Return goes in. Right-click offers Open, Show in Finder and Pin, or what the sidebar has for it.
- A search finds folders by name too, at any depth, and ends when one is opened.
- One click opens. Command-click and Shift-click select. Command-1 and Command-2 switch between grid and list.
- Large thumbnails, each with its name and size under it, always. Each file has its own AirDrop button: on the thumbnail, or at the end of its row.
- Space opens the viewer, or the reader for what is not media; arrows move; right-click opens a menu.
- Menus are our own: near-black with a rim, radius 12, an icon and a name in each row, keys in grey at the right. The row under the pointer is lit in the tone of the space.
  Rows are 28 points high, and 38 in the menu of the `+`. A menu of a button points at it with a small tail; what a row has beside it opens next to it.
  With that open the menu still follows the pointer at once, and only waits a moment while the pointer is on its way there.

### Projects

- A folder of code is violet, with "Dev" on its tab and, on its back, small squares that thicken and thin out like the shades of old screens. They are an accent: pale violet, away from the word, and never on the front.
- Inside, a tree in the whole main area: rows of 28 points, 16 further in for each level, an arrow for folders, the icon of macOS, then name, date and size. What is hidden or made by tools is dimmed.
- A click on a folder folds or unfolds it. Up and down go row by row; right unfolds or goes in, left folds or goes out; Return does what a click does.
- The bar has the switch between Files and what plugins show in their place, by their icons, and Select. Media Only, Sort by and the slider do nothing here and are not there. What was unfolded stays so while the app runs.
- Right-click on a folder: Open in the app its `.strays` file names, and Open With to choose it. Choosing does not open anything.

## Selecting

- Select, at the right of the bar, turns blue and reads Done. Every file gets a ring, and a blue check once picked.
- A click picks a file or lets it go. Dragging draws a rectangle that adds to the selection. From a picked file, dragging carries them all.
- Files are dragged out to other apps from the grid, the tree of a project, the rows of Source Control and the viewer. Tabs only move between the panels.
- Files that come from elsewhere light up the folder they would go to in `BLUE`: the card, the row of the sidebar, or in the tree the folder with all that shows of it, as a file stands for its folder. Over the files and the code it is a line around them. With Option, or from an app that only gives copies, the pointer has the `+` of macOS.
- Arrows walk without changing the selection, Space picks, Escape ends. Another order keeps the selection; another folder ends it.
- The bar at the bottom: how many and how large, then Select All, Move to, Group, New Folder, Copy, AirDrop and Trash.
  In the Trash only Select All, Move to, Delete and, in red, Empty Trash. There the bar shows without selecting too,
  with how many items there are and Empty Trash. Right-click on the Trash in the sidebar offers it as well.
- Command-Shift-N makes a new folder at any time.

## Moving and trashing

- By dragging to the sidebar, by the right-click menu, or by key: Command-Shift-M moves, Command-Delete trashes,
  Option-Command-Delete deletes forever, Command-Z undoes.
- A short message says what happened (`beach.jpg → secure`) with an Undo button, and leaves after 6 seconds.
- Folders go as a whole. They are dragged from the main area, or from Finder, to the sidebar: on a folder they move into it, on the Trash they are trashed, on a group
  they are pinned in it, and anywhere else in the list on their own, with a blue line around the list. Move to Trash is also in their menu, and by key when the arrows are on one.
- The sidebar follows a folder that moves. One that is trashed leaves it, and Undo brings both back.
- Disks, the home folder and what macOS makes in it (Downloads, Desktop…) stay where they are, and a message says so.
- Whole folders ask first, with their name and how many files are inside. So do deleting forever, emptying the Trash, and trashing inside a folder with that guard. Files do not: they have Undo.

## Viewer

- Takes the place of the files inside the content panel. The sidebar stays and works: a click there goes to that place.
- Walks the current context only, in its current order, and skips what Strays cannot show.
- Laid out as in Strays 1.3. On top, a round X, the name, and "1 of 22". A round arrow at each side, always at the same place, and none
  where there is nothing more. The arrow keys do the same.
- Below, on the left: size, date, and length or dimensions. On the right, in one capsule with their names: Open, Show in Finder, AirDrop,
  Move to, and Trash and Delete in red. In a narrow window only the icons stay, with their names on hover, and the details leave one by one.
- Video and sound have a bar under the picture: back 15 seconds, play, ahead 15 seconds, the time, and mute.
- Pictures zoom by pinch, double-click, or Command with plus, minus and zero, and move by dragging.
- PDFs are only here in the preview window. They scroll, zoom and select text in macOS's own view.
- What macOS cannot play says so and offers its own app.
- Nothing moves while a file loads: its final frame, and the space for its controls are there from the start.

## Panels

- The files are one panel, with the bar over them and the path under them. A right and a bottom one can lie around it. Each has the corners of a Mac window, 16 points with the same curve (`ROUND_SHELL`), and between them 4 points of the shell show, with nothing in them.
- They lie on the shell: a thin rim, and only an accent of depth. A narrow, faint shadow, never on one another, a line of light inside the top, and a trace of shade inside the other edges. The viewer and the floating sidebar are the same. The bridge paints it all (`ui/plate.blood`, `bridge/strays_plate.m`).
- A label never lies on a button, its own or another: over the row of actions in the viewer and the preview window, inside the window, and beside the buttons, over the name, in a row.
- Labels, messages and a row in the hand lie on plates too. Dark ones have the thin rim; pale ones have a see-through hairline and a small shadow instead, since a grey rim looks like dirt on a coloured shell.
- The shell has its own along the edge of the window: a faint light on the line itself, most above, and a trace of shade inside it. Over a whole screen it has none.
- A panel starts at 40 % of the room. Files keep 400 by 160 points, the right one 240, the bottom one 120. When the window shrinks the panels give way, and get their size back with the room.
- On top of a panel: tabs with icon, name and an X, a `+` with every terminal plugin, for one more, and whatever else is not open yet, and an arrow that puts it away. Putting it away ends nothing. With little room only the tab in front has its X, and it is the last whose name is cut; the others show theirs under the pointer, over the end of the name.
- At the end of the path a button for each panel shows it and puts it away.
- In a narrow panel of files the bar keeps its icons and loses its words, and so does the selection bar. The names show on hover.

### Dragging

- A gap is taken anywhere along it. A short mark fades in under the pointer and is brighter while held. At rest nothing shows.
- Gaps follow the pointer exactly. They hold on within 6 points of the first size and of half, with a tap on a trackpad; Command turns that off. A double-click brings the first size back.
- 60 points past the least size the panel dims: letting go puts it away.
- The corner where the gaps meet goes right for a bottom panel over the full width, or down for a right one over the full height.
- A tab is lifted after 4 points: a card with its icon and name in the hand, and its place dimmed. Where it would land lights up in `BLUE`, thin enough to read through, with a line around it. Where no panel is, the outer third of the files stands for it. A place is left 16 points later than it was entered.
- Let go anywhere else, or with Escape, everything goes back.

### Thin files

- Beside a large page the files are 240 points wide: the search, the switch, a tree with names only, and at the bottom an arrow back with the name of the folder.
- The switch has Files and each plugin that shows in their place, with icon, name and how many changes there are. Files is as wide as its name and the others have the rest. Without room for a few letters only the icon stays. Buttons of plugins are at the right of it.
- With a floating sidebar the window buttons lie on the files, and the search moves under them. Beside them are the button that keeps the sidebar, and the number of open terminals.
- A panel that is there without anything open has the icon of its plugin, the name of the project in `TITLE`, one line of what to do, and a row for each thing that can be opened.
- A message that does not fit in one line here has more.
- A changed file has its name in the colour of the change, with a letter at the end: `M`, `A`, `U`, `D`. On the row that is picked both are in the ink of the row.
- Under the page a panel at the bottom keeps its place, and does not go under the files.

## Code

- A tab for each file, with the icon of its plugin. One that nobody kept has its name in medium, not semibold, and the next file takes its place. A double press keeps it, and so does writing in it. Shift-click on a file opens one more.
- Names of tabs stay whole. With no room the row scrolls with the wheel, cut off at both ends, and a `…` menu has them all. The one in front comes into sight.
- A file that is not saved has a dot in the place of the X of its tab, and the X under the pointer. Without an X the dot lies at the end of the name. Save is in the menu of the tab too.
- A press in the code puts the keyboard there, and Escape gives it back to the files. While it is there every key writes, but for those with Command that the code does not know and Control with a digit. Under the last line there is room to press.
- On top the path from the project on, a switch with `+12 −3`, and Open in the app of the project. The switch is lit while the changes show.
- Code 12 medium in the mono of macOS. Numbers in 11, dimmed, at the right of their column. The file is shown as it is now. A new line has a green ground over the whole width and a `+` beside its number, for people who do not see the colours. Lines that are gone are not written out: where nothing took their place a short red tick lies between two numbers, and the switch says how many. A deleted file has a page that only says so.
- The line that was asked for stands a third of the way down, and is picked.
- The numbers have a column of their own, and the code scrolls beside it with its scrollers. The wheel over the numbers moves the code.
- At the right a map of the file, 104 points wide and 2 for each line, in the colours of the code. New lines have a green ground and gone ones a red tick, and at its edge marks say where in the whole file they are. What is on screen is lit, more under the pointer. Under 460 points of room, and while Markdown shows formatted, there is none.
- Markdown has a button Preview beside the switch, lit while it shows formatted, as in [Preview](#preview): no numbers, nothing about changes, and in a wide panel in the middle, 760 points at most. Each of the two keeps its place. Going to a line shows the text again.

## Source Control

- The branch, and under it how many files changed. Groups Conflicts, Staged, Changed and New, each with its number. In each, regular files come first, then Tests and Hidden files under headings of their own. All headings and all files are on one level, without an indent. A row has icon, name, folder dimmed, `+` and `−`, and the letter.
- At the right of the branch Undo Last Commit… and Refresh. Under it the message, 34 points with a blue rim while it is typed in, and the button, 30 points: blue when it can commit, else a card with dimmed words. A `⌄` at its end opens the other ways. What went wrong is in red under it, two lines at most.
- Under the pointer a row shows its first two buttons in the place of the numbers; the letter stays. The name of a group has them always, dimmed. All that can be done is in the menu of a right-click.

## Names and values

- A page such as that of a `.env`: title, how many there are, the blue button that adds one, a search, and rows of 44 points. Name in 13 semibold with its note or what is wrong under it, value dimmed, and a pencil. The whole row opens it.
- The form takes the place of the list: the fields under each other with their names over them, 600 points at most. With several at once each is one line of name, value and note, with a `−`. Without room the note is left out.
- A field has a rim of 1 point, blue while the keyboard is in it. What an empty one says is dimmed.
- Under the fields: Add Another, or Remove in red, which asks once more in its own place with Remove for Good; what went wrong in red; and Save. Return saves and Escape goes back. No key acts on the files meanwhile.

## Settings

- A window that starts at 620 by 520 points, on the ground of the panel, with a switch General / Plugins at the top. Command-, opens it and Escape closes it.
- A choice of a few is a row with all of them in a switch, 300 points wide: the sidebar in General, and the options of a plugin. Those take the place of the list, with an arrow back; Escape goes back too.
- A plugin has a row of 58 points: icon, name, and under it what it may do and where it is from. At the right a button for its options if it has any, a switch, or a blue Review… while it waits for a yes, and a `…` menu.
- Rows are dragged for the order; the one in the hand has the look of a held tab.
- The question takes the whole window: who it is from, what it may do, one line each with an icon, the command it runs in full, and that a program can read files like any app. What an update may do now and could not before says New. Cancel, and Allow in blue.

## Preview

- For everything that is not media, unless a plugin such as Code opens it: a tab in the right panel, or where people moved it. The files keep the rest, in fewer columns, and the one clicked keeps its height in the window.
- On top the name, size and date, and a button: Open in the app of the folder, Open in its app, or Show in Finder in the Trash. Where it does not fit it is an icon, with its name on hover.
- Text is that of the app, 13 medium, and code 12 medium in the mono of macOS. Only headings in Markdown go to 20, 17 and 15 semibold. Code scrolls sideways, prose wraps.
- Colours for code are in `Tone.code`: violet words, green quotes, orange numbers, blue names, dimmed comments. Each has 4.5 to 1 on the ground, dark and light.
- Media under the arrows is a still picture. Space or a click opens it in the viewer, and closing that comes back here.
- The keyboard stays with the files. After a click in the text, up, down, Page Up, Page Down, Home, End and Command-C are its own.
- In a list, the folder leaves first and then the date when names have no room.

## Terminal

- A tab in the bottom panel, or where people moved it. What runs goes on when its tab moves.
- After a `cd` Strays shows that folder, and the terminal stays where it is with the keyboard.
- Control-` and Command-J show the panel and put it away, but first take the keyboard there. After its menu, a drag or closing a tab the keyboard goes back to it.
- Letters are JetBrains Mono, 12 points, with real bold and italic and the icons of Nerd Fonts, which many prompts use. Those of macOS have no such icons. The ground, the ink and the picked text are ours, dark and light; the sixteen colours are those of the package.
- `stray go`, `stray open` and `stray context` work in it.
- The menu of its tab and of its row starts with what its plugin offers, such as Open Scratch Folder for Claude. Greyed once it ended.
- The `+` opens one more, at the side it was pressed. Open Terminal in the menu of a folder shows the one used last there.
- A shell that ends closes its tab. A command that ends says so under its last line: Return starts it again, Escape closes it.
- In the menu of a folder there is "Open Terminal", "Open Claude" and the rest. More than three have a menu of their own.

## Preview window

- A file opened from Finder, or with View on the live panel, shows in a small window of its own. The rest of the app stays closed, or as it was.
- As large as the picture, within most of the screen, with the same buttons as the viewer. A picture reaches the edges, and the arrows lie over it.
- It walks everything Strays can show in the file's folder, or in the folder that was opened.
- Show in Strays goes on in the main window, among the file's neighbours. A folder that is not in the sidebar opens there for now.
- A folder with nothing to show says so.
- Escape, Space or the red button closes it. If Strays was opened only for this, it quits.
- After its last file goes to the Trash, the window stays for the 6 seconds in which that can be undone.

## Live panel

- Right-click a folder, then Live. "When a file arrives" picks what happens by itself: just show it, open, copy, or move.
- In the middle over the Dock, on the screen the pointer is on, for 12 seconds, or for as long as the pointer is over it. It never takes focus.
- The panel of 1.3, in the material of macOS, light or dark with the system: picture, "Just landed in Downloads", name, size, Open and AirDrop.
- A right-click has the rest: Copy, Move to and Show in Finder. The picture opens the file, and can be dragged out.
- Several arrivals share one panel ("3 files"). Open shows the latest; everything else acts on all of them. After a move, Undo takes the place of AirDrop.

## Welcome

- It opens over the desktop as it is. Fog comes out of the distance, bank by bank, while stray files turn up in it and gather into the icon.
  Nothing to read before that.
- The fog belongs to the desktop: it is thick far away, a little over the middle, and thin in front, where the lower part of the desktop stays in sight. It is a pale
  grey of its own with the colours of what is behind coming through, softened in the distance and sharp in front. No wallpaper is read, so it fits any, moving ones too.
- Words on it are dark, at least 4.5 to 1 even over a black desktop. Skip and the sound switch bring their own dark ground, since they come before it.
- Three steps: what it is, access to the home folder, live folders. Each has one main button; Skip, Escape and the sound switch are always there.
- Access shows its result: each folder gets its check, the files are counted, and the newest pictures appear.
- Live folders shows a small panel receiving a file, over real switches for Downloads and Desktop.
- It ends by clearing from the middle outwards. The main window is there already, full of files, and can be used while the last of the fog leaves.
- One title leaves before the next comes in. Return and Space finish an entrance at once.

## Movement

| What | How | Time |
|---|---|---|
| Open or close the viewer | The picture grows out of its tile, from the square cut to its whole shape, and shrinks back into the tile of the file that is on. That place is empty meanwhile. Ground, name, arrows and actions come and go around it. It turns around where it is. The files take clicks and keys as soon as it starts to leave. Without a tile in sight it only comes a little nearer | 0.24 s |
| Into a project and out of it | The panel with the code slides in or out at the edge of the files, with all that is on it. The files change at once, laid out for their final width. The bar over them is gone at once, and comes back when the panel has left | 0.25 s |
| From one file of code to the next | At once: the one before stays until the next is read, at most 0.3 s | 0 |
| Previous and next | At once | 0 |
| The large preview over the small one | Fades in; the small one stays under it, so nothing gets darker | 0.25 s |
| Zoom by double-click or Command | A spring | 0.25 s |
| Zoom by pinch, moving a zoomed picture | Follows the fingers exactly | 0 |
| Message with Undo, selection bar | Rise a little and fade in; the message also fades out | 0.25 s |
| Check on a picked file | Grows into place, and the file steps back to 96 % | 0.1 to 0.25 s |
| Name under the pointer, pressed buttons | Fade, or at once | 0.1 s |
| Tooltips | Wait, then fade in | 0.3 s |
| Native bar and PDF | Fade with the viewer; a PDF is gone at once when another file takes its place | 0.15 s |
| Preview | The files make room at once, and what it shows fades in; it fades out when it closes | 0.15 s |
| Panels after a drag, a tab let go | Glide to their places | 0.25 s |
| Where a held tab would land, tabs that make room | A spring from one place to the next | 0.25 s |
| A group in the sidebar | Folds and unfolds, and what is under it moves along | 0.25 s |
| Another space, the Trash, or a space just made | The sidebar slides the way they lie in the row; the row stays, the name in it opens and the others make room, and the colours fade | 0.28 s, 0.23 s back |
| Live panel | Fades in as it rises 14 points; leaves twice as fast | 0.28 s, 0.15 s |
| The fog of the welcome | A little in the first 2.4 s, then all of it; at the end it clears | 3.2 s, 2.4 s |

- Springs without bounce, except the check. Nothing grows from nothing.
- Scrolling, the size slider, the selection rectangle, changing folder within the same layout, and grid or list never animate. Neither does a gap in the hand.
- What macOS draws over the canvas moves with the panel it lies on, in the same frame.
- Reduce Motion: only the fades stay. The viewer fades, and panels are in their place at once.

## Notices

- One line that says what is missing and one button that fixes it.

## Writing

- Plain words, sentence case, no jargon. Buttons say what they do.
