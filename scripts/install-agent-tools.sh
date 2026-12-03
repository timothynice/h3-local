#!/bin/bash
# Install a stable same-user CLI shortcut. Does not alter agent configs.
set -euo pipefail
helper='/Applications/Stud0Gen.app/Contents/MacOS/Stud0GenControl'
test -x "$helper" || { echo 'Install Stud0Gen.app first.' >&2; exit 1; }
mkdir -p "$HOME/.local/bin"
shortcut="$HOME/.local/bin/stud0gen"
if [[ -e "$shortcut" || -L "$shortcut" ]]; then
  [[ -L "$shortcut" && "$(readlink "$shortcut")" == "$helper" ]] || { echo 'An unrelated stud0gen command already exists; leaving it intact.' >&2; exit 1; }
else
  ln -s "$helper" "$shortcut"
fi
"$shortcut" doctor
