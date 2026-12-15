enum DnsInputType { hostname, ipv4, ipv6 }
class DnsProfile {
  const DnsProfile({required this.id, required this.name, required this.address, required this.type, this.createdAt});
  final String id, name, address;
  final DnsInputType type;
  final DateTime? createdAt;
  Map<String, Object?> toMap() => {'id': id, 'name': name, 'address': address, 'type': type.name, 'createdAt': createdAt?.toIso8601String()};
  factory DnsProfile.fromMap(Map<String, dynamic> map) => DnsProfile(
    id: map['id'] as String, name: map['name'] as String, address: map['address'] as String,
    type: DnsInputType.values.firstWhere((e) => e.name == map['type'], orElse: () => DnsInputType.hostname),
    createdAt: DateTime.tryParse(map['createdAt'] as String? ?? ''),
  );
}
