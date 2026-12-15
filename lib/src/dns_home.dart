import 'package:flutter/material.dart';
import 'dns_profile.dart';
import 'dns_validator.dart';
import 'desktop_dns.dart';
import 'platform_dns.dart';
import 'profile_store.dart';

class DnsHome extends StatefulWidget {
  const DnsHome({super.key, required this.store});
  final ProfileStore store;
  @override
  State<DnsHome> createState() => _DnsHomeState();
}
class _DnsHomeState extends State<DnsHome> {
  late List<DnsProfile> profiles;
  String? selectedId;
  @override
  void initState() { super.initState(); profiles = widget.store.all(); selectedId = profiles.isEmpty ? null : profiles.first.id; }
  DnsProfile? get selected {
    for (final p in profiles) { if (p.id == selectedId) return p; }
    return null;
  }
  Future<void> addAdGuardProfile() async {
    const address = 'dns.adguard-dns.com';
    DnsProfile? existing;
    for (final profile in profiles) {
      if (profile.address.toLowerCase() == address) {
        existing = profile;
        break;
      }
    }
    final existingProfile = existing;
    if (existingProfile != null) {
      setState(() => selectedId = existingProfile.id);
      _message('AdGuard DNS selected. Tap Configure system DNS to open Android Private DNS.');
      return;
    }
    final now = DateTime.now();
    final profile = DnsProfile(
      id: now.microsecondsSinceEpoch.toString(),
      name: 'AdGuard DNS (Ad & Tracker Blocking)',
      address: address,
      type: DnsInputType.hostname,
      createdAt: now,
    );
    await widget.store.save(profile);
    if (!mounted) return;
    setState(() {
      profiles = widget.store.all();
      selectedId = profile.id;
    });
    _message('AdGuard DNS added and selected. Tap Configure system DNS to activate it in Android.');
  }

  Future<void> addProfile() async {
    final result = await showDialog<DnsProfile>(context: context, builder: (_) => const _AddProfileDialog());
    if (result == null) return;
    await widget.store.save(result);
    setState(() { profiles = widget.store.all(); selectedId = result.id; });
  }
  Future<void> applySelected() async {
    final p = selected;
    if (p == null) return;
    final platform = Theme.of(context).platform;
    if (platform == TargetPlatform.android && p.type == DnsInputType.hostname) {
      final opened = await PlatformDns.openAndroidPrivateDnsSettings();
      if (!mounted) return;
      _message(opened ? 'Android Private DNS opened. Select “Private DNS provider hostname”, enter ${p.address}, and tap Save.' : 'This device does not expose a direct Private DNS screen. Open Wi-Fi/network settings and find Private DNS.');
      return;
    }
    if (platform == TargetPlatform.android) {
      if (p.type == DnsInputType.ipv4 || p.type == DnsInputType.ipv6) {
        final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
          title: const Text('Start DNS-only VPN?'),
          content: Text('Android will ask for VPN permission. Only DNS requests are routed to ${p.address}; other app traffic is not routed through this VPN. This IP-based mode uses standard DNS over UDP and is not encrypted. Starting it replaces any other active VPN. For encrypted DNS, use a provider hostname in Android Private DNS.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Continue')),
          ],
        ));
        if (confirmed != true) return;
        final started = await PlatformDns.startAndroidIpDnsVpn(p.address);
        if (mounted) _message(started
          ? 'VPN permission accepted and start requested. Android shows its VPN notification while active.'
          : 'DNS VPN was not started. Check the Android permission prompt and try again.');
      } else {
        _showGuidance(p);
      }
      return;
    }
    if (p.type == DnsInputType.hostname) {
      _message('Desktop system DNS settings require an IPv4 or IPv6 server address. Hostname profiles are supported by Android Private DNS.');
      return;
    }
    final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Change system DNS?'),
      content: Text('This changes DNS for the active network connection to ${p.address}. Your current DNS settings will be saved locally so you can restore them. Your operating system may ask for administrator approval.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Continue')),
      ],
    ));
    if (confirmed != true) return;
    try {
      final message = await DesktopDns.apply(p.address);
      if (mounted) _message(message);
    } catch (error) {
      if (mounted) _message('DNS was not applied: $error');
    }
  }

  Future<void> restoreDns() async {
    try {
      final message = await DesktopDns.restore();
      if (mounted) _message(message);
    } catch (error) {
      if (mounted) _message('Could not restore DNS: $error');
    }
  }
  void _showGuidance(DnsProfile p) {
    final platform = Theme.of(context).platform;
    final instructions = switch (platform) {
      TargetPlatform.android || TargetPlatform.fuchsia =>
        'Android Private DNS accepts a provider hostname, not a bare IP. IP-based system DNS requires an explicitly approved DNS VPN or network configuration. This version saves and validates the IP but does not activate it.',
      TargetPlatform.windows =>
        'Open Settings → Network & Internet → your connection → DNS server assignment → Edit. Add ${p.address}. Administrator permission may be required.',
      TargetPlatform.macOS =>
        'Open System Settings → Network → your connection → Details → DNS, then add ${p.address}.',
      TargetPlatform.linux =>
        'Use your network manager (such as NetworkManager) to add ${p.address} to the active connection DNS list.',
      _ => 'Use operating-system network settings to add ${p.address}.',
    };
    showDialog<void>(context: context, builder: (_) => AlertDialog(
      title: const Text('Configure system DNS'),
      content: Text(instructions),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Got it'))],
    ));
  }
  Future<void> editProfile(DnsProfile profile) async {
    final result = await showDialog<DnsProfile>(
      context: context,
      builder: (_) => _AddProfileDialog(initial: profile),
    );
    if (result == null) return;
    await widget.store.save(result);
    setState(() { profiles = widget.store.all(); selectedId = result.id; });
  }

  Future<void> removeProfile(DnsProfile p) async {
    await widget.store.delete(p.id);
    setState(() { profiles = widget.store.all(); selectedId = profiles.isEmpty ? null : profiles.first.id; });
  }
  void _message(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final current = selected;
    return Scaffold(
      appBar: AppBar(title: const Text('Private DNS Injector', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [IconButton(tooltip: 'Add DNS profile', onPressed: addProfile, icon: const Icon(Icons.add_circle_outline)), const SizedBox(width: 8)]),
      body: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 850),
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(colors: [Color(0xFF173B49), Color(0xFF17213B)])),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.shield_moon_outlined, size: 38, color: Color(0xFF55D6BE)),
              SizedBox(height: 14), Text('Your DNS. Your choice.', style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
              SizedBox(height: 6), Text('Manage personal DNS profiles locally. Applying system DNS requires operating-system support and your approval.', style: TextStyle(color: Colors.white70, height: 1.4)),
            ])),
          const SizedBox(height: 24),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('DNS PROFILES', style: TextStyle(letterSpacing: 1.2, fontWeight: FontWeight.bold)),
            Wrap(spacing: 4, children: [
              TextButton.icon(onPressed: addAdGuardProfile, icon: const Icon(Icons.shield_outlined), label: const Text('Add AdGuard')),
              TextButton.icon(onPressed: addProfile, icon: const Icon(Icons.add), label: const Text('Add profile')),
            ]),
          ]),
          const SizedBox(height: 10),
          if (profiles.isEmpty) Card(child: Padding(padding: const EdgeInsets.all(26), child: Column(children: [
            const Icon(Icons.dns_outlined, size: 42, color: Colors.white54), const SizedBox(height: 12),
            const Text('No DNS profiles yet'), const SizedBox(height: 5),
            const Text('Add a hostname or IP address to begin.', style: TextStyle(color: Colors.white60)),
            const SizedBox(height: 14), FilledButton.icon(onPressed: addAdGuardProfile, icon: const Icon(Icons.shield_outlined), label: const Text('Add AdGuard DNS')),
            TextButton.icon(onPressed: addProfile, icon: const Icon(Icons.add), label: const Text('Add custom DNS')), 
          ])))
          else ...profiles.map((p) => Card(child: RadioListTile<String>(
            value: p.id, groupValue: selectedId, onChanged: (v) => setState(() => selectedId = v),
            title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${p.address}\\n${p.type.name.toUpperCase()}', style: const TextStyle(color: Colors.white60)),
            isThreeLine: true,
            secondary: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: 'Edit profile', onPressed: () => editProfile(p), icon: const Icon(Icons.edit_outlined)),
              IconButton(tooltip: 'Delete profile', onPressed: () => removeProfile(p), icon: const Icon(Icons.delete_outline)),
            ]),
          ))),
          const SizedBox(height: 18),
          FilledButton.icon(onPressed: current == null ? null : applySelected, icon: const Icon(Icons.settings_ethernet),
            label: const Padding(padding: EdgeInsets.symmetric(vertical: 13), child: Text('Configure system DNS'))),
          if (Theme.of(context).platform == TargetPlatform.android) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: () async {
              final stopped = await PlatformDns.stopAndroidIpDnsVpn();
              if (mounted) _message(stopped ? 'DNS VPN stop requested.' : 'Could not stop the DNS VPN.');
            }, icon: const Icon(Icons.stop_circle_outlined), label: const Text('Stop DNS VPN')),
          ],
          if (Theme.of(context).platform == TargetPlatform.windows ||
              Theme.of(context).platform == TargetPlatform.linux ||
              Theme.of(context).platform == TargetPlatform.macOS) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: restoreDns, icon: const Icon(Icons.settings_backup_restore),
              label: const Text('Restore previous DNS settings')),
          ],
          const SizedBox(height: 12),
          const Text('This app does not display Connected until the operating system confirms an active DNS configuration. It never silently changes network settings.',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 12)),
        ])))),
    );
  }
}
class _AddProfileDialog extends StatefulWidget {
  const _AddProfileDialog({this.initial});
  final DnsProfile? initial;
  @override
  State<_AddProfileDialog> createState() => _AddProfileDialogState();
}
class _AddProfileDialogState extends State<_AddProfileDialog> {
  final nameController = TextEditingController();
  final addressController = TextEditingController();
  String? error;
  @override
  void initState() {
    super.initState();
    nameController.text = widget.initial?.name ?? '';
    addressController.text = widget.initial?.address ?? '';
  }
  @override
  void dispose() { nameController.dispose(); addressController.dispose(); super.dispose(); }
  void save() {
    final address = addressController.text.trim();
    final type = DnsValidator.detect(address);
    if (nameController.text.trim().isEmpty || type == null) {
      setState(() => error = 'Enter a profile name and valid hostname, IPv4 or IPv6 address.');
      return;
    }
    final now = DateTime.now();
    Navigator.pop(context, DnsProfile(
      id: widget.initial?.id ?? now.microsecondsSinceEpoch.toString(),
      name: nameController.text.trim(), address: address, type: type,
      createdAt: widget.initial?.createdAt ?? now));
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? 'Add DNS profile' : 'Edit DNS profile'),
    content: SizedBox(width: 420, child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextField(controller: nameController, autofocus: true, decoration: const InputDecoration(labelText: 'Profile name', hintText: 'My personal DNS')),
      const SizedBox(height: 12),
      TextField(controller: addressController, keyboardType: TextInputType.url,
        decoration: const InputDecoration(labelText: 'DNS hostname or IP', hintText: 'dns.example.com or 1.1.1.1')),
      if (error != null) ...[const SizedBox(height: 10), Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))],
    ])),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), FilledButton(onPressed: save, child: Text(widget.initial == null ? 'Save profile' : 'Update profile'))],
  );
}
