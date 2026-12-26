# Replace libdivecomputer in the iOS app

These instructions are for a recipient who wants to run the iOS app with a modified libdivecomputer. They describe
general Apple platform practice. They are not legal advice.

## How the app uses the library

The app ships libdivecomputer unmodified as a separate dynamic framework, `Frameworks/libdivecomputer.framework`.
The app's own code names it as a dynamic dependency (`@rpath/libdivecomputer.framework/libdivecomputer`), and the
system's dynamic linker loads it at run time. None of the library's code is copied into the app's own binary. A
replacement framework is therefore picked up without rebuilding anything else, provided it keeps the same install name
and stays interface-compatible.

The build leaves the library's three firmware update functions (`hw_ostc_device_fwupdate`, `hw_ostc3_device_fwupdate`,
`divesystem_idive_device_fwupdate`) out of the list of exported functions. The app calls none of them. The linker then
drops the code only they reach, the library's AES code among it. No source file is changed, and a replacement may export
them.

## 1. Rebuild the framework

You need macOS with Xcode, plus autoconf, automake and libtool. Run the script from the root of this repository:

```
bash ios/BUILD-FROM-BUNDLE-ios.sh                # unmodified, as released
bash ios/BUILD-FROM-BUNDLE-ios.sh --keep-source  # after you edited work/src/
```

The script:

1. verifies the root `SHA256SUMS`;
2. unpacks the source archive and generates `configure`;
3. builds the library for `iphoneos arm64` with the flags of the released build, which are written in the script;
4. writes `work/out/ios_arm64/libdivecomputer.framework` and prints its SHA-256 and whether it equals the released
   build. `README.md` names that build and its Xcode version. A modified library is naturally different.

## 2. Replace it and re-sign

1. In an unencrypted app bundle, replace `Frameworks/libdivecomputer.framework/libdivecomputer` with the rebuilt
   binary.
2. Sign the framework, then the app, with your own Apple identity.
3. Install the app with Xcode or `xcrun devicectl`.

Limits on iOS:

- Copies installed from the App Store or TestFlight are encrypted by Apple and cannot be re-signed; the steps need an
  unencrypted app bundle, which is not published here.
- A free personal team cannot sign our bundle identifier; the re-signed app needs a bundle identifier of its own.
- A personal team cannot grant the app's entitlements; features that depend on them (push notifications, Sign in
  with Apple, and the like) stop working.
- Provisioning profiles of a free personal team expire after 7 days; the app then has to be signed and installed
  again.

An app signed with a different identity cannot update the installed app. Delete the installed app first, and back up
any data stored only on the device.
