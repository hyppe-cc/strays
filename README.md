# Strays

A calm place for your files.

Files end up everywhere. Strays shows what is in Downloads, Desktop, Documents, Pictures, Movies and Music in one place, and new files appear by themselves.

- **See:** photos, videos, music, PDFs and any other file, as a grid or a list. Click one to see it large, and go on with the arrow keys.
- **Spaces:** one for work, one for you, each with its own folders and theme.
- **Live folders:** a small panel over the Dock shows each file that arrives, with Open and AirDrop. Or let Strays open it, copy it or move it for you.
- **Put in order:** select several files, then move them, put them in a new folder, send them by AirDrop or move them to the Trash. Undo brings them back.
- **Groups:** drop a row of the sidebar on another to group them, and give the group a name and an icon.
- **Actions:** the row at the end of the sidebar opens a folder, starts a terminal or makes a file or a folder. Pin the one you use most.
- **Drag and drop:** drop files from Finder on a folder, the tree or the code to move them there, or hold Option to copy them.
- **Work in projects:** code, Git changes, `.env` files and terminals beside your files, made by [plugins](#plugins).
- **Private:** Strays reads only the folders you allow and sends nothing: no account, no analytics. It connects only to add or update a plugin from a Git address you give it. Terminals and plugins are programs of their own, and can do what any program can.

## Install

```sh
brew trust hyppe-cc/tap      # newer Homebrew asks you to trust third-party taps once
brew install --cask hyppe-cc/tap/strays
```

Or download the latest zip from [Releases](https://github.com/hyppe-cc/strays/releases). Requires macOS 15 Sequoia or later and Apple silicon. Signed and notarized by Apple.

On an Intel Mac or macOS 14, use [Strays 1.3](https://github.com/hyppe-cc/strays/releases/tag/v1.3). Its collections for large files, old files and duplicates are not in 2.0.

## Code projects

A folder with `.git`, `package.json`, `composer.json`, `Cargo.toml` and the like is a project by itself. It opens as a tree, and its files show only inside it.

To show some of a project's folders everywhere, hide generated ones, or choose the app that opens a folder, put a `.strays` file in it:

```
# Paths are relative to this folder.
include renders/final
include projects/*/stills
ignore renders/frames
open with Visual Studio Code
```

`ignore` beats `include`, and `include` beats the project. `*`, `?` and `[...]` match folder names. Edits apply at once.

## Plugins

These come with Strays. Each can be turned off in Settings (Command-,).

- **Code:** opens code and Markdown large beside the files, to read and to edit: Command-S saves. With line numbers, search, a map of the file and what changed since the last commit.
- **Source Control:** the branch and what changed, in place of the files. Commit, amend, stage, revert and delete from there; it needs `git` from Homebrew or the developer tools for that.
- **Environment:** opens `.env` files as a list of keys and values, to search, add, edit and remove. The rest of the file stays as you wrote it.
- **Terminal:** shells in tabs beside or under the files, as many as you like, with your own tools. Copied pictures and files paste as their path, which Claude Code shows as a picture.
- **Claude:** Claude Code in a terminal, if you have it installed. Its menu opens the scratch folder of the session.

You can add more from a folder or a Git address. Strays shows what a plugin runs and what it may do, and nothing of it starts before you agree. It asks again when its files change.

A plugin is a folder with a `plugin.json`: a command for the terminal, or a program in any language. [How to make one](docs/PLUGINS.md).

## AI skill: let your agent write `.strays`

```sh
npx skills add hyppe-cc/strays --skill strays-cleanup
```

Then ask your agent (Claude Code, Cursor, Codex…) to "set up Strays for this project".

## License

[MIT](LICENSE). Third-party assets keep their own terms, listed in [`assets/CREDITS.md`](assets/CREDITS.md).
