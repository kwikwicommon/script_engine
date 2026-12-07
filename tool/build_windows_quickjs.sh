#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
architecture=${QUICKJS_WINDOWS_ARCH:-x64}
case "$architecture" in
  x64) default_compiler=x86_64-w64-mingw32-gcc; target_prefix=x86_64 ;;
  arm64) default_compiler=aarch64-w64-mingw32-clang; target_prefix=aarch64 ;;
  *) echo "Unsupported Windows architecture: $architecture" >&2; exit 1 ;;
esac
compiler=${QUICKJS_WINDOWS_CC:-$default_compiler}
compiler_target=$("$compiler" -dumpmachine)
if [[ "$compiler_target" != "$target_prefix"-* || "$compiler_target" != *mingw* && "$compiler_target" != *windows* ]]; then
  echo "Compiler targets $compiler_target, expected Windows $architecture." >&2
  exit 1
fi
artifact=forcesniff_quickjs.dll
destination=prebuild/windows/$architecture
version=$(sed -n "s/^CONFIG_VERSION = '\(.*\)'$/\1/p" hook/native-build.toml)
if [[ -z "$version" ]]; then
  echo "Missing CONFIG_VERSION in hook/native-build.toml." >&2
  exit 1
fi
temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT

"$compiler" -std=gnu11 -O2 -shared -static -s \
  -D_GNU_SOURCE "-DCONFIG_VERSION=$version" \
  -I native/quickjs/vendor \
  native/quickjs/quickjs_runtime.c \
  native/quickjs/vendor/{quickjs,dtoa,libregexp,libunicode,cutils}.c \
  -Wl,--no-insert-timestamp -o "$temp/$artifact" -lwinpthread
(
  cd "$temp"
  zip -q -X "$artifact.zip" "$artifact"
)
mkdir -p "$destination"
mv "$temp/$artifact.zip" "$destination/$artifact.zip"
