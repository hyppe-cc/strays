# Strays

A calm place for your files.

Files end up everywhere. Strays shows what is in Downloads, Desktop, Documents, Pictures, Movies and Music in one place, and new files appear by themselves.

- **See:** photos, videos, music, PDFs and any other file, as a grid or a list. Click one to see it large, and go on with the arrow keys.
- **Spaces:** one for work, one for you, each with its own folders and theme.
- **Live folders:** a small panel over the Dock shows each file that arrives, with Open and AirDrop. Or let Strays open it, copy it or move it for you.
- **Put in order:** select several files, then move them, put them in a new folder, send them by AirDrop or move them to the Trash. Undo brings them back.
- **Private:** Strays reads only the folders you allow. Nothing leaves your Mac: no account, no analytics, no connections.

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

## AI skill: let your agent write `.strays`

```sh
npx skills add hyppe-cc/strays --skill strays-cleanup
```

Then ask your agent (Claude Code, Cursor, Codex…) to "set up Strays for this project".

## License

[MIT](LICENSE). Third-party assets keep their own terms, listed in [`assets/CREDITS.md`](assets/CREDITS.md).
