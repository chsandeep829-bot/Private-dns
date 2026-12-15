import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:private_dns_injector/main.dart';
import 'package:private_dns_injector/src/profile_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> launchApp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(PrivateDnsApp(store: ProfileStore(prefs)));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the DNS profile manager without a login screen', (tester) async {
    await launchApp(tester);
    expect(find.text('Private DNS Injector'), findsOneWidget);
    expect(find.text('Your DNS. Your choice.'), findsOneWidget);
    expect(find.text('No DNS profiles yet'), findsOneWidget);
  });

  testWidgets('creates, edits and deletes a DNS profile', (tester) async {
    await launchApp(tester);
    await tester.tap(find.byTooltip('Add DNS profile'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Cloudflare DNS');
    await tester.enterText(find.byType(TextField).at(1), '1.1.1.1');
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(find.text('Cloudflare DNS'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Updated DNS');
    await tester.tap(find.text('Update profile'));
    await tester.pumpAndSettle();
    expect(find.text('Updated DNS'), findsOneWidget);
    expect(find.text('Cloudflare DNS'), findsNothing);

    await tester.tap(find.byTooltip('Delete profile'));
    await tester.pumpAndSettle();
    expect(find.text('No DNS profiles yet'), findsOneWidget);
  });
}
