# The `.strays` file

A folder with `.git`, `package.json`, `composer.json`, `Cargo.toml`, an Xcode project and the like is a developer project by itself, with nothing to set up.
Its files show only inside it, as a tree, and one that lands there is no news to a live folder. Desktop, Downloads and the other folders of macOS are never projects themselves.
To have some of a project count like any other folder, to hide generated files everywhere, or to name the app that opens a folder,
put a `.strays` file in the folder. `.stray` works too; if both exist, `.strays` wins.

```
# Paths are relative to this folder.
include renders/final
include projects/*/stills
ignore renders/frames
open with Visual Studio Code
```

| Rule | Effect |
|---|---|
| `include <folder>` | Takes this folder and everything in it out of the project: it shows everywhere, as any other |
| `ignore <folder>` | Never shows it, in any space, even inside an included folder |
| `open with <app>` | This folder and everything in it can open in that app, from the right-click menu; code files open there with a click. The name of the app, or its bundle ID. The nearest one wins |
| `projects` | Every folder right inside is a project, also without `.git` or `package.json` |

- One rule per line. `#` starts a comment.
- `*`, `?` and `[...]` match folder names within one level.
- Absolute paths, `~` and `..` are dropped: a file only governs its own folder.
- `ignore` beats `include`, and `include` beats the project. A folder in the sidebar always shows, whatever a file says.
- Open With, in the menu of a folder, writes `open with` for you and leaves the other lines alone. For a project it goes in the folder around it, so nothing changes in what is shared with git.
- Edits apply at once.
