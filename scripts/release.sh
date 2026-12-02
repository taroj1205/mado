#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
if [ -z "${MADO_BUILD_LOCKED:-}" ]; then
  git_dir=$(git rev-parse --git-common-dir)
  export MADO_BUILD_LOCKED=1
  exec lockf -k "$git_dir/mado-build.lock" scripts/release.sh "$@"
fi
out=build/release
app=$out/Build/Products/Release/Mado.app
xcodegen generate --quiet
xcodebuild build -project Mado.xcodeproj -scheme Mado -configuration Release -destination generic/platform=macOS -derivedDataPath "$out" ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO CURRENT_PROJECT_VERSION="$(git rev-list --count HEAD)" LM_SKIP_METADATA_EXTRACTION=YES -quiet
codesign --verify --deep --strict "$app"
version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$app/Contents/Info.plist")
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
ditto "$app" "$stage/Mado.app"
ln -s /Applications "$stage/Applications"
dmg=build/Mado-$version.dmg
hdiutil create -volname Mado -srcfolder "$stage" -format UDZO -ov -quiet "$dmg"
echo "$dmg"
