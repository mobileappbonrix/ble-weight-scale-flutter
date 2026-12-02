import 'package:flutter/material.dart';

import 'scan_page.dart';

void main() {
  runApp(const BleWeightScaleApp());
}

class BleWeightScaleApp extends StatelessWidget {
  const BleWeightScaleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BLE Weight Scale',
      theme: ThemeData(colorSchemeSeed: Colors.blue, useMaterial3: true),
      home: const ScanPage(),
    );
  }
}
