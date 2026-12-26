#!/bin/bash
# Puts the `stray` command on the PATH, as a link to the one inside the app.
#   ./tools/install-cli.sh [APP] [FOLDER]    build/Strays.app and ~/.local/bin unless said otherwise
set -euo pipefail
cd "$(dirname "$0")/.."
APP="$(realpath "${1:-build/Strays.app}")"
TO="${2:-$HOME/.local/bin}"
[ -x "$APP/Contents/Resources/stray" ] || { echo "No stray command in $APP. Build it first: ./tools/build-app.sh" >&2; exit 1; }
if [ -e "$TO/stray" ] && [ ! -L "$TO/stray" ]; then echo "$TO/stray exists and is not a link. Leaving it alone." >&2; exit 1; fi
mkdir -p "$TO"
ln -sfn "$APP/Contents/Resources/stray" "$TO/stray"
echo "Linked $TO/stray to $APP"
case ":$PATH:" in *":$TO:"*) ;; *) echo "Add $TO to your PATH to use it." ;; esac
