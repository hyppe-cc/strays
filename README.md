# Strays

Every lost photo, video and song on your Mac, found.

Strays looks through the folders you choose and brings every photo, video and song into one calm library. See how much space each type takes, play anything with a click, and clear out what you no longer need.

- **Find:** one scan shows every photo, video and song, plus your biggest files, screenshots, media in Downloads, things untouched for two years, and possible duplicates. New files appear on their own while Strays is open.
- **Pin:** keep Documents, Pictures or any folder one click away. Everything sitting directly in a pinned folder shows up, whatever its type or size.
- **Play:** photos full size, videos and music in a built-in player.
- **Clear:** select several files, then move them to a pinned or new folder, move them to the Trash, or delete them permanently (always asks first). Pinned folders are guarded: their files get a separate confirmation, last, and you can turn that off per folder.
- **Private:** reads only the folders you allow. Folder Access shows what Strays can read: Desktop, Documents, Downloads, Music and TV stay off until you turn them on, and macOS asks once. Nothing is uploaded.

Developer folders (anything with a `.git`, `package.json`, `Package.swift` and similar) are skipped by default, so app assets never show up or get deleted by mistake.

To show some of a project's media anyway (final renders, cuts) and keep generated junk (frames, previews) hidden, put a `.strays` file in the project folder (Strays 1.4 or later):

```
# Paths are relative to this folder.
include renders/final
include cuts
ignore renders/frames
```

`include` beats the project skip, `ignore` beats `include`, and your own Skip settings beat both. `*`, `?` and `[…]` match folder names like a shell glob. Strays follows edits to the file right away.

## AI skill: let your agent write `.strays`

```sh
npx skills add hyppe-cc/strays --skill strays-cleanup
```

Then ask your agent (Claude Code, Cursor, Codex…) to "set up Strays for this project". It sorts the project's media into real assets and generated junk, asks when it isn't sure, and writes the `.strays` file. It only moves junk to the Trash when you ask, and asks first.

## Install

```sh
brew trust hyppe-cc/tap      # newer Homebrew asks you to trust third-party taps once
brew install --cask hyppe-cc/tap/strays
```

Or download the latest zip from [Releases](https://github.com/hyppe-cc/strays/releases). Requires macOS 14 Sonoma or later, Apple silicon or Intel. Signed and notarized by Apple.
