#!/usr/bin/env bash
# Build the release archives from a tag and pin their checksums in the installers.
#   scripts/release.sh 1.0.0     (run after 'git tag v1.0.0')
set -euo pipefail
v=$1; cd "$(dirname "$0")/.."
mkdir -p dist
git archive --format=tar.gz --prefix="omniusb-$v/" -o "dist/omniusb-$v.tar.gz" "v$v"
git archive --format=zip --prefix="omniusb-$v/" -o "dist/omniusb-$v.zip" "v$v"
tsha=$(sha256sum "dist/omniusb-$v.tar.gz" | cut -d' ' -f1)
zsha=$(sha256sum "dist/omniusb-$v.zip" | cut -d' ' -f1)
sed -i "s/^VERSION=.*/VERSION=$v/; s/^TARBALL_SHA=.*/TARBALL_SHA=$tsha/" install.sh
sed -i "s/\$Version = '[^']*'/\$Version = '$v'/; s/\$ZipSha = '[^']*'/\$ZipSha = '$zsha'/" install.ps1
(cd dist && sha256sum "omniusb-$v.tar.gz" "omniusb-$v.zip" > SHA256SUMS)
echo "dist/ ready; installers now pin $tsha (tar.gz) and $zsha (zip)"
