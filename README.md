# Private DNS Injector

A login-free Flutter DNS manager for Android phones, Android TV, Windows, Linux and macOS. Profiles and recovery data stay on the device; there is no account, analytics backend or browsing-history collection.

## Current features

- Add, edit, select and delete DNS profiles.
- Validate hostnames, IPv4 and IPv6 addresses.
- Android hostname mode opens native Android Private DNS settings. Enter the provider hostname and save it there; Android owns the encrypted DNS-over-TLS connection.
- Android IP mode starts a user-approved DNS-only VPN. It intercepts IPv4 and IPv6 DNS requests addressed to the VPN's virtual resolvers and forwards them to the selected IPv4 or IPv6 DNS server over standard UDP port 53. Other app traffic is not routed through the VPN.
- Android TV launcher entry is included; the same Android DNS modes are available with the Flutter UI.
- Windows, Linux (NetworkManager) and macOS can apply IPv4/IPv6 DNS to the active network connection after administrator approval.
- Desktop previous DNS settings are saved locally and can be restored from the app.
- No Connected badge is shown merely because a profile was saved.

## Security and platform limitations

- Android native Private DNS is the preferred encrypted option and requires a provider hostname that supports DNS-over-TLS. The user must confirm/save it in Android Settings.
- Android IP mode supports IPv4 and IPv6 upstream servers and uses ordinary, unencrypted DNS-over-UDP. An IP address alone does not mean encrypted DNS. An encrypted DoH/DoT forwarding engine is not implemented yet.
- Desktop system DNS settings accept server IP addresses, not provider hostnames. Desktop DNS changes affect the active network connection and may need to be repeated after switching networks.
- Windows uses PowerShell network cmdlets with UAC elevation. Linux currently targets NetworkManager and uses pkexec. macOS uses networksetup with administrator authorization.
- DNS-only VPN routing does not override apps that use their own hard-coded DNS or encrypted DNS implementation.
- Android TV device/OEM behavior and all OS versions still require real-device testing. CI compilation is not proof of runtime connectivity.
- If a desktop elevation prompt is cancelled, the change should fail rather than be reported as applied. Use the Restore previous DNS settings control to return to the saved configuration.

## Build

Install Flutter stable and run:

```sh
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release
```

Desktop builds must run on their respective operating systems:

```sh
flutter build windows --release
flutter build linux --release
flutter build macos --release
```

GitHub Actions workflows build Android APK and Windows/Linux/macOS release targets and run tests. The CI Android APK uses a debug signing key for installation/testing only; configure a private release keystore before publishing to an app store or distributing production updates.

## Privacy

All profiles and desktop DNS recovery information are stored locally using SharedPreferences. The Android DNS VPN does not capture general app traffic, inspect page contents, or store DNS query history. DNS requests are sent to the DNS server selected by the user.
