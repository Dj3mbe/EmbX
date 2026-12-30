#!/usr/bin/env bash
# Puts a Windows installer on the release everyone installs it from, so that its
# address keeps giving a whole installer whatever fails on the way. The version
# before stays beside it. $1: the installer, $2: its version, $3: its commit,
# which the release names. The tag can only be on the branch's last commit, since
# a run may not tag an earlier one whose workflows differ.
set -euo pipefail
file=$1 version=$2 commit=$3
tag=embx-windows
name=EmbX-Windows-Setup.exe
next=EmbX-Windows-Setup-next.exe
previous=EmbX-Windows-Setup-previous.exe
title="EmbX for Windows $version"
notes="EmbX for Windows 10 and 11, made from ${commit::7}. Run $name to install it."
repo="repos/$GITHUB_REPOSITORY"
work=$(mktemp -d)

asset() { gh api "$repo/releases/$id/assets?per_page=100" --jq ".[] | select(.name == \"$1\") | .$2"; }
drop() { local old; old=$(asset "$1" id); [ -z "$old" ] || gh api -X DELETE "$repo/releases/assets/$old"; }
rename() { gh api -X PATCH "$repo/releases/assets/$1" -f name="$2" --silent; }

if gh api "$repo/releases/tags/$tag" > "$work/release" 2> "$work/error"; then
  id=$(jq .id "$work/release")
  now=$(jq -r .name "$work/release" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+$')
  if [ "$(printf '%s\n' "$now" "$version" | sort -V | tail -n 1)" != "$version" ]; then
    echo "::error::$version is older than $now, which is out already"
    exit 1
  fi
  sum=sha256:$(sha256sum "$file" | cut -d' ' -f1)
  # Not again when an earlier try got this far.
  if [ "$(asset "$name" digest)" != "$sum" ]; then
    drop "$next"
    cp "$file" "$work/$next"
    gh release upload "$tag" "$work/$next"
    if [ "$(asset "$next" digest)" != "$sum" ]; then
      echo "::error::The upload didn't arrive whole, so nothing was changed"
      exit 1
    fi
    new=$(asset "$next" id)
    old=$(asset "$name" id)
    if [ -n "$old" ]; then
      drop "$previous"
      rename "$old" "$previous"
    fi
    if ! rename "$new" "$name"; then
      [ -z "$old" ] || rename "$old" "$name"
      echo "::error::The new installer couldn't take its place, so the one before is back"
      exit 1
    fi
  fi
  # The app reads the version off the title, so it changes after the file has.
  gh api -X PATCH "$repo/releases/$id" -f name="$title" -f body="$notes" -F prerelease=true -f make_latest=false --silent
  gh api -X PATCH "$repo/git/refs/tags/$tag" -f sha="$GITHUB_SHA" -F force=true --silent ||
    echo "::warning::The tag stays on the version before. The download is the new one"
elif grep -q 'HTTP 404' "$work/error"; then
  # A pre-release is never the latest one, which is the TV's.
  gh release create "$tag" "$file" --prerelease --latest=false --target "$GITHUB_SHA" --title "$title" --notes "$notes"
else
  cat "$work/error"
  exit 1
fi

address="https://github.com/$GITHUB_REPOSITORY/releases/download/$tag/$name"
curl -fsSL --retry 5 --retry-all-errors "$address" | cmp - "$file"
echo "$title: $address" >> "$GITHUB_STEP_SUMMARY"
