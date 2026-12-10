import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesService {
  static const borderRadiusKey = 'border_radius_key'; // double
  static const themeIndexKey = 'theme_index_key'; // int
  static const brightnessGreyKey = 'brightness_grey_key'; // String
  static const desktopWindowWidthKey = 'desktop_window_width_key'; // double
  static const desktopWindowHeightKey = 'desktop_window_height_key'; // double
  static const historyKey = 'history_key'; // List<String>

  static late final SharedPreferences _p;

  /// Init
  static Future<void> init() async {
    _p = await SharedPreferences.getInstance();
  }

  static bool? getBool(String key) => _p.getBool(key);
  static double? getDouble(String key) => _p.getDouble(key);
  static int? getInt(String key) => _p.getInt(key);
  static String? getString(String key) => _p.getString(key);
  static List<String>? getStringList(String key) => _p.getStringList(key);

  static Future<bool> setValue(String key, dynamic content) async {
    if (content is String) {
      return _p.setString(key, content);
    } else if (content is bool) {
      return _p.setBool(key, content);
    } else if (content is int) {
      return _p.setInt(key, content);
    } else if (content is double) {
      return _p.setDouble(key, content);
    } else if (content is List<String>) {
      return _p.setStringList(key, content);
    }
    return false;
  }
}
