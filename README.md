<div align="center">

<img src="icon.png" width="120">

# ResSet 27

**Set a custom display resolution on iOS 27.**<br>
An experimental resolution changer, based on ResSet16 and adapted for hotd0g.

[![Release](https://img.shields.io/github/v/release/Jond-ie/ResSet27?include_prereleases&label=release&color=9d8df1&cacheSeconds=3600)](../../releases)
![iOS 17–27](https://img.shields.io/badge/iOS-17–27-555)
![Sideload](https://img.shields.io/badge/sideload-unsigned%20IPA-555)

**[Download](../../releases)** · **[Report a bug](../../issues)** · **[Discord](https://discord.gg/PGwp7q2xW2)** · **[X @Jond_ie](https://x.com/Jond_ie)**

<img src="screenshots/main.png" width="40%" alt="The ResSet 27 editor: native and saved dimensions, width and height fields, aspect-ratio lock"> <img src="screenshots/presets.png" width="40%" alt="The preset list, grouping iPhones and iPads by resolution">

</div>

### What it does

- **Pick a preset** for the current device, or set **width and height** by hand, with an optional aspect-ratio lock.
- **Apply from the app.** It writes the preference, then resprings.
- **Reset** clears the override and returns to the native dimensions.

> Tested on iPhone 17e, iOS 27.0.1. The rest of the iOS 17 to 27 range isn't verified yet. A device restart is sometimes needed before iOS shows the new resolution.

---

## How it works

iOS reads the rendering canvas size from `com.apple.iokit.IOMobileGraphicsFamily.plist`, as the integers `canvas_width` and `canvas_height`. ResSet 27 writes that plist directly. The app's own sandbox doesn't reach `/var/mobile`, so it goes through a hotd0g-based bridge that extends the sandbox for that one path. A respring applies the change; SpringBoard sometimes needs a full restart to pick it up.

## Install

Download the IPA from [Releases](../../releases). It's unsigned, so sign it with your own certificate and provisioning profile before installing.

ResSet 27 writes the resolution through the iCloud Drive (CloudDocs) file provider, so the signed app needs its iCloud container. When you sign, turn on **Match provisioning identifier** and **Enable push notifications** so the profile isn't trimmed, and keep **iCloud Drive** on in Settings. Without this you get `no carrier bookmark`, or Apply does nothing.

1. Open ResSet 27 on the target device.
2. Pick a preset, or enter width and height.
3. Tap **Save**, then **Apply Changes**.
4. If the resolution hasn't changed once the respring finishes, restart the device.
5. Use **Reset** to clear the override and return to native.

## Build

Open `ResSet27.xcodeproj` in Xcode. Signing is configured locally; no developer team identifier is in the repository. On Xcode 27.1, the command-line build needs the Swift plugin sandbox disabled, or the local macro server can return a malformed response:

```sh
xcodebuild -project ResSet27.xcodeproj -scheme ResSet27 -sdk iphoneos -configuration Release \
  -derivedDataPath /tmp/ResSet27-derived \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  OTHER_SWIFT_FLAGS='-disable-sandbox' build
```

The output is unsigned, for inspection and packaging, and still needs a device provisioning profile before iOS will install it.

## Bugs and ideas

Open an [issue](../../issues) with your iPhone, iOS version and what happened. Questions go in the [Discord](https://discord.gg/PGwp7q2xW2).

---

<details>
<summary><b>Credits and licences</b></summary>

- **sourcelocation** created ResSet16, the reference for the resolution editor.
- **Simon Münch (lostfnm)** wrote hotd0g.
- The SpringBoard refresh view comes from **GestaltX** (credits Nouvborne/Ketamine, neonmodder123, skadz108 and rooootdev/neospring).
- **[DeviceKit](https://github.com/devicekit/DeviceKit)** supplied model identifiers. **[iOS Resolution](https://www.ios-resolution.com/)** supplied display dimensions.

`Hotd0gShim` and `NeoSpringView` are GPL-3.0. The full notices are in [NOTICES.md](NOTICES.md) and [LICENSES/](LICENSES/).
</details>
