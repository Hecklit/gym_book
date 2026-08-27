import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:gym_book/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('On-Device E2E Smoke & Core Navigation', () {
    testWidgets('Verify main navigation tabs and launch health', (tester) async {
      app.main();
      await tester.pumpAndSettle();

      // Verify Home Screen loaded
      expect(find.text('GymBook'), findsOneWidget);

      // Verify Navigation to Exercises
      await tester.tap(find.text('Exercises'));
      await tester.pumpAndSettle();
      expect(find.text('Exercise Library'), findsOneWidget);

      // Verify Navigation to History
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Workouts'), findsOneWidget);
      expect(find.text('Exercise Progress'), findsOneWidget);

      // Verify Navigation to Cloud & Sync
      await tester.tap(find.text('Cloud & Sync'));
      await tester.pumpAndSettle();
      expect(find.text('Google Drive Backup'), findsOneWidget);

      // Return to Home
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text('GymBook'), findsOneWidget);
    });
  });
}
