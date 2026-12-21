#!/usr/bin/env bash
# Point the published POM at this fork. Does not commit.
# The groupId rewrite is a separate script and must already have run.
# Usage: rewrite-published-metadata.sh <release-tag>
set -euo pipefail

TAG="${1:?release tag required}"
POM="${2:-pom.xml}"

project_url="https://github.com/martinhickson/openjdk-orb"
connection_value="scm:git:https://github.com/martinhickson/openjdk-orb.git"
old_description="JBoss repackaging of the OpenJDK ORB"
new_description="Repackaging of the OpenJDK ORB"

if [[ ! -f "${POM}" ]]; then
  echo "POM ${POM} is missing" >&2
  exit 1
fi

echo "Rewriting published identity for openjdk-orb tag ${TAG}"

sed -i \
  -e "s|<description>${old_description}</description>|<description>${new_description}</description>|" \
  -e "s|scm:git:https://github.com/jboss/openjdk-orb.git|${connection_value}|g" \
  -e "s|https://github.com/jboss/openjdk-orb|${project_url}|g" \
  "${POM}"

awk -v tag="${TAG}" '
  /<scm>/ { scm = 1 }
  scm && /<tag>/ {
    sub(/<tag>.*<\/tag>/, "<tag>" tag "</tag>")
    tagged = 1
  }
  scm && /<\/scm>/ {
    if (!tagged) {
      match($0, /^[ \t]*/)
      print substr($0, 1, RLENGTH) "    <tag>" tag "</tag>"
    }
    scm = 0
  }
  { print }
' "${POM}" > "${POM}.identity"
mv "${POM}.identity" "${POM}"

# scm already contains the same GitHub URL, so do not use that as the
# project-level identity check. Insert the block when developers are absent.
if ! grep -q "<developers>" "${POM}"; then
  block_file=$(mktemp)
  cat > "${block_file}" <<EOF
    <url>${project_url}</url>

    <organization>
        <name>Martin Hickson</name>
        <url>https://github.com/martinhickson</url>
    </organization>

    <developers>
        <developer>
            <id>jboss.org</id>
            <name>JBoss.org Community</name>
            <organization>JBoss.org</organization>
            <organizationUrl>http://www.jboss.org</organizationUrl>
        </developer>
        <developer>
            <id>martinhickson</id>
            <name>Martin Hickson</name>
            <url>https://github.com/martinhickson</url>
            <roles>
                <role>fork maintainer</role>
            </roles>
        </developer>
    </developers>

    <issueManagement>
        <system>GitHub Issues</system>
        <url>${project_url}/issues</url>
    </issueManagement>

    <ciManagement>
        <system>GitHub Actions</system>
        <url>${project_url}/actions</url>
    </ciManagement>
EOF
  awk -v blockfile="${block_file}" '
    /<\/scm>/ && !done {
      print
      print ""
      while ((getline line < blockfile) > 0) print line
      close(blockfile)
      done = 1
      next
    }
    { print }
  ' "${POM}" > "${POM}.identity"
  mv "${POM}.identity" "${POM}"
  rm -f "${block_file}"
fi

grep -q "<description>${new_description}</description>" "${POM}"
grep -q "<url>${project_url}</url>" "${POM}"
grep -q "<connection>${connection_value}</connection>" "${POM}"
grep -q "<developerConnection>${connection_value}</developerConnection>" "${POM}"
grep -q "<tag>${TAG}</tag>" "${POM}"
grep -q "<name>JBoss.org Community</name>" "${POM}"
grep -q "<name>Martin Hickson</name>" "${POM}"
grep -q "<url>${project_url}/issues</url>" "${POM}"
if grep -q "github.com/jboss/openjdk-orb" "${POM}"; then
  echo "The published POM still points at github.com/jboss/openjdk-orb" >&2
  exit 1
fi
if grep -q "${old_description}" "${POM}"; then
  echo "The published POM still uses the JBoss description" >&2
  exit 1
fi

echo "Published identity now points at ${project_url} tag ${TAG}"
