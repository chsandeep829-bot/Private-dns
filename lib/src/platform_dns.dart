import 'package:flutter/services.dart';

class PlatformDns {
  static const _channel = MethodChannel('app.sandeep.private_dns/system');

  static Future<bool> openAndroidPrivateDnsSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openPrivateDnsSettings') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> startAndroidIpDnsVpn(String address) async {
    try {
      return await _channel.invokeMethod<bool>('startIpDnsVpn', {'address': address}) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> stopAndroidIpDnsVpn() async {
    try {
      return await _channel.invokeMethod<bool>('stopIpDnsVpn') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
