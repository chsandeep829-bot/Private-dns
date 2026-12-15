import 'package:flutter_test/flutter_test.dart';
import 'package:private_dns_injector/src/dns_profile.dart';
import 'package:private_dns_injector/src/dns_validator.dart';
void main() {
  test('hostname validation', () => expect(DnsValidator.detect('dns.example.com'), DnsInputType.hostname));
  test('IPv4 validation', () => expect(DnsValidator.detect('1.1.1.1'), DnsInputType.ipv4));
  test('IPv6 validation', () => expect(DnsValidator.detect('2606:4700:4700::1111'), DnsInputType.ipv6));
  test('reject URL and malformed host', () {
    expect(DnsValidator.detect('https://dns.example/dns-query'), isNull);
    expect(DnsValidator.detect('not a host'), isNull);
  });
}
