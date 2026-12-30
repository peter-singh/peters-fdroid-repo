#!/usr/bin/env bash
# Sets up this Linux machine to publish the repo, as the current user. Safe to run again.
# Needs git, gh (signed in), uv, mise with java@temurin-21, and the Android SDK in ~/Android/Sdk.
# Then copy fdroid/keystore.p12 and fdroid/config.yml into ~/ci/fdroid/fdroid by hand.
set -euo pipefail

repo="$HOME/ci/fdroid"
mkdir -p "$HOME/ci"
[ -d "$repo" ] || gh repo clone peter-singh/peters-fdroid-repo "$repo"
chmod 700 "$repo"
git -C "$repo" config user.name peter-singh
git -C "$repo" config user.email 19410382+peter-singh@users.noreply.github.com

uv tool install --python 3.13 fdroidserver==2.4.5

units="$HOME/.config/systemd/user"
mkdir -p "$units"
cp "$(dirname "$0")"/fdroid-publish.service "$(dirname "$0")"/fdroid-publish.timer "$units/"
systemctl --user daemon-reload
systemctl --user enable fdroid-publish.timer
systemctl --user restart fdroid-publish.timer
systemctl --user list-timers --no-pager fdroid-publish.timer
