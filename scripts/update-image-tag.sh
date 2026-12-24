#!/bin/sh
set -eu
file=$1
tag=$2
case "$tag" in
  ""|*[!a-zA-Z0-9_.-]*) echo "Invalid image tag" >&2; exit 2;;
esac
tmp=$(mktemp "${file}.XXXXXX")
trap 'rm -f "$tmp"' EXIT HUP INT TERM
awk -v tag="$tag" '
  /^image:[[:space:]]*$/ { inside=1; print; next }
  /^[^[:space:]#]/ { inside=0 }
  inside && /^  tag:/ { print "  tag: \"" tag "\""; count++; next }
  { print }
  END { if (count != 1) exit 3 }
' "$file" > "$tmp"
cat "$tmp" > "$file"
