import 'package:flutter_test/flutter_test.dart';
import 'package:upi_tracker/main_shell.dart';

void main() {
  testWidgets('renders app shell navigation', (WidgetTester tester) async {
    await tester.pumpWidget(const UpiTrackerApp());
    await tester.pump();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('Insights'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });
}
