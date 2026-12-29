import 'package:bassdrive_radio/widgets/enum_support.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Settings opens the BassDrive feedback form externally',
      (tester) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: EnumSupport())));
    expect(find.text('Get help'), findsNothing);
    await tester.tap(find.text('Send feedback'));
    await tester.pumpAndSettle();
    expect(calls.single.method, 'launch');
    expect(calls.single.arguments['url'],
        'https://enum.ee/feedback.html?app=bassdrive');
    expect(calls.single.arguments['useWebView'], isFalse);
    expect(calls.single.arguments['useSafariVC'], isFalse);
    expect(find.byType(AlertDialog), findsNothing);
  });
}
