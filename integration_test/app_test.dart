import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:photosift/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Starts with permission prompt or local gallery', (tester) async {
    app.main();
    for (int i = 0; i < 120 && find.text('PhotoSift').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.text('PhotoSift'), findsOneWidget);
  });
}
