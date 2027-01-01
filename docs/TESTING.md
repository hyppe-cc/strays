# Testing

```sh
blood test                 # inner loop
blood check && blood lint  # before closing a stage
./tools/build-app.sh       # signed, sandboxed build/Strays.app
./tools/install-cli.sh     # links the stray command into ~/.local/bin
./tools/release.sh check   # what people would get, from the last commit, with a bundle ID of its own
```

Moving, deleting and cleaning are only ever tested in temporary folders, never on real files.

## Manual checklist

| Check | Expected | Requirement |
|---|---|---|
| Copy an image into a watched folder | Shows in under 200 ms | R-02 |
| Add files with the app closed, then open it | They appear with no visible scan | R-03 |
| Move a file into a guarded folder | It leaves All Files | R-21 |
| Delete inside a guarded folder | Asks first | R-21 |
| Save a file into a live folder with the window closed | Panel shows and the action runs | R-30, R-31, R-32 |
| Play from a search, a folder and All Files | Each walks only its context | R-13 |
| Open Claude in a project and let it change a file | The file shows, and opens in Preview | R-137, R-138 |
| Drag each gap both ways from its very edge, the corner, and a tab to the other panel | What lit up happens, what runs goes on, and no file is picked | R-141, R-142 |
| `cd` into a folder, into a project, and to `/etc` | Strays goes along to the first two and stays for the last | R-143 |
| Quit while Claude works | Asks; afterwards nothing runs | R-139 |
| Deny folder access | Notice shows and its button works | R-06 |

## Results

### Stage 0 (2026-12-25, probe app, sandboxed, temporary folder in Downloads)

| Check | Result |
|---|---|
| File written, app gets the event | 12 to 15 ms in 10 of 10 (one PNG at a time, window idle, panel open after the first) |
| File written, thumbnail uploaded | 52 to 59 ms in 10 of 10 |
| Create, delete and rename with the app closed | All reported at the next launch, before the first thumbnail |
| 6 s, 30 fps, 720p video | 180 of 180 frames bound (unsandboxed and sandboxed) |
| CPU at rest, one window | 0.01 s of CPU time in 30 s |
| CPU at rest, two windows | 0.35 s in 10 s (see D-12) |

Times run from just before the file is written to the line in the app's log, so they do not include the final present to the screen. The first read of
Downloads in the first sandboxed launch took 3.8 s, and 0.03 s in the next one; the cause is not known yet.

## Stage 1 results so far (2026-12-25)

Unsandboxed development build over a temporary folder:

| Check | Result |
|---|---|
| File written until it is in the library | 12 to 14 ms, 10 of 10 |
| File written until its preview is loaded | 27 to 45 ms, 10 of 10 |
| Added, renamed, and turned into a project while closed | All three right at the next launch |
| Idle | 0.03 s of CPU in 10 s |
| First open with 30,000 files | listed and shown within 2 s, 0.27 s of CPU |
| Opening again with 30,000 files | 0.21 s of CPU, nothing listed again |
| Memory with 30,000 files | 160 MB at rest, 230 MB after long scrolls |
| Unreadable folder | The notice names it and offers Allow |
| Window in Spanish | All texts translated |
| Library of 100,000 files | build 23 ms, load 8 ms, filter 6 ms, search 3 ms |

## Stage 2 results so far (2026-12-25)

Real app over temporary folders. The sandboxed runs used one inside Downloads:

| Check | Result | Sandboxed too |
|---|---|---|
| Pin and guard a folder, reopen the app | Both kept | |
| Move to the guarded folder | Leaves All Files and search; a taken name becomes `photo-01 2.png` | yes |
| Trash in the guarded folder | Asks; "no" leaves the file alone | |
| Trash and undo | Back in place, one file and five at once | yes |
| `.strays` written while open | The included file shows at once, and leaves when the rule goes | |
| Idle | 0.01 s of CPU in 10 s | yes |

## Stage 3 results so far (2026-12-25)

| Check | Result | Sandboxed too |
|---|---|---|
| File lands in a live folder, window open or closed | Panel shows | yes |
| Automatic move, then Undo from the panel | Moved once it stopped growing; put back, and not moved again | move only |
| Rename in a live folder; add while the app is closed | No panel | |
| Background use, window closed, no panel | 0.05 s of CPU in 16 s | yes |

## Stage 4 results so far (2026-12-25)

Real app over temporary folders, driven by made-up clicks and keys unless it says otherwise:

| Check | Result | Sandboxed too |
|---|---|---|
| Slider, search, grid or list, sort | Each does its job; the slider resizes and the window stays | |
| The slider with the system pointer, fast and slow | It resizes and the window stays. The earlier fix failed this same check | |
| The empty strip with the system pointer | A drag moves the window, a double-click zooms it. An instant drag, faster than a hand, does nothing | |
| Buttons of the viewer, on the same strip | Still work | |
| The end of a scroll, with system wheel events | Two more turns past the end change neither the position nor the name under the pointer | |
| The end of a scroll, with the owner's mouse | The position goes back about 180 points and returns, several times. The owner confirmed that it is the mouse | |
| Open, pin, close and Clear a temporary folder | All work | |
| Click a photo, video, PDF | Opens in Strays; the video plays; the PDF turns pages by key, and Escape closes it | |
| Click a `.md` file | Opens in the default app | |
| A video macOS cannot play | Says so and offers its app | |
| A file opened by macOS, app closed | Only the preview shows; 0.01 s of CPU in 10 s | yes |
| The same with the main window open | The preview takes the new file and the main window stays as it was; 0.3 s of CPU in 10 s with both open | yes |
| The app opened by itself, also after a preview | The main window shows | yes |
| Picture, video and PDF in the preview | The window opens at the picture's size; the video plays; the PDF scrolls | |
| `stray FOLDER`, app closed | The preview shows 8 of 8 files, those in folders inside too; the main window stays closed | yes |
| `stray FILE`, app closed and open | Starts at the file, with its neighbours | yes |
| `stray -a FOLDER` and `stray -a FILE`, app open | The folder opens for now; the file shows in the viewer | yes |
| Open the app again after `-a` | The folder can still be read; one deleted meanwhile is gone from the sidebar | yes |
| 22 kinds of picture, video and sound in one folder | All show or play, but an `.avi` whose codec macOS lacks has no picture. `.webp`, `.jxl` and camera files were not tried | yes |
| Idle with the preview of a folder | 0.00 s of CPU in 10 s | yes |
| Trash from the preview, then Command-Z | The file goes and comes back. Without undo the window closes by itself and the app quits | |
| Red button, Escape | Close the preview; the app quits if it was opened only for it | |
| Show in Strays | The main window opens on the same file, among its neighbours | |
| A click on a file, then on a folder in the sidebar | The viewer fills the panel; the folder shows its files | |
| Trash without permission | Says how to allow it | yes |
| The default-app menu item, and the slider with a mouse | The owner said they are good | yes |
| Trash with permission | The owner said it is good, and macOS logged no refusal in that run. Its contents were not seen in a test | yes |
| Delete folders in the Trash, and Empty Trash | Asks, then they are gone; what a link points to stays. In a temporary Trash; the real one is for the owner to try | |
| Home, over a sample home folder | Shows loose files and those in every folder but `Library`; All Files stays the same | |
| An app making itself the default | Works, with a throwaway app and a made-up file type | yes |
| Pick by click and by rectangle, with real clicks and drags | Picks what it should; nothing opens | |
| A rectangle held past the bottom | The list moves to its end and everything on the way is picked | |
| Group two files, then undo | Moved into the new folder, which shows in the sidebar; undo puts them back and removes it | |
| Move to, from the bar | Its menu opens at the button, and choosing a folder moves the picked files there | |
| Trash from the bar, then undo | The file goes and comes back | |
| The question for a name | Typing replaces the suggestion; Return creates and Escape cancels, 6 times each. At first Escape did not cancel | |
| The viewer among a note, a spreadsheet and an `.mkv` | Skips all three: 22 of 25 files | |
| Select, in Spanish, as grid and as list | Everything fits | |

Made-up wheel events never reach the app, and made-up drags cannot move a window. Those two need the system pointer:
set `STRAYS_HERE` to keep a scripted window in view, and use it by hand or with computer use.
With `X/Y/W/H` as its value, the window also goes there with that size, which is how it is recorded.

### The welcome and movement (2026-12-25, scripted, sample folders)

| Check | Result |
|---|---|
| The whole welcome, in English and in Spanish | Everything fits; the count and the checks match the folders |
| Its switches | Set Downloads and Desktop live; saved, and the welcome does not come back at the next launch |
| Skip | Leaves live folders as they were |
| Inside the sandbox | Runs from start to end and opens the main window, with empty folders and a scripted answer. The real macOS question for the home folder was not tried |
| Reduce Motion, forced | Only fades, in the welcome and in the viewer. Not tried with the system setting |
| A photo, a video and a PDF opened and closed, from the grid | Filmed: each fades in and out whole, and the native bar with it |
| Reopen right after closing | By a unit test only, not with real clicks |
| The viewer in English and Spanish, and the preview window | Every action fits with its name. The narrow form, with icons only, has only a unit test |
| AirDrop on a tile, with a real click | Asks for that file; scripted runs print it instead of opening AirDrop |
| The nebula | Filmed from its birth to the full screen, and behind the three steps, where all the text can be read. Filmed again over a pretend desktop with a white and a dark window, since a picture of the window alone does not show what is behind. With Reduce Motion it is still. About 10 % of one CPU core while it moves; the GPU was not measured |
| Mute and 15 seconds, by ear | not checked |
| Folding a group, dragging a folder into a group and out of one, a new group by right-click | With real events, filmed, over sample folders. The order was saved |
| A group with a real folder | Made in a sample Downloads through the script, which does not open the question. The question itself was drawn on its own, with its box ticked |
| Undo, with a real click | The message answers 12 ms after the button is let go |
| Live panel | Filmed over a pretend desktop, dark and light: centred to the point, 6 points over the Dock, gone after 12 s. Pressed by script: Open, AirDrop, Undo, Close, and Copy from its menu. Dragging its picture, and staying under a real pointer: not checked |
| CPU at rest | 0.01 s in 20 s |
| Sound of the welcome, small screens, Reduce Transparency | not checked |

### Fog in the welcome (2026-12-26, scripted, sample folders)

Filmed on a second screen over a pretend desktop: a photo with a white and a dark window, and black with the same two.
All three steps can be read; over black the line at the bottom has 4.6 to 1 and the one under the name 6.7. The fog clears onto the main window.
With Reduce Motion it is there at once and does not move. `STRAYS_OTHER_SCREEN=1` with a script that starts with `welcome` shows it whole on the other screen.
Not checked: a real first launch, Reduce Transparency.

### Spaces and the emoji picker (2026-12-26, scripted, sample folders)

| Check | Result |
|---|---|
| Make a space, fill it, go back and forth with the side buttons and Control-1 | Each comes back to the folder it showed. The buttons were made-up events; a real mouse was not tried |
| Open the app again, with another computer name | It opens in the same space, with its icons and groups. The name of the first group has only a unit test |
| A file dropped into a live folder of a space that is not on screen | The live panel shows it |
| Guards of a space that is not on screen | By unit tests only |
| More spaces than fit | The row shows the four around the one on screen, by unit tests |
| The picker for a space and for a group, with real keys: search, arrows, Return, Escape | Works; 🇲🇽 and 🧑‍💻 are drawn whole in the sidebar |
| The picker over the question for a name | Works by click and by keyboard, in a small program of its own around the same code. The whole question was not seen on screen |
| The picker inside the sandbox | Changes the icon |
| Menus of a space, of the row, of a group and of a folder; the first two in Spanish | Everything fits |

### New spaces and themes (2026-12-26, scripted, sample folders)

| Check | Result |
|---|---|
| `+`, New Space, a name with real keys, Return | The form comes up with the keyboard in the name, and makes the space. Also in Spanish |
| The editor, by click and drag: swatches and their pages, wheel with the arrows, opacity, noise, dark, `+`, `−`, the button that takes it off | Each changes the shell at once |
| The code of the colour: `#ff8800`, `3af`, `zz` | The first two are taken, the last changes nothing |
| A theme in the first space, none in the second | The second has the same, also in the form for a third. After its own is taken off it goes back |
| Open the app again | The themes are there |
| Control-1 and Control-2 from the files, the search field and the name of the form, with the letters a keyboard sends | They go to the space |
| Control-1 and Control-2 between two themes, and the form opened and cancelled, filmed each 30 ms | The sidebar slides left to the later and right to the earlier, and the row of spaces stays. With `STRAYS_CALM=1` it changes in one picture |
| Home, a folder in it, one inside that and back, by click, Return and Command-Up, in grid and list, on sample folders | Folders on top and every file below; an empty folder and one made meanwhile show, a project does not. Also while selecting, searching and in Spanish |
| Show in Finder on a folder card and on a file, sample folders; the same call from a small sandboxed app | Finder opens the folder itself, and for the file the folder it is in. Sandboxed it works for folders the app may read |
| Words on 216 colours at full opacity, automatic, light and dark | Always over 4 to 1, by a unit test |

A click in another app closes the picker, as with any popover, so a scripted run needs the keyboard for itself.

### Menus, the row and the Trash (2026-12-26, scripted, sample folders)

| Check | Result |
|---|---|
| Create Space, filmed, in Spanish and with a theme | The form slides out to the left, the new space comes in, and its name opens in the row |
| Back from the first space, then forward, filmed | The Trash slides in from the left with its name open; the space comes back |
| The menus of the `+`, a folder with what it has beside it, a file, and Sort by | Each has only its choices and does what was chosen; the tail points at the button |
| Keys in a menu | Down, right, left, Escape, and down with Return, which made a new space |
| The menu of the live panel, over another app | Opens above the panel; a press in another app closes it, and Copy works |
| A press outside, and one in another app | Only closes the menu. With freed memory overwritten, no crash in three runs of three menus |
| Someone else using the Mac during a run | A press anywhere closes the menu, so a script may miss its choice: run it again |

### The bar and the popovers on macOS 27 (2026-12-28, scripted, sample folders)

| Check | Result |
|---|---|
| List, then grid, in the switch of the bar | Neither did anything: its frame was 0 points high. Both work now |
| Emoji: search with keys sent to the window below, as macOS 27 does; a press on the best answer; down and Return | The search heard nothing, and the press did nothing. All work now |
| The code of a colour in the editor of a theme, the same way | `3af` is taken |
| The bar in light, dark, with Select on, beside a right panel, and gone in the viewer | Each button has its line, and none stays behind |
| Real keys and a real mouse, accents of two keys, macOS 15 and 26 | Not tried |

### Every file, Media Only and names of spaces (2026-12-26, scripted, sample folders)

| Check | Result |
|---|---|
| Media Only on and off in All Files, with notes, code, an app and a half download among the photos | On, 16 photos; off, everything but the half download and `node_modules`, the app as one file |
| A project opened with it on | Its pictures show; a folder with only code says it hides 1 file, with Show All Files |
| The bar at 1120 points, and at 900 in Spanish | The name of the switch shows, and at 900 only its icon; nothing overlaps |
| In a light space | The switch did not show when lit: white on white. It is grey now |
| Double press on a space, type, Return | The name takes the row, and the new one is there after |
| Press on the icon while typing | Did nothing: the row was gone before the press came up. It opens the picker now |

### Projects (2026-12-26, scripted, sample folders)

| Check | Result |
|---|---|
| A folder with a project with `composer.json` and `.git`, one with `package.json`, and a plain one | Two ribbons and one plain card. Only the files outside projects show, there and in All Files |
| The tree folded and unfolded, dark and light | `.env`, `node_modules` and `vendor` dimmed, `.git` not there |
| A file and a folder made in it while it is open; `.git` made in a plain folder | Both show; the folder gets its ribbon and its files leave the page |
| Open With, chosen on a project | One line in the `.strays` of the folder around it, and nothing in the project |
| A click on `composer.json` | Opened in the app named (the script only says so). Since the reader it shows there |
| 30,000 files in projects | A page is made again in 1.3 ms at most, a search in 2.3 ms |
| Open in Visual Studio Code from the sandbox, with a small signed app that has the same code | A sample project opened in it; an app that is not there is refused. The menu of the real app was only tried up to the choice |

### Reader (2026-12-26, scripted, sample folder)

| Check | Result | Sandboxed too |
|---|---|---|
| `.md`, `.php`, `.pdf`, `.docx`, `.csv`, `.zip` and a photo, at 1120 points | Each as in the design; the file under the arrows is the one shown | yes, at 900 points |
| Markdown with front matter, lists, tasks, a quote, code and a table | Formatted. The first try had quotes one letter wide and the ground of code up to the edge | yes |
| The smallest window, in a light space, in grid, list and tree | The button is an icon, and the folder and the date leave the list | dark, in grid |
| Click in the text, Page Down twice, Escape | Scrolls 560 points each; Escape closes it and the files have the keyboard | yes |
| The open file changes on disk while scrolled down | The new text is there, at the same 680 points | yes |
| Space on a photo in the reader, then Escape | The viewer, and back to the reader | yes |
| `QLPreviewView` | Works without the sandbox; in it never finished loading, see D-128 | no |

By hand it is left to try: scrolling with a trackpad, selecting and copying, the links, and a file still in iCloud.

### Terminal and plugins (2026-12-27, scripted, sample project)

| Check | Result | Sandboxed too |
|---|---|---|
| Shell in the folder, `stty size`, `STRAYS_FOLDER`, the tools of the person, the network | Right, and outside the sandbox | yes |
| Claude starts, asks about the folder, ends, starts again with Return | Works | yes |
| `vim`: write and save; a file made in the shell | It shows in the tree by itself | yes |
| Letters with accents, through the text input of macOS | `á ñ` arrive, and macOS is told the place of the cursor | no |
| Control-C, `exit`, codes of what ended | Right | no |
| Command-Backspace, Command-A and Command-Z with a file picked | Nothing happens to the file | no |
| Several lines to paste, a busy tab to close, quitting while something runs | Each asks; no leaves all as it was | quitting |
| `yes` without end | 22 % of a core, and Control-C stops it at once | no |
| A Powerlevel10k prompt, icons of Nerd Fonts, bold, italic | Boxes and plain letters at first; right since the terminal has its own font | no |
| At rest with two terminals open | 0 to 0.6 % | no |
| Dragging the line, the `+`, the menu of a folder, a `plugin.json`, a light space, 900 × 520 in Spanish | As in the design. The first try of the drag ran away, and after the `+` letters went to the files; both fixed | no |
| Closing a tab whose program still says something | It hung while ending, and its helper outlived Strays; since the fix it is gone, 2 of 2 | no |
| Strays killed with a shell and Claude open | Nothing is left | yes |
| A bundle made with `TERMINAL=0` | No plugins in menus, path or keys | no |

### Plugins outside and rows in the sidebar (2026-12-27, scripted, sample folders)

| Check | Result | Sandboxed too |
|---|---|---|
| `cd inner`, `cd ../../demo/src`, through the program of Terminal | Strays goes along, the terminal stays in front with the keyboard | yes, the first |
| That program killed between the two | The next `cd` starts it again and is followed | no |
| Three terminals and Claude, one with `sleep` in it | A row for each; the dot on the busy one | no |
| A row dragged over the divider with real mouse events | Pinned, with the blue line where it lands | no |
| The cross on a busy one | Asks with the name of its folder; no keeps it | no |
| Quit with a pinned one, open again | Dimmed; one press goes to its folder and starts it | no |
| At rest with one terminal and its program | 0.10 s of CPU in 10 s. Strays 143 MB, helper 11 MB, the program 2 MB | yes |
| After quitting | Nothing is left | yes |

### Pages, Code, Source Control and Settings (2026-12-27, scripted, temporary projects)

| Check | Result | Sandboxed too |
|---|---|---|
| Files opened from the thin tree, eight tabs, the gap dragged out of it, at 1120 points; two at 1512 | The code has about 80 % at 1120. Everything comes back after the drag; the tab in front went out of sight, fixed | no |
| A file changed from outside, a commit | Colours, letters and numbers follow | no |
| A project opened, no file yet; Files and Source Control in the switch; a changed file opened from there, at 1120 and 900 points, English and Spanish | Sidebar, files of 240 points and the panel with what can be opened. The layout does not move | no |
| A floating sidebar: the edge, back over the code, over the full bar of a folder, dark and light | Over the code it stayed out, as the canvas hears nothing of the pointer there; fixed. The bar and the code end where it does | no |
| The same as a card, over code, dark, and with a theme of two colours | The panels stay where they are. The button is at the same place out, away and always open | no |
| A terminal dropped on another, and a folder on another, with scripted mouse events; the name typed | The row under the hand lights up, and the group is there with its name to type over | no |
| Seven tabs in a window of 900 points: each pressed; the X of one behind | They were dead whenever the `…` menu was there: the wheel of the row was heard by the last tab, as wide as the head. Fixed | no |
| A licence and a line of 120 letters in a panel of 420 points | The first lay under its numbers. Fixed: it wraps beside them, and changed lines are lit to the end of the panel | no |
| A line longer than the panel, scrolled sideways by selecting, before and after 2026-12-28 | Before, the code showed through the numbers. Now it ends beside them | no |
| Files dragged with the system pointer to a test window that reads them, and takes only drags that allow Link: from the tree, Source Control and the grid. Before that, without asking for Link, also a folder and the picture in the viewer | All arrived and could be read. Chrome and Transporter themselves were not tried | yes, but the folder |
| Into a project, out of it and in again with a file open, one file after another, filmed every 16 ms before and after | Before: a cut, ghosts of the bar and of the code for 0.15 s, folders that jumped, black between two files. After: steps of one glide; the code stays within 16 points of its panel coming in, and a little ahead of it going out. With Reduce Motion one frame, without ghosts | yes |
| The viewer opened by a click and closed by its X, a small and a large picture, and one reached with the arrows, filmed | It grows out of its tile and goes back into its own. With Reduce Motion it fades. The first try had bars at its sides and the tile twice; both fixed | yes |
| A changed file with lines taken away, replaced and new, and a deleted one, opened from Source Control | The file as it is now: new lines green, one tick where a line is gone. The deleted one only says so. Not tried: a tick after the last line, and a light theme | no |
| A changed `README.md` with a table, tasks, code and a picture: opened, scrolled, Preview, and back | Code with numbers and changes; formatted without the line that is gone; back at the same line | no |
| A `.env` opened, one edited and saved, a whole `.env` pasted as a key and saved, a key that is there already, one removed, dark; the list in a light theme (2026-12-28) | On disk only those lines changed, with their quotes, comments and permissions. The paste was given by the script, not from the real clipboard. Not tried: the form in a light theme, and long values in a narrow panel | no |
| Connecting to the socket of `stray` and hanging up at once, until it refuses, with a terminal open | The helper and the terminal stay. Before the fix they ended | no |
| The options of Code and of Source Control, and Always open / Floating in Settings | Each counts at once, and Escape goes back to the list | no |
| A repository with 10,000 changed files | Listed, coloured and scrolled. At rest 0.1 % of CPU; Strays 151 MB, Source Control 12 MB | no |
| A PHP file of 2 MB, 48,000 lines, opened at line 20,001 | It hung at first, see D-165. Now it is there within a second, at that line. At rest 0.3 %; Strays 207 MB, Code 45 MB | no |
| A light theme in Spanish, dark in English: the window, Settings and the question | As in the design; long lists of rights are cut | no |
| Adding from a folder and from a Git repository on disk; no; yes; update; remove | A no leaves nothing. An update says New at what it may do now. Removing goes to the Trash of the test | no |
| A file of a plugin changed after the yes, while Strays runs | It does not start, a message says so, and Settings has Review… | no |
| A plugin in Python with a page | Shows | no |
| `stray context`, `go`, `open FILE:LINE` in a terminal; `/etc`; a missing file; from a terminal out of sight | The first three work in 0.03 s, the others say why not. The socket can be opened only by the person | `open` |
| After quitting | No process and no socket is left | yes, the processes |
| A bundle made with `TERMINAL=0` | No helper, plugins, fonts or `Resources/bin` in it. The app was not opened | no |
| Source Control in a temporary repository: a message typed, Command-Return, a hook that refuses, Return in the message, undo, stage, revert, delete, and both menus; dark, and light in Spanish (2026-12-29) | The commit is there; the reason of the hook is in red and nothing was lost; undone, the message was back. Reverted and deleted files were in the Trash, and were taken out again. The questions were answered by the script. Not tried in the app, only in tests: amend, a conflict, a merge | commit, revert and delete |
| The map: a file of 1,800 lines pressed and dragged, one of 2 MB, dark and light (2026-12-29) | It goes where it is pressed. The large one took about two seconds of work over the first ones, then 0.0 % at rest and 207 MB. Hidden and shown in the options of Code, the open file follows at once. Not tried: the wheel over it with a real mouse | no |

Not checked: a file dragged to the edge of a floating sidebar, buttons of a plugin in the native bar (by unit tests only), a real Git server, plugins built for Intel, `git` LFS and `autocrlf`, windows of 1800 points and more in the app (by unit tests only), and a tab let go, filmed.

Tests build with `PLUGINS_HOME=path ./tools/build-app.sh`: plugins are then read from there, their Trash is there, and Git may clone from the disk. `tools/release.sh` never sets it.
`settings` opens the window, `config:STEP` acts on it, `review:ID`, `agree`, `agree:no`, `update:ID`, `remove:ID` and `clone:URL` do what its buttons do. `say` prints the pages and the plugins too.

By hand it is left to try: an accent with two real keys, selecting with the mouse, Command-click on a link, Control-click on a path outside every folder of Strays, the wheel, and Claude at work for a while.

### Writing in code, and pasting in terminals, 2027-01-01

All on sample files in a temporary folder, in the app, with real key events unless it says otherwise.

| What | How it went |
|---|---|
| A letter, Return and words, then Command-S, in a link to a file with Windows line ends | The dot came and went, the file had the new lines with their line ends, and the link is still one |
| Another program wrote in the file meanwhile, then Command-S | It asked. Cancel kept what was typed and the file, and Reload showed the file |
| The X of the tab with something typed | It asked. Cancel kept the page, and Save wrote the file and closed it |
| Quitting with something typed | It asked, and waited |
| Undo after saving | The text went back, with the dot again |
| A copied picture, and files with blanks and brackets in their names, pasted in a shell after `file` | Each was found and read |
| The same in Claude Code, without sending it | `[Image #1] [Image #2]` |

Files are never written by these runs outside that folder. Undo of a new file or a copy uses the real Trash of macOS, so scripts leave it out.

## Scripted runs

`STRAYS_ROOTS` (folders separated by `:`), `STRAYS_HOME`, `STRAYS_TRASH` and `STRAYS_SUPPORT` point the app at temporary folders.
`STRAYS_SCRIPT` runs one step per second and can save pictures of the window; see `dev/script.blood`.
`film:PATH>COUNT/MS` takes COUNT pictures of what moves, one each MS, and names them after the real milliseconds; `introfilm`
films the welcome and `panelfilm` the live panel. `panel:PATH` takes a picture of it, `paneltap:X/Y` presses on it and `panelmenu:X/Y` right-clicks it. Start it one step before what it should see. `slowdrag:X/Y/X/Y` drags for a second, `hold:X/Y/X/Y` does without letting go and `lift:X/Y` lets go (the real mouse is kept out from then on: without that it moved what was held), `righttap:X/Y` opens a menu. `dropfiles:X/Y/MASK>PATH+PATH` lets files go there as from another app, which allows copying with MASK 1 and also moving with 17, and `holdfiles:` holds them there. `slidetabs:N` scrolls the tabs at the right.
`typecode:TEXT` writes in the code at the right, `typecode2:` in that of the panel below; `<enter>`, `<tab>`, `<out>`, `<back>`, `<end>`, `<all>`, `<undo>`, `<redo>` and `<save>` do that. `cmd:s` is the key. `copypicture:PATH` and `copyfiles:PATH+PATH` copy to a clipboard of the test, for `cmd:v` in a terminal. Before a question with several buttons, `name:` says which one to press. `welcome` opens the welcome,
`welcomepress` presses its main button, `welcomeswitch:N` a switch and `welcomeskip` Skip. `STRAYS_CALM=1` behaves as Reduce Motion.
`newspace` opens the form for a space, `type:TEXT` writes its name, and `createspace` or `cancelspace` end it. `space:N` goes to one counting from 0, `addto:PATH>ID` adds a folder to one, and `dropspace:ID` removes it. `namespace:ID` types the name of one, and `media` or `media:off` sets Media Only. `unfold:PATH` folds or unfolds a folder of a project, and `steps:PATH` one of the sidebar. Open in an app only prints what it would open.
`ctrltap:X/Y` presses with Control, as on a path in a terminal. `cmdkey:126` is Command with the key of that code, here Up. `back` and `forward` press the side buttons over the sidebar, `back:600` that far from the left, and `ctrl:1` is Control-1. `spaceicon:ID` and `groupicon:ID` open the emoji picker; then `emojitype:TEXT`, `emojikey:CODE`,
`emojitap:X/Y` and `emojishot:PATH`. `STRAYS_MAC` is the computer name to pretend.
`theme:ID` opens the editor of a theme; then `themetap:X/Y`, `themedrag:X/Y/X/Y`, `themetype:TEXT`, `themekey:CODE` and `themeshot:PATH`. `settheme:0+600+150+e5a3c0` sets the
one of the space on screen: look, opacity and noise of 1000, and its colours.
`nextmenu:N>PATH` waits for the next menu, lights row N counting from 0 with the lines, takes a picture and chooses it; N of 99 is a press in another app, and without a PATH there is no picture.
While a menu is open: `menushot:PATH`, `menutap:X/Y`, `menukey:CODE` and `menutype:TEXT`.
`floatside` lets the sidebar float, `floatside:out` brings it out while the pointer allows it; with `newspace` it stays out.
`plugin:ID` runs a plugin in the folder on screen, `plugin:ID@right` in that panel, `turnpane` and `turnpane:right` show or put away a panel, `endtab` closes the tab in front, `torun:KEY`, `pinrun:KEY` and `endrun:KEY` do what the rows in the sidebar do (`ttytext` lists the keys), and `ttytext` prints what the terminal shows.
`compose:á` types as two keys would, `ctrlkey:CODE` and `optkey:CODE` press a key with Control or Option. `cmd:v` in the terminal pastes the text of `name:`, where `\n` is a new line.
`STRAYS_DOTS` is a folder with a `.zshrc` for the test, so nothing is written in the history of the real shell. Give one always.
A click on a video macOS cannot play opens it in its own app, so keep those out of the sample folders.
The sandboxed app cannot read a temporary folder by itself. Hand it over, as `stray -a` does: `open -n -a /full/path/Strays.app FILE FOLDER /full/path/Strays.app/Contents/Resources/in-app`.
Pictures show the window as macOS draws it, native controls included. The window waits at the edge of the screen,
and the log says when it moves. A script that starts with `open:PATH` begins as Finder would, and `peeked:` before a step sends
it to the preview window. The Trash is the real one: undo what a script throws away.

A test copy of the app with another `BUNDLE_ID` is new to macOS, which asks for each folder, and the window waits for the
answer. Point it at sample folders with `open --env STRAYS_ROOTS=…`.
