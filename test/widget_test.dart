import 'package:flutter_test/flutter_test.dart';

import 'package:ble_weight_scale/main.dart';

void main() {
  testWidgets('App shows the scan page title', (WidgetTester tester) async {
    await tester.pumpWidget(const BleWeightScaleApp());
    await tester.pump();

    expect(find.text('BLE Weight Scale'), findsOneWidget);
  });
}
