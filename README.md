# Private DNS Injector

Login-free Flutter app for managing personal DNS profiles on Android phones/TV, Windows, Linux and macOS.

## MVP included
- Local-only profiles; no account, remote backend, tracking or browsing-history collection.
- Hostname, IPv4 and IPv6 validation.
- Android: opens system Private DNS settings for the user to configure a DNS-over-TLS hostname.
- Android TV launcher support and responsive remote-friendly layout.
- Clear manual setup guidance for IP addresses and desktop platforms.

## Important limitations
Android native Private DNS accepts a provider hostname, not a bare IP. IP-based system-wide DNS requires an explicitly authorized VPN/DNS engine or supported network configuration; this MVP validates and saves IP profiles but does not activate them. Desktop native DNS adapters are not yet implemented. The app never reports Connected without OS confirmation. A DNS IP alone does not mean encrypted DNS.

## Run
Install Flutter stable, then run `flutter pub get` and `flutter run`.

## Build
`flutter build apk --release` and `flutter build appbundle --release`.
Desktop builds must run on their respective operating systems.

Always obtain user authorization before modifying system network settings and provide a recovery path.