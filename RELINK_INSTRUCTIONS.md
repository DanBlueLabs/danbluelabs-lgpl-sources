# Rebuild and replace libdivecomputer in the Android app

For the iOS app see `ios/RELINK_INSTRUCTIONS.md`.

These instructions are for a recipient who wants to modify libdivecomputer and run the app with the modified library.
They describe accepted general Android practice; they are not legal advice.

## How the app uses the library

The app ships libdivecomputer unmodified as a separate shared object, `lib/<abi>/libdivecomputer.so`, inside its Android
package. The app's own native bridge is a different shared object that names `libdivecomputer.so` as a dynamic dependency
(`NEEDED`) and is resolved by the Android loader at run time. None of the library's code is copied into the bridge. A
replacement `libdivecomputer.so` of the same ABI is therefore picked up without rebuilding anything else, provided it stays
interface-compatible: `BUILD-RECIPE.json` lists, under `appImportedSymbols`, every library function the app calls.

The build leaves the library's three firmware update functions (`hw_ostc_device_fwupdate`, `hw_ostc3_device_fwupdate`,
`divesystem_idive_device_fwupdate`) out of the list of exported functions. The app calls none of them. The linker then
drops the code only they reach, the library's AES code among it. No source file is changed, and a replacement may export
them.

## 1. Rebuild the library

```
mkdir bundle && tar xzf libdivecomputer-0.9.0-94-g0194f09d91c8-corresponding-source.tar.gz -C bundle
cd bundle/libdivecomputer-0.9.0-94-g0194f09d91c8-corresponding-source
export ANDROID_NDK_HOME=<Android NDK, revision as in BUILD-RECIPE.json>
bash BUILD-FROM-BUNDLE.sh                 # all ABIs; or: --abi arm64-v8a
```

The script verifies `SHA256SUMS`, unpacks `source/libdivecomputer-0.9.0-94-g0194f09d91c8.tar.gz`, generates its `configure` script with `autoreconf`
(the archive is the upstream commit as it is in the repository and carries none, so `autoconf`, `automake` and `libtool`
must be installed), and configures and builds the library with
the compiler, arguments and flags recorded in `BUILD-RECIPE.json`. It then strips a copy with the NDK's
`llvm-strip --strip-unneeded` (the same step app packaging applies) and prints its SHA-256 and which recorded reference build it equals.
To build your modification, edit the unpacked source under `work/src/libdivecomputer-0.9.0-94-g0194f09d91c8/` and run
`bash BUILD-FROM-BUNDLE.sh --keep-source`, which builds that tree instead of unpacking the archive again. A modified
library naturally reports DIFFERENT from the reference builds.

## 2. Replace the library in the app package

Android only installs signed packages, so a modified package must be re-signed with your own key. This is the standard
procedure for running a modified library for your own use:

```
cp app.apk app-copy.apk
mkdir -p lib/arm64-v8a && cp work/out/stripped/arm64-v8a/libdivecomputer.so lib/arm64-v8a/
zip -0 -u app-copy.apk lib/arm64-v8a/libdivecomputer.so     # stored, not compressed, like the original entry
zipalign -f -P 16 4 app-copy.apk app-aligned.apk             # 16 KB page alignment for current Android versions
apksigner sign --ks <your.keystore> app-aligned.apk
apksigner verify app-aligned.apk
adb install app-aligned.apk
```

`zipalign` and `apksigner` are part of the Android SDK build tools. Use the ABI directory that matches your device.
If you obtained the app as several split packages from an app store, the native libraries are in the split for your ABI
(for example `split_config.arm64_v8a.apk`): replace the library there, sign every split with the same key of yours, and
install them together with `adb install-multiple`.

## 3. Installing a re-signed package

A package signed with a different key cannot update the installed app in place; Android rejects it. Uninstall the
original first. Data stored only on the device is removed when an app is uninstalled, so export or back up anything you
want to keep before you do.

## Scope

This bundle contains the library's complete corresponding source, its licence and notices, and the scripts and recipe that
control its compilation and packaging. It does not contain the app's own source code, which the library does not include
and which is not needed to rebuild or replace the library.
