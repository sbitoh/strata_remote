import 'package:shared_preferences/shared_preferences.dart';

/// 所有接口信息均由用户填写（开源通用，不内置任何地址/密钥）。
class SettingsStore {
  SettingsStore._();
  static final SettingsStore instance = SettingsStore._();

  static const kInferenceUrl = 'inference_url'; // 推理接口（/v1/*，共享口）
  static const kAdminUrl = 'admin_url'; // 管理接口（/api/*，宿主口，需用户自行代理）
  static const kApiKey = '***'; // 可选鉴权密钥
  static const kWolMac = 'wol_mac';
  static const kWolBroadcast = 'wol_broadcast';
  static const kWolPort = 'wol_port';
  static const kLaunchCmd = 'launch_cmd'; // 启动 Strata 的命令行
  static const kStopCmd = 'stop_cmd'; // 停止 Strata 的命令行
  static const kSshHost = 'ssh_host'; // 电脑 SSH 地址（host:port），用于远程关机
  static const kSshUser = 'ssh_user'; // 电脑 SSH 用户名
  static const kSshPass = 'ssh_pass'; // 电脑 SSH 密码

  SharedPreferences? _prefs;
  final Map<String, String> _data = {};

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _prefs = p;
    _data[kInferenceUrl] = p.getString(kInferenceUrl) ?? '';
    _data[kAdminUrl] = p.getString(kAdminUrl) ?? '';
    _data[kApiKey] = p.getString(kApiKey) ?? '';
    _data[kWolMac] = p.getString(kWolMac) ?? '';
    _data[kWolBroadcast] = p.getString(kWolBroadcast) ?? '';
    _data[kWolPort] = p.getString(kWolPort) ?? '';
    _data[kLaunchCmd] = p.getString(kLaunchCmd) ?? '';
    _data[kStopCmd] = p.getString(kStopCmd) ?? '';
    _data[kSshHost] = p.getString(kSshHost) ?? '';
    _data[kSshUser] = p.getString(kSshUser) ?? '';
    _data[kSshPass] = p.getString(kSshPass) ?? '';
  }

  String get(String key) => _data[key] ?? '';

  int getWolPort() {
    final v = int.tryParse(get(kWolPort));
    return (v == null || v <= 0 || v > 65535) ? 9 : v;
  }

  Future<void> set(String key, String value) async {
    _data[key] = value;
    await _prefs?.setString(key, value);
  }

  bool get hasInference => get(kInferenceUrl).trim().isNotEmpty;
  bool get hasAdmin => get(kAdminUrl).trim().isNotEmpty;
}