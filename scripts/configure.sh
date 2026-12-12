#!/usr/bin/env bash
# Rewrites signing identifiers to your own Apple Developer team.
#
# Usage: scripts/configure.sh <TEAM_ID> <BUNDLE_PREFIX>
#   e.g. scripts/configure.sh AB12CD34EF com.jamin
#
# Idempotent: reads the current values from .signing and replaces them.
set -euo pipefail

TEAM_ID="${1:?TEAM_ID required (10 chars, see developer.apple.com > Membership)}"
PREFIX="${2:?BUNDLE_PREFIX required, e.g. com.yourname}"

cd "$(dirname "$0")/.."
# shellcheck disable=SC1091
source .signing   # provides CUR_TEAM_ID / CUR_PREFIX

FILES=(
  CIFilterCam.xcodeproj/project.pbxproj
  CIFilterCam/CIFilterCam.entitlements
  Extension/Extension.entitlements
  Extension/Info.plist
  Shared/Default+.swift
)

for f in "${FILES[@]}"; do
  # BSD/GNU portable in-place edit
  perl -pi -e "s/\Q${CUR_TEAM_ID}\E/${TEAM_ID}/g; s/\Q${CUR_PREFIX}\E\./${PREFIX}./g" "$f"
done

printf 'CUR_TEAM_ID=%s\nCUR_PREFIX=%s\n' "$TEAM_ID" "$PREFIX" > .signing
echo "Configured team=${TEAM_ID} prefix=${PREFIX}"
