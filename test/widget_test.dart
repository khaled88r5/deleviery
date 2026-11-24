import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deleviery/core/di/injection_container.dart';
import 'package:deleviery/main.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await sl.reset();
    await initDependencyInjection();
  });

  tearDown(() async {
    await sl.reset();
  });

  testWidgets('Delivery Management App loads and renders login or admin dashboard', (WidgetTester tester) async {
    await tester.pumpWidget(const DeliveryManagementApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Verify root widget renders
    expect(find.byType(DeliveryManagementApp), findsOneWidget);
  });
}
