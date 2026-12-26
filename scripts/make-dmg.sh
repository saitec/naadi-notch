#!/bin/zsh
# Builds the app and packs it as "build/Naadi Notch.dmg": open it, drag the app
# down into Applications, done. The first run fetches dmgbuild into build/.
set -euo pipefail
root=${0:A:h:h}
"$root/scripts/build-app.sh"

env=$root/build/dmg-env
[[ -x $env/bin/dmgbuild ]] || {
    python3 -m venv "$env"
    "$env/bin/pip" install --quiet --disable-pip-version-check --require-hashes -r "$root/Configuration/dmg/requirements.txt"
}
rm -f "$root/build/Naadi Notch.dmg"
PATH="$env/bin:$PATH" "$root/Configuration/dmg/create_dmg.sh" "$root/build/Naadi Notch.app" "$root/build/Naadi Notch.dmg" "Naadi Notch"
echo "Packed $root/build/Naadi Notch.dmg"
