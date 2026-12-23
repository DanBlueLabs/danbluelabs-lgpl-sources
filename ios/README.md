# libdivecomputer in the iOS app: corresponding source

The iOS app by DanBlueLabs ships libdivecomputer unmodified as its own dynamically linked framework,
`Frameworks/libdivecomputer.framework`, which the app loads at run time. It is the same library as in the Android
app, built from the same source archive at the root of this repository (see the root `README.md` for the version, the
commit and the SHA-256). Licence: LGPL-2.1-or-later (`COPYING` at the root).

You can replace the embedded framework with a compatible modified build of the library and re-sign the app, within
the limits Apple's signing sets; `RELINK_INSTRUCTIONS.md` lists them.

- Rebuild the framework for iOS: `BUILD-FROM-BUNDLE-ios.sh`
- Replace it in the app: `RELINK_INSTRUCTIONS.md`

## The released build

| | |
|---|---|
| Library | `v0.9.0-94-g0194f09d91c8`, commit `0194f09d91c850b18480e73a9fa7b276c926043c`, no changes |
| Built with | Xcode 27.3 (27C47), iOS SDK 27.3, minimum iOS 16.0, arm64 |
| SHA-256 of the framework binary, before signing | `19d41fcadf82dd1c7b823a3a89de2a83ef9fe20ae73aa29e8325c99c37db7ac9` |

The binary in the installed app has other bytes, because Xcode adds a signature when it embeds the framework. To
compare one, remove the signature of a copy first: `codesign --remove-signature <copy>`. Another Xcode or SDK version
gives other bytes from the same source, because the SDK version is written into the binary.
