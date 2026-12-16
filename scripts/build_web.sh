#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "$0")/.." && pwd)"
toolchain="${BONE_IDLE_ANDROID_TOOLCHAIN:-$HOME/.local/share/bone-idle-android}"

if [[ -n "${BONE_IDLE_GODOT:-}" ]]; then
  godot="$BONE_IDLE_GODOT"
elif command -v godot >/dev/null 2>&1; then
  godot="$(command -v godot)"
elif [[ -x "$toolchain/godot" ]]; then
  godot="$toolchain/godot"
  export XDG_CONFIG_HOME="$toolchain/config"
  export XDG_DATA_HOME="$toolchain/data"
else
  echo "Godot not found. Install Godot 4.4 or newer, or set BONE_IDLE_GODOT." >&2
  exit 1
fi

if ! command -v zip >/dev/null 2>&1; then
  echo "zip is required to package the Web export." >&2
  exit 1
fi

mkdir -p "$project_dir/build"
stage="$(mktemp -d)"
trap 'find "$stage" -mindepth 1 -maxdepth 1 -type f -delete; rmdir "$stage"' EXIT

"$godot" --headless --path "$project_dir" --export-release Web "$stage/index.html"
(
  cd "$stage"
  zip -q "$stage/bone-idle-web.zip" index.*
)
mv -f "$stage/bone-idle-web.zip" "$project_dir/build/bone-idle-web.zip"
echo "Created $project_dir/build/bone-idle-web.zip"
