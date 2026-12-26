---
name: strays-cleanup
description: Sort a project's media into real assets and generated junk (render frames, image sequences, temp exports) and write a .strays file so the Strays Mac app shows only the real assets and cuts. Can also move junk folders to the Trash after the user confirms. Use when the user says "set up Strays for this project", "which media here is junk", "hide the frames from Strays", "clean up the renders/frames", "write a .strays file", or asks what is taking space in a project's media folders.
---

# Strays project cleanup

Strays (a Mac app that shows scattered files in one place) skips code projects by default. A `.strays`
file in a folder (usually the project root) tells it which of the project's folders to show anyway
and which to keep hidden. Strays picks up changes to the file at once. The project has to be inside a
folder of its sidebar: Downloads, Desktop, Documents, Pictures, Movies, Music, or one the user added.

```
# Strays rules. Paths are relative to this folder.
include renders/final
include cuts
ignore renders/frames
```

- `include <folder>`: show the files in this folder and everything inside it. Strays 2 shows every kind of
  file there, documents and data too, so include the folder that holds the results, not one with source in it.
- `ignore <folder>`: never show it, even inside an included folder.
- One rule per line, folders only, relative paths only (no `/…`, `~`, or `..`).
- `*`, `?` and `[…]` match folder names within one path segment, like a shell glob:
  `include projects/*/videos/*/stills`. Folders made later match too, so prefer one glob over listing
  every project or video.
- `ignore` beats `include`, and both beat the project skip. Inside an included folder, hidden folders,
  bundles, `node_modules` and folders named `cache`, `caches` or `thumbnails` stay out, unless an `include` names them.
- A folder the user put in the sidebar always shows, whatever the file says.
- `.stray` works as a name too; if both exist, `.strays` wins.

## 1. Survey the media

From the project root, list every folder that holds media, with file count and size. Media is
images (jpg jpeg heic heif png gif tif tiff webp avif jxl bmp dng cr2 cr3 nef arw raf orf rw2),
video (mp4 mov m4v avi mkv webm mpg mpeg mts m2ts) and audio (mp3 m4a aac wav flac aif aiff ogg opus).

```bash
find . \( -name .git -o -name node_modules -o -name .venv -o -name DerivedData \) -prune -o -type f \
  \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.exr' -o -iname '*.mp4' -o -iname '*.mov' \
     -o -iname '*.webm' -o -iname '*.wav' -o -iname '*.heic' -o -iname '*.tif' -o -iname '*.tiff' -o -iname '*.webp' \) \
  -print0 | xargs -0 -n1 dirname | sort | uniq -c | sort -rn | head -50
```

(Add any other extension from the list above that the project uses.) Then
`du -sh` the top folders, and look at a few file names in each.

## 2. Classify each folder

Likely **junk** (ignore):
- Numbered sequences: `frame_0001.png`, `0001.exr`, `shot_v003_0123.jpg`, hundreds of same-sized files.
- Render / cache / temp output: `frames/`, `renders/tmp`, `cache/`, `.cache`, `output/`, `previews/`, `thumbnails/`, `__snapshots__`.
- Test fixtures and generated screenshots (`test-results/`, `playwright-report/`, `snapshots/`).

Likely **real** (include):
- Few, named files: `final/`, `export/`, `exports/`, `cuts/`, `masters/`, `deliverables/`, `assets/` with hand-named files.
- Recently edited, or committed to git (`git ls-files <dir> | head`).

**Gitignored is not the same as junk.** `tmp/cuts` may be ignored by git and still hold the
real edit. Use `git check-ignore -v <dir>` as a hint only. When a folder is unclear, ask.

## 3. Show the plan, then write `.strays`

Show the user a short table: folder, files, size, verdict (include / ignore / unsure). Once they agree,
write `.strays` at the project root. If one already exists, merge: keep its lines and comments, add
new rules, never drop a rule the user wrote without saying so. Only list the folders that matter:
you don't need to `ignore` folders that are not under an `include`, since Strays skips the project
anyway. `ignore` is for junk sitting inside an included folder.

Mention that the user may want to commit `.strays` (teammates with Strays get the same view) or
add it to `.gitignore` (personal).

## 4. Cleanup (only when the user asks)

Never delete anything as part of steps 1–3. If the user asks to clean up:
1. List the junk folders with their total size.
2. Ask for an explicit yes, naming the folders.
3. Move them to the Trash so they can be restored; never `rm -rf`:
   ```bash
   if command -v trash >/dev/null; then trash "<folder>"; else
     osascript -e 'tell application "Finder" to delete POSIX file "'"$(cd "<folder>" && pwd)"'"'; fi
   ```
4. Report what moved and how much space it frees once the Trash is emptied.

Alternatively the user can review and delete in Strays itself (see 5).

## 5. Trash section (when the user wants to clean up in Strays)

When the user asks to "include the trash" / see the junk in Strays to delete it themselves, add a
clearly marked section that `include`s only folders that are safe to delete, and a comment listing
what looks like junk but is not (and why), so nobody deletes it from Strays by mistake:

```
# TRASH: generated media you can select and move to the Trash in Strays.
include videos/*/stills

# NOT trash (left hidden on purpose):
# - assets/frames/clip-a: its source clip is missing, these frames are the only copy.
```

Before calling a folder safe, check that it can come back: a cache whose source still exists, review
stills a command regenerates, temp exports. Never list the only copy of something, or a file the
build reads (e.g. a sped-up voice track). Use a glob for folders that repeat per project or video, so new ones show
up without editing the file. When you clean junk yourself, empty the folder but leave the rule.

