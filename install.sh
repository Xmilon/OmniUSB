#!/usr/bin/env bash
# Install megatool for the current user (Linux, macOS).
#   curl -fsSL https://raw.githubusercontent.com/Xmilon/megatool/main/install.sh | bash
#   ... | bash -s -- --dir ~/tools/megatool     install there without asking
#   ... | bash -s -- --remove                   uninstall
# Never uses sudo and never touches a disk: it only puts files in the folder you choose
# and a 'megatool' link in ~/.local/bin.
set -euo pipefail
VERSION=1.0.1
TARBALL_SHA=ba619661beb23c3956b2da849e9b8af9b424a435c6824498ba742565d0eb0172
URL=https://github.com/Xmilon/megatool/releases/download/v$VERSION/megatool-$VERSION.tar.gz
link=$HOME/.local/bin/megatool
default=${XDG_DATA_HOME:-$HOME/.local/share}/megatool
dir="" remove=0 yes=0

die() { echo "install: $*" >&2; exit 1; }
sha() { if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }
while [ $# -gt 0 ]; do
  case $1 in
    --dir) dir=$2; shift ;; --remove) remove=1 ;; --yes|-y) yes=1 ;;
    *) die "unknown option $1 (use --dir DIR, --yes or --remove)" ;;
  esac; shift
done

if [ $remove = 1 ]; then
  [ -L "$link" ] || die "megatool isn't installed (no $link)"
  target=$(cd "$(dirname "$(readlink "$link")")/.." && pwd)
  [ -f "$target/.megatool" ] || die "$target has no .megatool marker; not deleting it"
  rm -rf "$target" "$link"
  echo "Removed $target. Downloads stay in ~/.cache/megatool (delete it to free the space)."
  exit 0
fi

if [ -z "$dir" ]; then
  if [ $yes = 0 ] && [ -r /dev/tty ]; then
    read -r -p "Install megatool where? [$default] " dir </dev/tty || true
  fi
  dir=${dir:-$default}
fi
dir=${dir/#\~/$HOME}
case $dir in /*) ;; *) dir=$PWD/$dir ;; esac
dir=${dir%/}
# Refuse places where deleting or overwriting the folder later would hurt.
case $dir in
  ""|/|"$HOME"|/bin*|/sbin*|/boot*|/dev*|/etc*|/lib*|/proc*|/sys*|/usr|/usr/bin*|/usr/lib*|/usr/sbin*|/var|/System*|/Library|/Applications)
    die "won't install into $dir; pick a folder of its own, like $default" ;;
esac
[ -e "$dir" ] && [ ! -d "$dir" ] && die "$dir is a file, not a folder"
if [ -d "$dir" ] && [ -n "$(ls -A "$dir")" ] && [ ! -f "$dir/.megatool" ]; then
  die "$dir already has other files in it; pick an empty or new folder"
fi

# Run from a checkout: install those files. Piped from curl: download the release.
src=""; [ -f "${BASH_SOURCE[0]:-}" ] && src=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
if [ -n "$src" ] && [ -f "$src/bin/megatool" ] && [ -f "$src/manifest.tsv" ]; then
  echo "Installing from $src"
  cp -R "$src/bin" "$src/ventoy" "$src/toolbox" "$src/firmware" "$src/manifest.tsv" "$work/"
else
  echo "Downloading megatool $VERSION"
  curl -fsSL -o "$work/m.tar.gz" "$URL" || die "download failed: $URL"
  [ "$(sha "$work/m.tar.gz")" = "$TARBALL_SHA" ] || die "checksum mismatch: the download isn't the published release"
  tar xzf "$work/m.tar.gz" -C "$work" --strip-components=1
  rm "$work/m.tar.gz"
fi

mkdir -p "$(dirname "$dir")"
new=$(mktemp -d "$dir.XXXXXX")  # fill a fresh folder, then swap it in
cp -R "$work/bin" "$work/ventoy" "$work/toolbox" "$work/firmware" "$work/manifest.tsv" "$new/"
echo "$VERSION" > "$new/.megatool"
chmod 755 "$new"
rm -rf "$dir"; mv "$new" "$dir"
chmod +x "$dir/bin/megatool"
mkdir -p "$(dirname "$link")"; ln -sfn "$dir/bin/megatool" "$link"

echo "Installed megatool $VERSION in $dir"
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) echo "Note: add ~/.local/bin to your PATH, or run $link" ;; esac
echo "Next: plug in a USB stick and run:  megatool build"
