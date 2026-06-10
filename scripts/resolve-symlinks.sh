#!/usr/bin/env bash
# resolve-symlinks.sh
#
# Replaces symlinks in .claude/skills/ and .factory/skills/ with real copies
# of the source-of-truth files from src/ui-ux-pro-max/.
#
# WHY: Claude Marketplace and ZIP-based installs fail when they encounter
# symlinks (error: "Zip file contains a symbolic link"). Running this script
# before packaging ensures all skill directories contain real files.
#
# USAGE:
#   bash scripts/resolve-symlinks.sh          # resolve in-place
#   bash scripts/resolve-symlinks.sh --check  # exit 1 if symlinks exist
#
# After running, commit the result. Sync protocol: when you update
# src/ui-ux-pro-max/data/ or src/ui-ux-pro-max/scripts/, re-run this script
# and commit the updated real copies.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$REPO_ROOT/src/ui-ux-pro-max"

CHECK_ONLY=false
if [[ "${1:-}" == "--check" ]]; then
  CHECK_ONLY=true
fi

# Directories that must not contain symlinks for marketplace packaging
SKILL_ROOTS=(
  ".claude/skills/ui-ux-pro-max"
  ".factory/skills/ui-ux-pro-max"
)

found_symlinks=0
for skill_dir in "${SKILL_ROOTS[@]}"; do
  full_path="$REPO_ROOT/$skill_dir"
  if [[ ! -d "$full_path" ]]; then
    continue
  fi

  for entry in "$full_path"/*; do
    if [[ -L "$entry" ]]; then
      name=$(basename "$entry")
      target=$(readlink "$entry")
      found_symlinks=1

      if $CHECK_ONLY; then
        echo "  ⚠️  Symlink: $skill_dir/$name -> $target"
      else
        echo "  🔗 Resolving: $skill_dir/$name -> $target"
        # Remove the symlink
        rm "$entry"
        # Copy the real content in its place
        src_path="$SRC/$name"
        if [[ -d "$src_path" ]]; then
          cp -r "$src_path" "$entry"
          echo "     ✅ Copied directory: $src_path"
        elif [[ -f "$src_path" ]]; then
          cp "$src_path" "$entry"
          echo "     ✅ Copied file: $src_path"
        else
          echo "     ❌ Source not found: $src_path" >&2
          exit 1
        fi
      fi
    fi
  done
done

if $CHECK_ONLY; then
  if [[ $found_symlinks -gt 0 ]]; then
    echo "❌ Symlinks found. Run: bash scripts/resolve-symlinks.sh"
    exit 1
  else
    echo "✅ No symlinks found in skill directories."
  fi
else
  if [[ $found_symlinks -gt 0 ]]; then
    echo ""
    echo "✅ Symlinks resolved. Commit the changes:"
    echo "   git add .claude/skills .factory/skills"
    echo "   git commit -m 'fix: resolve symlinks in skill packages'"
  else
    echo "✅ No symlinks found — nothing to resolve."
  fi
fi
