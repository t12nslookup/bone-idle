#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "$0")/.." && pwd)"
toolchain="${BONE_IDLE_ANDROID_TOOLCHAIN:-$HOME/.local/share/bone-idle-android}"

if [[ ! -x "$toolchain/godot" || ! -x "$toolchain/java/bin/java" ]]; then
  echo "Android toolchain not found at $toolchain. See the README for setup." >&2
  exit 1
fi

mkdir -p "$project_dir/build"
export JAVA_HOME="$toolchain/java"
export PATH="$JAVA_HOME/bin:$PATH"
export XDG_CONFIG_HOME="$toolchain/config"
export XDG_DATA_HOME="$toolchain/data"
exec "$toolchain/godot" --headless --path "$project_dir" --export-debug Android "$project_dir/build/bone-idle-debug.apk"
