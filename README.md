# libdivecomputer: corresponding source

The Android app by DanBlue Labs loads libdivecomputer as a separate shared object (`libdivecomputer.so`). This
repository holds what is needed to obtain, rebuild and replace that library. It does not hold the app's own code.

## Version

- libdivecomputer `v0.9.0-94-g0194f09d91c8` (development revision `0.10.0-devel`, committed 2026-11-16; 94 commits
  after release v0.9.0; there is no later release)
- Upstream commit `0194f09d91c850b18480e73a9fa7b276c926043c`, <https://github.com/libdivecomputer/libdivecomputer>
- Source archive `source/libdivecomputer-0.9.0-94-g0194f09d91c8.tar.gz`, SHA-256
  `2cb509e3cf411e7b6d80835eba9684a5b7a44c69a3e6f81f5b6835f39b6a7d8b`
- Licence: LGPL-2.1-or-later (`LICENSE`, identical to `COPYING`)
- Modifications: none. The library is built unmodified; there are no patches.

## Rebuild

Needs the Android NDK revision named in `BUILD-RECIPE.json`, plus tar, make, python3, autoconf, automake and libtool.

```
export ANDROID_NDK_HOME=<Android NDK, revision as in BUILD-RECIPE.json>
bash BUILD-FROM-BUNDLE.sh                 # all ABIs; or: --abi arm64-v8a
```

To build a modified library, edit the unpacked source under `work/src/` and run
`bash BUILD-FROM-BUNDLE.sh --keep-source`.

## Replace the library in the app

See `RELINK_INSTRUCTIONS.md`: put the rebuilt `libdivecomputer.so` of your device's ABI into a copy of the app
package, align it, sign it with your own key and install it.
