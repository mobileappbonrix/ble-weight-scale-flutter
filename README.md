# BLE Weight Scale

A minimal Flutter demo app for connecting to a BLE weight scale: scan for nearby devices, connect, read the live weight, and disconnect. Reconnects automatically to the last-used device on app restart.

## Features

- Scan for nearby BLE devices and connect to one
- Auto-subscribes to the standard Bluetooth SIG Weight Scale service (`0x181D` / weight measurement `0x2A9D`) when present
- Falls back to a generic characteristic inspector for scales that use a vendor-specific/text protocol (e.g. cheap UART-bridge modules like BT05) — shows every discovered service/characteristic with its raw hex and decoded text so the right one can be identified
- Persists the last-connected device and auto-reconnects to it on app launch, with automatic retry if the connection drops
- Manual disconnect/connect controls

## Getting started

```bash
flutter pub get
flutter run
```

Requires a physical device with Bluetooth (BLE scanning/connection doesn't work in the iOS Simulator or most Android emulators).

### Permissions

- Android: `BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT`, and location permissions are requested at runtime (see `android/app/src/main/AndroidManifest.xml`).
- iOS: Bluetooth usage descriptions are set in `ios/Runner/Info.plist`.

## Project structure

- `lib/scan_page.dart` — device scan list, auto-reconnect-on-launch
- `lib/device_page.dart` — connect/disconnect, service discovery, live characteristic values
- `lib/weight_measurement.dart` — parser for the standard GATT Weight Measurement characteristic
- `lib/text_weight.dart` — fallback parser for plain-text/ASCII weight protocols
- `lib/device_prefs.dart` — persists the last-connected device for auto-reconnect
- `lib/ble_uuids.dart` — standard service/characteristic UUID constants

## Notes

Not every BLE weight scale implements the standard GATT Weight Scale service — many cheap scales use a proprietary service and send weight as plain text over a UART-bridge-style notify characteristic. If the standard service isn't found, open the device page's characteristic list to see each one's live raw value and identify the correct data source.
