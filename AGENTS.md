This is a Blood package (`package.blood` + `.blood` files).
Run `blood guide` for syntax/laws, `blood guide std` for typed stdlib signatures, and `blood guide list` for all topics.
Run `blood check` and `blood test` after edits (both auto-sync disk).

## Layout

One folder per domain (`rules/`, `library/`, `host/`, `ui/`, `bridge/`, `helper/`, `dev/`), tests beside their code, all in the
`strays` namespace. `plugins/` is not part of Strays: a workspace of its own with the plugins that come with it, checked with `cd plugins && blood check`. Only `main.blood` and `package.blood` live in the root. See `docs/ARCHITECTURE.md`.

## Project docs

Start with `docs/TRACKING.md` (what is done and next) and `docs/REQUIREMENTS.md`. Record choices in
`docs/DECISIONS.md`, and update the docs in the same change as the code. Docs, code and comments are in English.
Never test moving, deleting or cleaning on real files: use a temporary folder.
