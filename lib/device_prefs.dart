import 'package:shared_preferences/shared_preferences.dart';

class SavedDevice {
  final String id;
  final String name;

  SavedDevice(this.id, this.name);
}

class DevicePrefs {
  static const _idKey = 'last_device_id';
  static const _nameKey = 'last_device_name';

  static Future<void> save(String id, String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_idKey, id);
    await prefs.setString(_nameKey, name);
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_idKey);
    await prefs.remove(_nameKey);
  }

  static Future<SavedDevice?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(_idKey);
    if (id == null) return null;
    return SavedDevice(id, prefs.getString(_nameKey) ?? 'Weight scale');
  }
}
