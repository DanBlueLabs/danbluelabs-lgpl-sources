# libdivecomputer: corresponding source

The Android and iOS apps by DanBlueLabs load libdivecomputer as a separate, dynamically linked library:
`libdivecomputer.so` on Android and `libdivecomputer.framework` on iOS. This repository holds what is needed to
obtain, rebuild and replace that library. It does not hold the apps' own code.

## Version

- libdivecomputer `v0.9.0-94-g0194f09d91c8` (development revision `0.10.0-devel`, committed 2026-11-16; 94 commits
  after release v0.9.0; there is no later release)
- Upstream commit `0194f09d91c850b18480e73a9fa7b276c926043c`, <https://github.com/libdivecomputer/libdivecomputer>
- Source archive `source/libdivecomputer-0.9.0-94-g0194f09d91c8.tar.gz`, SHA-256
  `2cb509e3cf411e7b6d80835eba9684a5b7a44c69a3e6f81f5b6835f39b6a7d8b`
- Licence: LGPL-2.1-or-later (`LICENSE`, identical to `COPYING`)
- Modifications: none. The library is built unmodified for both platforms; there are no patches.
- Left out when linking: the three firmware update functions `hw_ostc_device_fwupdate`, `hw_ostc3_device_fwupdate` and
  `divesystem_idive_device_fwupdate`, which the apps never call, and the code only they reach, the library's AES code
  among it. The build scripts do this; no source file is changed.

`SHA256SUMS` lists every file. `SOURCE-OFFER.txt` is the written offer.

## Android

Needs the Android NDK revision named in `BUILD-RECIPE.json`, plus tar, make, python3, autoconf, automake and libtool.

```
export ANDROID_NDK_HOME=<Android NDK, revision as in BUILD-RECIPE.json>
bash BUILD-FROM-BUNDLE.sh                 # all ABIs; or: --abi arm64-v8a
```

To build a modified library, edit the unpacked source under `work/src/` and run
`bash BUILD-FROM-BUNDLE.sh --keep-source`.

To replace it in the app see `RELINK_INSTRUCTIONS.md`: put the rebuilt `libdivecomputer.so` of your device's ABI into a
copy of the app package, align it, sign it with your own key and install it.

## iOS

Needs macOS with Xcode, plus autoconf, automake and libtool. `ios/README.md` names the Xcode version and the SHA-256 of
the released framework.

```
bash ios/BUILD-FROM-BUNDLE-ios.sh                # unmodified, as released
bash ios/BUILD-FROM-BUNDLE-ios.sh --keep-source  # after you edited work/src/
```

To replace it in the app see `ios/RELINK_INSTRUCTIONS.md`, which also names the limits Apple's signing sets.
