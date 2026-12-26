#!/usr/bin/env bash
#
# Build libdivecomputer.so for Android from THIS extracted bundle, exactly as the app's build does.
#
#   export ANDROID_NDK_HOME=<Android NDK, the revision named in BUILD-RECIPE.json>
#   bash BUILD-FROM-BUNDLE.sh [--work DIR] [--abi ABI]... [--keep-source]
#
# --keep-source builds the already unpacked (and possibly modified) tree in <work>/src instead of unpacking afresh.
#
# Steps, stopping at the first failure:
#   1. verify every bundle member against SHA256SUMS and the source archive against BUILD-RECIPE.json;
#   2. check the NDK revision;
#   3. unpack the source archive and generate its configure script with autoreconf (the archive carries none);
#      then per ABI: configure with the recorded arguments and compiler, make, make install;
#   4. check the SONAME, strip a copy with the NDK's llvm-strip --strip-unneeded (as app packaging does) and print
#      its SHA-256 and which recorded reference build (BUILD-RECIPE.json referenceBuilds) it equals, if any.
# Nothing is downloaded. Requires bash, tar, make, python3, sha256sum or shasum, and autoconf, automake and libtool.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RECIPE="$HERE/BUILD-RECIPE.json"
log() { printf '[build] %s\n' "$*" >&2; }
die() { printf '[build] ERROR: %s\n' "$*" >&2; exit 1; }

WORK="$HERE/work"
ABIS=()
KEEP=0
while [ $# -gt 0 ]; do
	case "$1" in
		--work) [ $# -ge 2 ] || die "--work needs a directory"; WORK="$2"; shift 2 ;;
		--abi) [ $# -ge 2 ] || die "--abi needs an ABI"; ABIS+=("$2"); shift 2 ;;
		--keep-source) KEEP=1; shift ;;
		*) die "unknown option: $1 (usage: bash BUILD-FROM-BUNDLE.sh [--work DIR] [--abi ABI]... [--keep-source])" ;;
	esac
done

for tool in tar make python3 autoreconf autoconf automake aclocal; do command -v "$tool" >/dev/null 2>&1 || die "required tool missing: $tool"; done
if command -v sha256sum >/dev/null 2>&1; then SHA=(sha256sum); else SHA=(shasum -a 256); fi
sha() { "${SHA[@]}" "$1" | cut -d' ' -f1; }
field() { python3 -c 'import json,sys; v=json.load(open(sys.argv[1])); [v:=v[k] for k in sys.argv[2:]]; print(v)' "$RECIPE" "$@"; }

# 1. the bundle
( cd "$HERE" && "${SHA[@]}" -c --quiet SHA256SUMS ) || die "a bundle member does not match SHA256SUMS"
ARCHIVE="$HERE/$(field library sourceArchive)"
[ "$(sha "$ARCHIVE")" = "$(field library sourceArchiveSha256)" ] || die "the source archive does not match BUILD-RECIPE.json"
log "libdivecomputer $(field library version), commit $(field library commit); every member matches SHA256SUMS"

# 2. the NDK
NDK_REV="$(field toolchain androidNdkRevision)"
API="$(field toolchain androidApi)"
[ -n "${ANDROID_NDK_HOME:-}" ] && [ -d "$ANDROID_NDK_HOME" ] || die "set ANDROID_NDK_HOME to Android NDK $NDK_REV ($(field toolchain obtain))"
NDK="$(cd "$ANDROID_NDK_HOME" && pwd -P)"
rev="$(awk -F'= ' '/Pkg.Revision/{print $2}' "$NDK/source.properties" | tr -d '\r')"
[ "$rev" = "$NDK_REV" ] || die "NDK revision $rev is not $NDK_REV"
TC=""
for d in "$NDK"/toolchains/llvm/prebuilt/*/; do [ -x "$d/bin/llvm-strip" ] && TC="${d%/}" && break; done
[ -n "$TC" ] || die "no NDK host toolchain under $NDK/toolchains/llvm/prebuilt"

# 3. configure, make, install per ABI (the same work layout and flags as the app's build)
mkdir -p "$WORK/src"
WORK="$(cd "$WORK" && pwd -P)"
SRC="$WORK/src/libdivecomputer-$(field library version | sed 's/^v//')"
if [ "$KEEP" -eq 1 ] && [ -d "$SRC" ]; then log "building the existing (possibly modified) tree $SRC"
else rm -rf "$SRC" && mkdir -p "$SRC" && tar xzf "$ARCHIVE" -C "$SRC" --strip-components=1; fi
if [ ! -x "$SRC/configure" ]; then
	if command -v libtoolize >/dev/null 2>&1; then LT=libtoolize
	elif command -v glibtoolize >/dev/null 2>&1; then LT=glibtoolize
	else die "required tool missing: libtoolize (install libtool)"; fi
	field library commit >"$SRC/revision"
	log "generating configure with $(autoconf --version | head -n1), $(automake --version | head -n1), $("$LT" --version | head -n1)"
	( cd "$SRC" && LIBTOOLIZE="$LT" autoreconf --install --force >autoreconf.log 2>&1 ) || die "autoreconf failed; see $SRC/autoreconf.log"
fi
[ -x "$SRC/configure" ] || die "autoreconf did not produce a configure script"
[ ${#ABIS[@]} -gt 0 ] || read -r -a ABIS <<<"$(python3 -c 'import json,sys; print(" ".join(a["abi"] for a in json.load(open(sys.argv[1]))["abis"]))' "$RECIPE")"
CFG_ARGS=()
while IFS= read -r a; do CFG_ARGS+=("$a"); done < <(python3 -c 'import json,sys; [print(a) for a in json.load(open(sys.argv[1]))["configureArgs"][2:]]' "$RECIPE")

failed=0
for abi in "${ABIS[@]}"; do
	row="$(python3 -c 'import json,sys; r=[a for a in json.load(open(sys.argv[1]))["abis"] if a["abi"]==sys.argv[2]]; print(r[0]["hostTriple"], r[0]["compilerPrefix"]) if r else sys.exit(1)' "$RECIPE" "$abi")" \
		|| die "ABI $abi is not in BUILD-RECIPE.json"
	read -r triple ccprefix <<<"$row"
	build="$WORK/build/android/$abi"
	rm -rf "$build" && mkdir -p "$build"
	# Joined with &&: `set -e` has no effect in front of `||`.
	(
		cd "$build" &&
		export CC="$TC/bin/${ccprefix}${API}-clang" AR="$TC/bin/llvm-ar" RANLIB="$TC/bin/llvm-ranlib" STRIP="$TC/bin/llvm-strip" &&
		export CFLAGS="-g -O2 -ffile-prefix-map=$WORK=/libdc-work -ffile-prefix-map=$NDK=/android-ndk -ffunction-sections -fdata-sections" &&
		export LDFLAGS="-Wl,--gc-sections" &&
		"$SRC/configure" --host="$triple" --prefix="$WORK/out/android/$abi" "${CFG_ARGS[@]}" >configure.log 2>&1 &&
		# The library's own export list without the firmware updates, which the app never calls. The linker drops what
		# nothing can reach any more, the AES code among it. make takes the list as it is.
		grep -vE '^$|_device_fwupdate$' "$SRC/src/libdivecomputer.symbols" >src/libdivecomputer.exp &&
		make -j4 >make.log 2>&1 &&
		make install >install.log 2>&1
	) || die "$abi build failed; see $build/*.log"

	# 4. SONAME, packaging strip, comparison
	lib="$WORK/out/android/$abi/lib/libdivecomputer.so"
	soname="$("$TC/bin/llvm-readelf" -d "$lib" | awk '/SONAME/ {print $NF}' | tr -d '[]')"
	[ "$soname" = "libdivecomputer.so" ] || die "$abi has SONAME $soname, expected libdivecomputer.so"
	mkdir -p "$WORK/out/stripped/$abi"
	"$TC/bin/llvm-strip" --strip-unneeded -o "$WORK/out/stripped/$abi/libdivecomputer.so" "$lib"
	got="$(sha "$WORK/out/stripped/$abi/libdivecomputer.so")"
	match="$(python3 -c 'import json,sys; print(next((r["label"] for r in json.load(open(sys.argv[1]))["referenceBuilds"] if r["strippedSha256"].get(sys.argv[2]) == sys.argv[3]), ""))' "$RECIPE" "$abi" "$got")"
	if [ -n "$match" ]; then printf '%-12s EQUAL to: %s\n  %s\n' "$abi" "$match" "$got"
	else printf '%-12s DIFFERENT from every reference build\n  %s\n' "$abi" "$got"; failed=1; fi
done

log "built libraries: $WORK/out/android/<abi>/lib/libdivecomputer.so; packaged form: $WORK/out/stripped/<abi>/libdivecomputer.so"
if [ "$failed" -ne 0 ]; then
	log "at least one ABI differs from every reference build (see referenceNote in BUILD-RECIPE.json); exit 2"
	exit 2
fi
log "every ABI equals a recorded reference build"
