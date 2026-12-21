#!/usr/bin/env bash
# Rewrite the openjdk-orb module onto the fork groupId.
# The build parent stays org.jboss:jboss-parent.
set -euo pipefail

fork_group="${1:-io.github.martinhickson}"
root="${2:-.}"

rewrite_file() {
  local file="$1"
  local tmp
  tmp=$(mktemp)
  mapfile -t lines < "$file"
  local i line next art
  for ((i = 0; i < ${#lines[@]}; i++)); do
    line="${lines[$i]}"
    next=""
    if (( i + 1 < ${#lines[@]} )); then
      next="${lines[$((i + 1))]}"
    fi
    if [[ "$line" == *"<groupId>org.jboss.openjdk-orb</groupId>"* ]]; then
      art="${next#*<artifactId>}"
      art="${art%%</artifactId>*}"
      if [[ "$art" == "openjdk-orb" ]]; then
        line="${line//<groupId>org.jboss.openjdk-orb<\/groupId>/<groupId>${fork_group}<\/groupId>}"
      fi
    fi
    printf '%s\n' "$line"
  done > "$tmp"
  mv "$tmp" "$file"
}

while IFS= read -r -d '' pom; do
  rewrite_file "$pom"
done < <(find "$root" -name pom.xml -not -path '*/target/*' -print0)

if ! grep -A1 "<artifactId>openjdk-orb</artifactId>" "$root/pom.xml" | grep -q "<groupId>${fork_group}</groupId>" \
  && ! grep -B1 "<artifactId>openjdk-orb</artifactId>" "$root/pom.xml" | grep -q "<groupId>${fork_group}</groupId>"; then
  echo "openjdk-orb was not rewritten to ${fork_group}" >&2
  exit 1
fi

if grep -n "<groupId>org.jboss.openjdk-orb</groupId>" "$root/pom.xml"; then
  echo "An org.jboss.openjdk-orb groupId is still in the POM" >&2
  exit 1
fi

echo "Rewrote openjdk-orb to ${fork_group}"
