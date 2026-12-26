#!/usr/bin/env bash
# Rebuilds libdivecomputer as the dynamic framework the iOS app embeds (iphoneos arm64), from the source archive at the
# repository root, with the flags of the released build. Nothing is downloaded.
# Usage: BUILD-FROM-BUNDLE-ios.sh [--keep-source] [--min-ios 16.0]
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$ROOT/work"
KEEP=0
MIN_IOS=16.0
NAME=libdivecomputer
BUNDLE_ID=de.danbluelabs.libdivecomputer
# The framework binary of the released app, before Xcode signed it (README.md).
RELEASED_SHA256=3bde09af16e619846c0d67c9e2f3cf9955b7e0f92cc71c66dd7cb04ba75e4d4f
RELEASED_XCODE="Xcode 27.3 Build version 27C47"
while [ $# -gt 0 ]; do
	case "$1" in
		--keep-source) KEEP=1 ;;
		--min-ios) shift; MIN_IOS="$1" ;;
		*) echo "unknown option $1" >&2; exit 2 ;;
	esac
	shift
done
[ "$(uname -s)" = "Darwin" ] || { echo "needs macOS with Xcode" >&2; exit 1; }
( cd "$ROOT" && shasum -a 256 -c SHA256SUMS )
archives=("$ROOT"/source/libdivecomputer-*.tar.gz)
[ "${#archives[@]}" = 1 ] && [ -f "${archives[0]}" ] || { echo "expected exactly one source archive in source/" >&2; exit 1; }
archive="${archives[0]}"
src="$WORK/src/$(basename "$archive" .tar.gz)"
if [ "$KEEP" = 0 ] || [ ! -d "$src" ]; then
	rm -rf "$src"
	mkdir -p "$src"
	tar xzf "$archive" -C "$src" --strip-components=1
	# The archive's top-level folder is libdivecomputer-<commit>; the release build writes that commit into
	# `revision` before generating configure, so DC_VERSION_REVISION matches.
	# sed reads the whole listing (no `head`), so tar never takes SIGPIPE under pipefail.
	tar tzf "$archive" | sed -n '1s|^libdivecomputer-\([0-9a-f]\{40\}\)/.*|\1|p' > "$src/revision"
	[ -s "$src/revision" ] || { echo "cannot read the commit from $archive" >&2; exit 1; }
fi
if [ ! -x "$src/configure" ]; then
	lt="$(command -v libtoolize || command -v glibtoolize)"
	( cd "$src" && LIBTOOLIZE="$lt" autoreconf --install --force )
fi
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
build="$WORK/build/ios/ios_arm64"
out="$WORK/out/ios_arm64"
rm -rf "$build" "$out"
mkdir -p "$build"
export ZERO_AR_DATE=1
( cd "$build" && CC="$(xcrun --sdk iphoneos --find clang)" \
	CFLAGS="-arch arm64 -isysroot $sdk -mios-version-min=$MIN_IOS -O2 -g -ffile-prefix-map=$WORK=/libdc-work" \
	"$src/configure" --host=aarch64-apple-darwin --prefix="$out" \
	--disable-shared --enable-static --disable-doc --disable-examples \
	--without-libusb --without-hidapi --without-bluez )
make -C "$build" -j"$(sysctl -n hw.ncpu)" install
version="$(sed -n 's/^#define DC_VERSION "\([0-9.]*\).*/\1/p' "$out/include/libdivecomputer/version.h")"
# The library's own export list without the firmware updates, which the app never calls. The linker drops what nothing
# can reach any more, the AES code among it.
exports="$build/exports.txt"
grep -vE '^$|_device_fwupdate$' "$src/src/libdivecomputer.symbols" | sed 's/^/_/' >"$exports"
fw="$out/$NAME.framework"
mkdir -p "$fw/Headers"
xcrun --sdk iphoneos clang -dynamiclib -arch arm64 -isysroot "$sdk" "-mios-version-min=$MIN_IOS" \
	-Wl,-all_load -Wl,-dead_strip "-Wl,-exported_symbols_list,$exports" -Wl,-S "$out/lib/libdivecomputer.a" \
	-install_name "@rpath/$NAME.framework/$NAME" \
	-compatibility_version "$version" -current_version "$version" -o "$fw/$NAME"
cp -R "$out/include/libdivecomputer" "$fw/Headers/"
plist="$fw/Info.plist"
plutil -create xml1 "$plist"
plutil -insert CFBundleDevelopmentRegion -string en "$plist"
plutil -insert CFBundleExecutable -string "$NAME" "$plist"
plutil -insert CFBundleIdentifier -string "$BUNDLE_ID" "$plist"
plutil -insert CFBundleInfoDictionaryVersion -string 6.0 "$plist"
plutil -insert CFBundleName -string "$NAME" "$plist"
plutil -insert CFBundlePackageType -string FMWK "$plist"
plutil -insert CFBundleShortVersionString -string "$version" "$plist"
plutil -insert CFBundleVersion -string "$version" "$plist"
plutil -insert CFBundleSupportedPlatforms -array "$plist"
plutil -insert CFBundleSupportedPlatforms.0 -string iPhoneOS "$plist"
plutil -insert MinimumOSVersion -string "$MIN_IOS" "$plist"
digest="$(shasum -a 256 "$fw/$NAME" | cut -d' ' -f1)"
echo "built $fw, binary SHA-256 $digest"
if [ "$digest" = "$RELEASED_SHA256" ]; then
	echo "EQUAL to the released build"
else
	echo "DIFFERENT from the released build $RELEASED_SHA256 (made with $RELEASED_XCODE, this is $(xcodebuild -version | tr '\n' ' ' | sed 's/ $//'))"
fi
