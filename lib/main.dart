import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'src/dns_home.dart';
import 'src/profile_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(PrivateDnsApp(store: ProfileStore(await SharedPreferences.getInstance())));
}

class PrivateDnsApp extends StatelessWidget {
  const PrivateDnsApp({super.key, required this.store});
  final ProfileStore store;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Private DNS Injector',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF55D6BE), brightness: Brightness.dark),
      scaffoldBackgroundColor: const Color(0xFF0B1020),
      cardTheme: const CardThemeData(color: Color(0xFF151D32), elevation: 0),
    ),
    home: DnsHome(store: store),
  );
}
