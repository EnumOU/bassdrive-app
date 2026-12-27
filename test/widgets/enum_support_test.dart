import 'package:bassdrive_radio/widgets/enum_support.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('feedback stays private, can omit details and retries safely',
      (tester) async {
    final requests = <Map<String, String>>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: FeedbackDialog(
      details: '1.2 · web',
      send: (fields) async {
        requests.add(fields);
        if (requests.length == 1) throw Exception('Offline');
      },
    ))));
    await tester.tap(find.text('Send'));
    expect(requests, isEmpty);
    await tester.enterText(find.byType(TextField).first, 'Please add a timer');
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Please add a timer'), findsOneWidget);
    expect(requests.single, {
      'id': isNotEmpty,
      'message': 'Please add a timer',
      'email': '',
      'details': '',
      'category': 'other',
      'app': 'bassdrive'
    });
    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(requests.last, requests.first);
    expect(find.text('Thanks for your feedback'), findsOneWidget);
  });
}
