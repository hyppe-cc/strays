# App Store listing for 2.0 (draft for the owner to review)

| Field | Text |
|---|---|
| Name | Strays |
| Subtitle (30) | Scattered files, in one place |
| Keywords (100) | files,downloads,photos,videos,pdf,viewer,preview,airdrop,organize,folders,screenshots,finder |
| Category | Photo & Video, then Utilities |
| Price | $2.99 once, as 1.3 |
| Support and marketing URL | https://hyppe-cc.github.io/strays/ |
| Privacy policy URL | https://hyppe-cc.github.io/strays/privacy.html |
| App privacy | Data Not Collected |

## Promotional text (170)

Everything you saved in Downloads, Desktop and the rest, together and up to date. Look at it, send it, put it where it belongs.

## Description

Files end up everywhere. Strays shows what is in Downloads, Desktop, Documents, Pictures, Movies and Music in one place, newest first, and new files appear by themselves.

See
• Photos, videos, music, PDFs and any other file, as a grid or a list.
• Click one to see it large, and go on with the arrow keys. Zoom into photos, play videos and music, read PDFs.
• Search by name, and sort by date, size or name.

Live folders
• Turn a folder on, and a small panel over the Dock shows each file that arrives, with Open and AirDrop.
• Or let it act by itself: open the file, copy it, or move it to another folder.

Put in order
• Select several files, then move them, put them in a new folder, send them by AirDrop, or move them to the Trash. Undo brings them back.
• Add your own folders to the sidebar and arrange them in groups.
• Hide a folder from All Files, or have it ask before anything is deleted.

Private
• Strays reads only the folders you allow. Nothing leaves your Mac: no account, no analytics, no connections.

For developers: code projects stay out of the way, and a .strays file in a project says which of its folders to show.

## What's New

Strays 2 is new from the ground up.
• Every kind of file, not only photos, videos and music.
• New files show up at once, with nothing to scan.
• A new viewer, also for files opened from Finder.
• Live folders can open, copy or move what arrives.
• Groups in the sidebar, and a Trash you can put things back from.
Your pinned folders and the access you gave come along. Collections for large files, old files and duplicates are not in this version.

Needs macOS 15 or later. Macs with macOS 14 stay on 1.3.

## Notes for the reviewer

Strays is a sandboxed file viewer. Pictures, Movies, Music and Downloads are read with the standard entitlements, read-write because people move and trash files with the app. Desktop, Documents and any other folder are read only after the person chooses the home folder, or that folder, in the standard panel; the choice is kept as a security-scoped bookmark. Files change only when the person asks, or by a rule that the person set for a folder ("When a file arrives, move to…"), and that move can be undone. FSEvents reports new files while the app runs. It makes no network connections.
