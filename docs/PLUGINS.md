# Plugins

Strays has the files, the panels, the sidebar and the drawing. What runs in the panels and beside them are plugins, which are not part of it:
they are folders with a `plugin.json`, and know Strays only by what is on this page. Five come with Strays, in [`plugins/`](../plugins):
Terminal, Claude, Code, Source Control and Environment.

There are two kinds, and one can be both:

- **A command** in a terminal. Anything made for a terminal can be one, and it needs to know nothing about Strays.
- **A program** that talks with Strays, in any language. It hears where people are, goes to folders, shows pages, opens files and adds rows to the sidebar.

Plugins are in the download from GitHub and Homebrew, not in the App Store version.

## Adding one

In Settings (Command-,), under Plugins: from a folder, or from a Git address (`https://`, `ssh://` or `git@host:path`). Strays shows what it is and what it may do,
and nothing of it runs or stays before you agree. It must come ready to run: nothing is built or installed.

- You can also put a folder in `~/.config/strays/plugins/` yourself. It shows in Settings, and waits there for your yes.
- The yes is for those files. **When any file of the plugin changes, Strays asks again**, so a plugin must not write in its own folder. Its place for that is somewhere else in the home folder.
- One from Git stays at the commit you saw. Update in its menu gets the new one, marks what it may do now and could not before, and asks.
- The switch turns one off: its pages and rows go. Terminals that are open stay until you close them. Remove puts it in the Trash.
- Drag the rows for the order in menus. It also says who opens a file when several can.

## A command

A folder with a `plugin.json` in it:

```json
{ "name": "Source Control", "icon": "arrow.triangle.branch", "run": "lazygit", "for": "projects", "panel": "right" }
```

This one needs [lazygit](https://github.com/jesseduffield/lazygit), which you install yourself.

| Key | What it says | Without it |
|---|---|---|
| `run` | It opens terminals, and this is what runs in them, as you would type it. `""` is your shell | It opens none |
| `start` | What opens one more of its terminals, in Actions and on its row when it is pinned: `{ "title": "Open Terminal", "es": "Abrir terminal" }`. Say what it does, as on a button | "Open" and its `name` |
| `program` | The program that talks with Strays, by its path inside the folder | It has none. One of the two is needed |
| `may` | What the program asks for, see below | Nothing but to know where you are |
| `name` | How it is called in menus and on its tab | The name of its folder |
| `id` | The name of the folder it gets when it is added: small letters, digits, `-` and `_` | From the folder or the address |
| `icon` | A symbol of macOS, by its name in the SF Symbols app | A piece of a puzzle |
| `for` | `projects`, or `folders` for any folder | `folders` |
| `needs` | Names such as `[".git"]`. It is offered only where one of them lies, there or in a folder around it | It is offered everywhere |
| `panel` | `right` or `bottom`: where it opens. Once you drag its tab to the other one, that counts. `files`: in the place of the files, by the switch over them | `bottom` |
| `open` | `always`: in each folder it is for, its panel at the right is there before anything is open in it. `asked`: only with a page | `asked` |
| `options` | What people can choose about it, see [Options](#options) | None |
| `actions` | What the menu of each of its terminals offers, or that of Actions in the sidebar, see [Actions](#actions) | None |
| `size` | How large its pages start: up to 1 a part of the window, else points. Once you drag the gap, that counts | As any panel |
| `files` | `thin`: beside its pages the files are a thin tree | They stay |
| `opens` | Which files it opens, see below | None |
| `order` | Its place in menus, small numbers first, until you drag it in Settings | 100 |
| `api` | The version of the API it was made for. There is only 1 | 1 |
| `off` | `true` leaves it off until you turn it on in Settings | `false` |

A folder called `terminal`, `claude`, `code` or `source` changes the one that comes with Strays, and only in what its file says. `{ "run": "claude --continue" }` in `claude/`
goes on with the last conversation. `{ "run": "fish" }` in `terminal/` opens another shell. What only changes how it looks counts at once. What makes something else run,
or lets it do more, waits for your yes, and until then ours stays as it is.

If a file cannot be read, Strays names it and goes on without it. A command of more than 400 characters, or with characters that hide what it says, counts as one that cannot be read.

A command gets this:

- Your login shell runs it, so it has your `PATH` and your settings.
- It starts in the folder on screen, or in the root of the project.
- `STRAYS_FOLDER` is that folder, and `STRAYS_FILE` the file under the cursor when it started, if there was one.
- `TERM` is `xterm-256color`, with all colours, and `TERM_PROGRAM` is `Strays`.
- The command `stray` works in it, see [From a terminal](#from-a-terminal).

The `+` of a panel opens another one beside those that are there, each with a number. Each has a row in the sidebar, see below. It goes on while you are elsewhere, until it ends, you close it or you quit Strays.

## A program

Strays starts it when it is first needed, once, and it runs until Strays quits. They talk in [JSON-RPC 2.0](https://www.jsonrpc.org/specification):
each message is one line, on its standard input and output. When its input ends, Strays is gone, and it should end too.
What it writes to its standard error goes to `~/Library/Logs/Strays/ID.log`.

This one takes Strays along when you type `cd`, which is all that the program of Terminal does:

```python
#!/usr/bin/env python3
import json, sys

for line in sys.stdin:
    said = json.loads(line)
    if said.get("method") == "terminal.moved":
        at = said["params"]
        print(json.dumps({"jsonrpc": "2.0", "method": "navigate.open", "params": {"path": at["folder"], "bring": at["page"]}}), flush=True)
```

```json
{ "name": "Shell", "run": "", "program": "shell.py", "may": ["navigate"] }
```

This one shows a page:

```python
#!/usr/bin/env python3
import json, sys

def say(method, params):
    print(json.dumps({"jsonrpc": "2.0", "method": method, "params": params}), flush=True)

for line in sys.stdin:
    said = json.loads(line)
    if said.get("method") == "plugin.open":
        say("page.open", {"id": "hi", "title": "Hello"})
        say("page.set", {"id": "hi", "tree": {"title": "Hello from Python", "rows": [{"id": "a", "title": said["params"]["folder"]}]}})
```

```json
{ "name": "Hello", "icon": "face.smiling", "program": "hello.py", "may": ["pages"], "panel": "right" }
```

In Blood, [`plugins/kit`](../plugins/kit/kit.blood) has the loop and the messages. A package that uses `diff`, as Code does, needs the grants that are in
[`plugins/code/package.blood`](../plugins/code/package.blood).

### What Strays tells

| Message | When | With |
|---|---|---|
| `hello` | First of all | `api`, `context` as below, and `options` |
| `options.changed` | You chose something about it in Settings | `options` |
| `bar.pressed` | You pressed one of its buttons over the files | `id` |
| `context.changed` | You are somewhere else, or picked something else | The context |
| `plugin.open` | You chose it in a menu or the `+` | `folder` |
| `file.open` | You opened a file that it can open. **It waits for the answer**, `true` or `false` | `path`, `project`, `line`, `glance` |
| `page.shown`, `page.closed` | You brought one of its pages to the front, or closed it | `id` |
| `row.opened` | You pressed a row of a tree | `page`, `row` |
| `row.act` | You chose one of the `acts` of a tree, after its question if it has one | `page`, `row` (`""` for one over the whole list), `act` |
| `page.send` | You sent the text of the field over a tree. **It waits for the answer**, see below | `page`, `text`, and `act` when you chose another way of `more` |
| `page.edited` | You typed in a page of code with `edits`, and then stopped for 150 ms | `id`, `path`, `text`, `rev` |
| `page.save` | You saved it. **It waits for the answer**, see below | `id`, `path`, `text`, `stamp`, `over` |
| `fields.save` | You saved the form of a page with fields. **It waits for the answer**, see below | `page`, `rows` |
| `fields.remove` | You removed one there. **It waits for the answer** | `page`, `id` |
| `fields.pasted` | You pasted text with lines, or with a `=`, as a name. It can answer with `page.fill` | `page`, `text` |
| `changes.shown`, `changes.hidden` | You pressed the switch for the changes over code | `id` |
| `changes.changed` | Someone said what changed in a project. Only with `changes.read` | `project` |
| `changes.before` | Someone wants to know how a file was. **It waits for the answer**, see below | `path` |
| `files.changed` | Files changed in the project on screen, at most twice a second | `paths`, or none when there are more than 200 |
| `repo.changed` | Another commit, branch or index in it | `project` |
| `terminal.moved` | The shell in one of its terminals went to another folder, by what you typed | `page`, `folder`, `from` |
| `side.pressed`, `side.closed` | You pressed or closed one of its rows | `id`, `folder` |
| `side.pinned` | You pinned one, or took the pin away | `id`, `on` |
| `action.pressed` | You chose one of its `actions` | `id`, `folder`, and for a terminal `page` and `pid`, the first process in it |

The context has `folder` (`""` for all files), `project` (the root around it, or `""`), `space`, `file` under the cursor, `picked` files (200 at most), `marks` (which of the names in the `needs` of plugins lie here), `light`, `language` and `bar`: `view` (`grid`, `list`, `files` for the tree of a project, or the `id` of the plugin in its place), `sort` and `media`.

### What it can ask

| Call | What it does | `may` |
|---|---|---|
| `context.get` | Answers the context | |
| `message.show` `{text}` | Says something in a message, with the name of the plugin before it. 160 letters at most, and only after something you did, as below | |
| `navigate.open` `{path, bring}` | Shows a folder. `bring` is a page that comes along and stays in front | `navigate` |
| `navigate.reveal` `{path}` | Shows a file among the others | `navigate` |
| `files.open` `{path, line}` | Opens a file, as a click does, with whatever opens such files | `open` |
| `page.open` `{id, title, icon, path, side, size, files, glance, line}` | Opens a page, or brings it to the front. Only `id` is needed; the rest is as in `plugin.json`. `path` is the file it is about | `pages` |
| `page.set` `{id, code, rev}`, `{id, tree}` or `{id, fields}` | What is on it, see below | `pages` |
| `page.fill` `{id, rows}` | Puts what it read in a pasted text into the form that is open | `pages` |
| `page.show` `{id, line}` | Brings it to the front, at that line | `pages` |
| `page.close` `{id}` | Closes it, unless someone typed something there that is not saved | `pages` |
| `panel.size` `{id, size, files}` | Another size for it, or `files` thin or not | `pages` |
| `bar.set` `{items, hide}` | Its part of the bar over the files, see below | `bar` |
| `bar.choose` `{view, sort, media}` | Shows the files another way. Each one can be left out | `bar` |
| `changes.set` `{project, files}` | Says what changed: each file has `path`, `mark` (a letter) and `tone`. All of them each time, 20,000 at most | `changes.write` |
| `changes.of` `{path}` | Asks how a file was. Needs an `id` that is a number | `changes.read` |
| `actions.set` `{items}` | Its actions in the menu of Actions, in the place of those in its file, 10 at most, see [Actions](#actions) | `actions` |
| `action.run` `{id}` | Does one of Strays: `open-folder`, `new-file`, `new-folder`, or the `id` of a plugin with terminals. Once for each thing you did | `actions` |
| `side.set` `{rows}` | Its rows in the sidebar, all of them each time, 20 at most. Each has `id` and `title`, and can have `icon`, `folder` and `mark`, a dot | `side` |

- **You come first.** `navigate`, `files.open`, `page.open`, `page.show`, `bar.choose`, `action.run` and `message.show` work within 3 seconds of something you did that the plugin was told of. By itself a plugin
  cannot take you anywhere, come to the front or take the keyboard.
- Only folders that the space on screen has can be shown.
- With an `id` a call is answered, with `null` or what was asked for. Without one only a mistake is, so whoever writes a plugin sees why nothing happened.
- A message has 8 MB at most. Fields that Strays does not know are ignored, and so should be those a plugin does not know: that is how version 1 grows.
- One that ends by itself starts again when it is needed. After three times in a minute Strays says so and leaves it out for a while.

### Pages

A page is a tab in a panel. Strays draws it, so it looks as the rest, dark and light. It belongs to the project it was opened in, shows only there, and stays until it is closed or Strays quits.
Over 60 pages the one looked at longest ago closes, but never one with something that is not saved.
One opened with `glance` gives its place to the next file, until people keep it: with a double press on its tab, or by writing in it.

**`code`** is text with line numbers:

| Field | What it says |
|---|---|
| `text` | The text |
| `colors` | How many bytes, then which colour, one pair after the other: 0 plain, 1 word, 2 quote, 3 comment, 4 number, 5 name, 6 added, 7 taken away |
| `lines` | Three numbers each: from which line, counted from 0, how many, and 1 for new or 2 for gone. One that is gone has no number. 0 lines that are gone put a tick before that line: something was there. Code uses only that |
| `plus`, `minus`, `shows` | What the switch over it says, and whether the changes show |
| `wraps`, `note` | Whether long lines wrap, and words under the last line |
| `map` | The whole text in small at the right, to see where changes are and to go there. A panel under 460 points leaves it out |
| `edits` | People can write in it. `text` has to be the whole file: with a `note` or lines of kind 2 it stays only to read |
| `stamp` | Any words by which the plugin knows this text again. They come back with `page.save` |
| `markdown` | The text is Markdown: a button Preview over it shows it formatted. Strays does that by itself, without the lines that are gone, and the plugin hears nothing of it |

Strays keeps what is typed in a page with `edits`, and the plugin writes the file:

- `page.edited` has all of the text and its `rev`. Answer with `page.set` and that `rev` at its top level, with `colors` and `lines` for that text; `text` can be left out. When more was typed since, Strays drops it.
- A `page.set` without `rev` says what is in the file now. While something is typed it does not replace that. If the file is another one, people are asked when they save.
- `page.save` wants the text in the file. The answer is `{"stamp": "…"}` when it is there, `{"wrong": "…"}` with why not, or `{"moved": true}` when the file no longer has the text of `stamp`. Then send the file as it is now with `page.set` **before** you answer, and leave it alone: Strays asks, and with `over` people said that it can go.
- `path` is there because a plugin that started again has not heard of the page before.

**`tree`** is a list of rows, 20,000 at most, with a `title` and a `note` over it. Each row has `id` and `title`, and can have `note`, `depth`, `head` (it names a group), `path` (the file whose icon it has),
`mark`, `tone`, `plus` and `minus`.

A tree can also have things to do, and a field to write in. Source Control has its buttons and its message for a commit that way:

| Field | What it says |
|---|---|
| `acts` | What can be done, 24 at most. Each has `id`, `title` and `icon`. With `ask` Strays asks that first, and `why` is what it says under it; `{}` in them is the title of the row |
| `acts` of a row | The `id` of each that the row has. The first two show as buttons under the pointer, on a `head` always, and all are in the menu of a right-click |
| `top` | The `id` of each that is a button over the list |
| `compose` | The field: `hint`, `send` (what its button is called), `off` when nothing can be sent now, `more` (the `id` of other ways to send, in a menu beside the button; these can go without a text), and `fill`, a text to start with, which never replaces what someone wrote |

Strays keeps what is being typed, while the page is open. The answer to `page.send` is `{"wrong": ""}` when it is done, and then the field is empty again, or says why not. After it send `page.set` with the new rows.

**`fields`** is a list of names with a value each, 2,000 at most, with a search and a form. Environment shows a `.env` with it.

| Field | What it says |
|---|---|
| `title`, `note` | Over the list |
| `add` | What the button that adds one is called. Without it nothing can be added |
| `hint` | What a name looks like, in the empty field |
| `paste` | Says that a whole text can be pasted as a name. Without it none is sent to the plugin |
| `rows` | Each has `id`, `name` and `value`, and can have `note` and `warn`, which says what is wrong with it |

Strays keeps what is being typed. `fields.save` has the rows as they should be, those that are new with `""` as `id`. The answer is `{"wrong": ""}` when it is done, or says why not:
then the form stays, with those words in it. After it is done send `page.set` with the new rows.

A `tone` is `new`, `changed`, `moved`, `gone` or `clash`.

### In the place of the files

A plugin with `"panel": "files"` is a part of the switch over the files, in the folders it is for. Pressing it sends `plugin.open`, and the page it opens shows there.
A page opened with a `side` of its own goes to a panel as any other. Source Control does both: its list is with the files, and a file that is gone opens beside it.

### The bar over the files

`bar.set` says what a plugin wants there, all of it each time. It counts while the plugin runs, in the folders it is for.

- `items`: three buttons at most, each with `id`, `title`, `icon` and `on` when it is lit. A press sends `bar.pressed`.
- `hide`: what to leave out, of `layout` (the switch), `media`, `sort` and `select`. The search always stays.

`bar.choose` takes a `view` as in the context, a `sort` (`newest`, `oldest`, `largest` or `name`) and `media`, `true` for only photos, video and sound. What is not there in the folder on screen is refused.

```json
{"jsonrpc": "2.0", "method": "bar.set", "params": {"items": [{"id": "todo", "title": "Only what is left to do", "icon": "checklist"}], "hide": ["select"]}}
```

### Options

```json
"options": [
  { "id": "open", "title": "Code view", "es": "Vista de código", "choices": [
    { "id": "always", "title": "Always in projects", "es": "Siempre en proyectos" },
    { "id": "asked", "title": "When a file opens", "es": "Al abrir un archivo" } ] }
]
```

Settings shows them behind a button on the row of the plugin. Eight at most, each with two or three choices, and `es` for Spanish. Until you choose, the first choice counts,
whatever the key of the same name in `plugin.json` says, so put that one first. Strays itself follows an option called `panel` (`right`, `bottom`, `files`) or `open` (`always`, `asked`). The rest is for the plugin, which gets
`{"plugin", "id", "to"}` for each in `hello` and `options.changed`.

### Actions

```json
"actions": [{ "id": "scratch", "title": "Open Scratch Folder", "es": "Abrir la carpeta temporal", "icon": "tray.full" }]
```

They are in the menu of each terminal of the plugin, on its tab and on its row in the sidebar. Five at most, with `es` for Spanish. A press sends `action.pressed` to its program,
so a plugin needs one. Whoever brings another `program` for a plugin that comes with Strays says its actions anew.

With `"for": "menu"` one is in the menu of **Actions** in the sidebar instead, and people can pin it there. This needs `"actions"` in `may`:

```json
"may": ["actions"],
"actions": [{ "id": "deploy", "title": "Deploy", "es": "Desplegar", "icon": "paperplane", "for": "menu" }]
```

`actions.set` changes them while the plugin runs, all of them each time: `{"items": [{"id": "deploy", "title": "Deploying", "icon": "paperplane", "off": true, "on": false}]}`. One that is `off` is greyed, and one that is `on` has a check.

A folder outside those of the space, which `navigate.open` refuses, a program can open as you would: with `stray -a FOLDER`. `stray` is in the `PATH` of each program, and is the one of the Strays it runs in.
Claude does this with the scratch folder of its session.

### Who opens a file

`"opens": [{ "types": ["code", "text"], "priority": 100 }]` says which files a plugin opens: `code`, `text`, `markdown`, `pdf`, or an ending such as `.svg`.
A name that starts with a dot can be given whole, as `.env`, and `.env.*` is every name that starts with `.env.`.

- A click asks the first one in the order you gave in Settings, or, while you gave none, the one with the highest `priority`. One that came after you gave it goes in by its priority. Preview has 0, so a plugin with less only shows in Open With.
- One that answers `false`, or nothing within 0.4 seconds, is passed over for the next. Preview always opens something in the end.
- `glance` says that you only pass by, with the arrow keys. Give that to `page.open` as it came, and the next file takes the place of this one.
- Media always opens in the viewer.

### What changed

Source Control knows Git, and changes a repository only when you press that. Code shows code. Neither knows the other, and either can be replaced:

1. One with `changes.write` calls `changes.set`. Strays colours the names in the tree with it.
2. One with `changes.read` hears `changes.changed` and asks `changes.of`.
3. Strays passes that on as `changes.before`. The answer is `{"changed": false}`, or `{"changed": true, "text": "…"}` with how the file was, and no `text` when it is new.
   Without an answer within 3 seconds nothing changed.

## From a terminal

What runs in a terminal of Strays, such as Claude or a script, can use the command `stray`:

| Command | What it does | `may` |
|---|---|---|
| `stray go FOLDER` | Goes to the folder in Strays | `navigate` |
| `stray open FILE:LINE` | Opens the file beside the others, at that line | `open` |
| `stray context` | Says where Strays is, as the JSON above | |

- It may do what the `plugin.json` of that terminal says. Terminal and Claude may do both.
- `go` and `open` work only while that terminal is on screen, and only for folders that the space has. When they do not, they say why and end with 1.
- It is not done by what a program prints, so showing a file that you downloaded never moves Strays.
- `stray -- go` shows a file called `go`, as `stray FILE` does with any other.

## Rows in the sidebar

Each terminal has a row under the line, in the space it was opened in, with the name of its folder. A press goes to that folder and brings the terminal to the front.
Dropped on another row it makes a group with it, which you can name and give an icon; a plugin cannot. Pinned, by the button or by dragging it over the line, a row stays with the pinned folders of that space,
also when its program ended or Strays was closed; then it is dimmed, and a press starts it again. A dot says that something is at work: a command in a shell, or a `run` program that goes on writing for over a second without being typed to.
The emoji of a space has the same dot while something is at work there, also for a row of a plugin with `mark` that is pinned in it.

## What can add a plugin

Only you, in Settings or in your home folder. Strays reads no plugins from projects or from `.strays` files, so a folder you downloaded cannot run anything.

A plugin is a program like any other on your Mac, and can read what you can read. `may` limits what it does in Strays, not what it does elsewhere.
