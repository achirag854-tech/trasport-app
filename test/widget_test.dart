import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/app.dart';
import 'package:chiragtimepass/shared/repositories/demo_marketplace_repository.dart';

void main() {
  testWidgets('Role routing, Customer/Driver/Admin dashboards & localization smoke test', (
    WidgetTester tester,
  ) async {
    // Test small phone screen (320 x 640) for overflow resilience
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final repo = DemoMarketplaceRepository();
    await tester.pumpWidget(TransportMarketplaceApp(repository: repo));
    await tester.pumpAndSettle();

    // Auth screen loads with demo role cards
    expect(find.text('Customer: Chirag Patel'), findsOneWidget);

    // Switch language to Gujarati and verify localized title
    await tester.tap(find.text('ગુજરાતી'));
    await tester.pumpAndSettle();
    expect(find.text('ટ્રાન્સપોર્ટ'), findsOneWidget);

    // Switch back to English and sign in as Customer
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Customer: Chirag Patel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customer: Chirag Patel'));
    await tester.pumpAndSettle();

    expect(find.text('SEND GOODS'), findsOneWidget);
    expect(find.textContaining('Rajkot → Surat'), findsOneWidget);

    // Open SEND GOODS 3-step form
    await tester.tap(find.text('SEND GOODS'));
    await tester.pumpAndSettle();
    expect(find.text('1. Pickup & Delivery Location'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Sign out and verify Driver dashboard
    await repo.signOut();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Verified Driver: Ramesh Jadeja'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verified Driver: Ramesh Jadeja'));
    await tester.pumpAndSettle();

    expect(find.text('FIND LOADS'), findsOneWidget);

    // Sign out and verify Admin dashboard
    await repo.signOut();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Admin: Platform Admin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Admin: Platform Admin'));
    await tester.pumpAndSettle();

    expect(find.text('Admin Overview'), findsOneWidget);
  });
}
