import 'dart:io';
import 'dns_profile.dart';
class DnsValidator {
  static DnsInputType? detect(String raw) {
    final value = raw.trim();
    if (value.isEmpty || value.contains('://') || value.contains('/') || value.contains(' ')) return null;
    final ip = InternetAddress.tryParse(value);
    if (ip != null) return ip.type == InternetAddressType.IPv4 ? DnsInputType.ipv4 : DnsInputType.ipv6;
    if (value.length > 253 || value.startsWith('.') || value.endsWith('.')) return null;
    final labels = value.split('.');
    if (labels.length < 2) return null;
    final valid = labels.every((label) => label.isNotEmpty && label.length <= 63 &&
      RegExp(r'^[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?$').hasMatch(label));
    return valid ? DnsInputType.hostname : null;
  }
}
