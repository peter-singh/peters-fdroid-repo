#!/usr/bin/env bash
# What the publishing machine runs every minute (scripts/ci/install.sh sets it up): runs sync.sh
# when an app has a new release or this repo has changed, and reports it as a commit status.
set -euo pipefail

main() {
  cd "$(dirname "$0")/.."
  local state=.git/last-publish log=.git/last-publish.log key code=0
  exec 9> .git/publish-lock
  flock 9

  git fetch --quiet origin
  git checkout --quiet --force main
  git reset --quiet --hard origin/main

  key="$(current)"
  if [ "$key ok" = "$(cat "$state" 2>/dev/null)" ]; then return; fi
  # It failed on this very thing: try again, but only every 15 minutes.
  if [ "$key failed" = "$(cat "$state" 2>/dev/null)" ] && [ -z "$(find "$state" -mmin +15)" ]; then return; fi

  for file in fdroid/keystore.p12 fdroid/config.yml; do
    [ -f "$file" ] || { echo "publish: $file is missing" >&2; exit 1; }
    git check-ignore -q "$file" || { echo "publish: $file is not gitignored" >&2; exit 1; }
  done

  local before; before="$(git rev-parse HEAD)"
  scripts/sync.sh 2>&1 | tee "$log" || code=$?
  if [ "$code" = 0 ]; then
    if [ "$(git rev-parse HEAD)" != "$before" ]; then
      report success "$(git log -1 --format=%s)"
      key="$(current)"
    elif [ "$(cat "$state" 2>/dev/null)" = "$key failed" ]; then
      report success "Nothing left to publish"
    fi
    echo "$key ok" > "$state"
  else
    # No log here: this repo is public.
    report failure "Publishing failed; it's tried again every 15 minutes"
    echo "$key failed" > "$state"
    exit "$code"
  fi
}

# What there is to publish: this repo's commit, and each app's latest release.
current() {
  local repo tag key; key="$(git rev-parse HEAD)"
  # shellcheck disable=SC2013 # the names have no spaces
  for repo in $(sed -n 's/^  "\(peter-singh\/[^|]*\)|.*/\1/p' scripts/sync.sh); do
    # With when it was published, so that a replaced release counts as new.
    tag="$(gh release list -R "$repo" --exclude-drafts --limit 1 --json tagName,publishedAt -q '.[0] | .tagName + "@" + .publishedAt')" ||
      return 1 # GitHub didn't answer: look again next time
    key="$key $tag"
  done
  echo "$key"
}

report() { # state, description
  gh api --silent "repos/{owner}/{repo}/statuses/$(git rev-parse HEAD)" -f state="$1" -f context=publish -f description="${2:0:140}"
}

# Read whole before it runs, since the checkout above can replace this file.
main "$@"; exit
