import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:private_dns_injector/main.dart';
import 'package:private_dns_injector/src/profile_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows the DNS profile manager without a login screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(PrivateDnsApp(store: ProfileStore(prefs)));
    await tester.pumpAndSettle();

    expect(find.text('Private DNS Injector'), findsOneWidget);
    expect(find.text('Your DNS. Your choice.'), findsOneWidget);
    expect(find.text('No DNS profiles yet'), findsOneWidget);
  });
}
