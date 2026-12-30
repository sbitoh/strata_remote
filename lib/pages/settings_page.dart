import 'package:flutter/material.dart';
import '../api.dart';
import '../settings.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late TextEditingController infC;
  late TextEditingController adminC;
  late TextEditingController keyC;
  late TextEditingController macC;
  late TextEditingController bcastC;
  late TextEditingController portC;
  late TextEditingController launchC;
  late TextEditingController stopC;
  late TextEditingController sshHostC;
  late TextEditingController sshUserC;
  late TextEditingController sshPassC;
  String _testResult = '';

  @override
  void initState() {
    super.initState();
    final s = SettingsStore.instance;
    infC = TextEditingController(text: s.get(SettingsStore.kInferenceUrl));
    adminC = TextEditingController(text: s.get(SettingsStore.kAdminUrl));
    keyC = TextEditingController(text: s.get(SettingsStore.kApiKey));
    macC = TextEditingController(text: s.get(SettingsStore.kWolMac));
    bcastC = TextEditingController(text: s.get(SettingsStore.kWolBroadcast));
    portC = TextEditingController(text: s.get(SettingsStore.kWolPort));
    launchC = TextEditingController(text: s.get(SettingsStore.kLaunchCmd));
    stopC = TextEditingController(text: s.get(SettingsStore.kStopCmd));
    sshHostC = TextEditingController(text: s.get(SettingsStore.kSshHost));
    sshUserC = TextEditingController(text: s.get(SettingsStore.kSshUser));
    sshPassC = TextEditingController(text: s.get(SettingsStore.kSshPass));
  }

  @override
  void dispose() {
    infC.dispose();
    adminC.dispose();
    keyC.dispose();
    macC.dispose();
    bcastC.dispose();
    portC.dispose();
    launchC.dispose();
    stopC.dispose();
    sshHostC.dispose();
    sshUserC.dispose();
    sshPassC.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final s = SettingsStore.instance;
    await s.set(SettingsStore.kInferenceUrl, infC.text.trim());
    await s.set(SettingsStore.kAdminUrl, adminC.text.trim());
    await s.set(SettingsStore.kApiKey, keyC.text.trim());
    await s.set(SettingsStore.kWolMac, macC.text.trim());
    await s.set(SettingsStore.kWolBroadcast, bcastC.text.trim());
    await s.set(SettingsStore.kWolPort, portC.text.trim());
    await s.set(SettingsStore.kLaunchCmd, launchC.text.trim());
    await s.set(SettingsStore.kStopCmd, stopC.text.trim());
    await s.set(SettingsStore.kSshHost, sshHostC.text.trim());
    await s.set(SettingsStore.kSshUser, sshUserC.text.trim());
    await s.set(SettingsStore.kSshPass, sshPassC.text.trim());
    setState(() => _testResult = '');
    messenger.showSnackBar(
      const SnackBar(content: Text('已保存')),
    );
  }

  Future<void> _test() async {
    setState(() => _testResult = '测试中…');
    final api = StrataApi(
      inferenceUrl: infC.text.trim(),
      adminUrl: adminC.text.trim(),
      apiKey: keyC.text.trim()
    );
    final lines = <String>[];
    if (api.hasInference) {
      try {
        final models = await api.getModels();
        lines.add('推理接口：正常（${models.length} 个模型）');
      } catch (e) {
        lines.add('推理接口：失败 — $e');
      }
    } else {
      lines.add('推理接口：未填写');
    }
    if (api.hasAdmin) {
      try {
        await api.getNative();
        lines.add('管理接口：正常');
      } catch (e) {
        lines.add('管理接口：失败 — $e');
      }
    } else {
      lines.add('管理接口：未填写（可选）');
    }
    setState(() => _testResult = lines.join('\n'));
  }

  /// 一个输入字段：标签 + 输入框，下方可附一行填写说明。
  Widget _field(TextEditingController c, String label, String hint,
      {bool obscure = false, bool multiline = false, TextInputType? keyboard,
       String? help}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: c,
            obscureText: obscure,
            maxLines: multiline ? 3 : 1,
            keyboardType: keyboard,
            decoration: InputDecoration(
              labelText: label,
              hintText: hint,
              border: const OutlineInputBorder(),
            ),
          ),
          if (help != null && help.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4),
              child: Text(
                help,
                style: TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('接口地址', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                _field(infC, '推理接口地址（必填）', '推理接口的完整地址',
                    help: 'Strata 推理接口的完整地址，例如 http://192.168.x.x:47832，或外网反代地址。必填。'),
                _field(adminC, '管理接口地址（可选）', '管理接口的完整地址',
                    help: 'Strata 管理接口地址，例如 http://192.168.x.x:47831。可选；需自行代理到局域网/外网后，手机才能访问。'),
                _field(keyC, 'API 密钥（可选）', '推理接口设置了密钥时填写',
                    help: '仅当推理接口设置了 API 密钥时填写，否则留空。', obscure: true),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.wifi_find),
                        label: const Text('连接测试'),
                        onPressed: _test,
                      ),
                    ),
                  ],
                ),
                if (_testResult.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_testResult, style: TextStyle(fontSize: 13)),
                  ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('远程开机（WoL）', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                _field(macC, '目标 MAC 地址', 'AA:BB:CC:DD:EE:FF',
                    help: '电脑网卡的 MAC 地址，形如 AA:BB:CC:DD:EE:FF。用于远程开机。'),
                _field(bcastC, '广播地址', '局域网广播地址，或公网 IP/域名',
                    help: '局域网广播地址，如 192.168.x.255；也可填公网 IP/域名（需路由器上配好 UDP 转发）。'),
                _field(portC, '端口', '9', keyboard: TextInputType.number,
                    help: 'WoL 端口，一般填 9。'),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('远程关机与启停（SSH）', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                _field(sshHostC, '电脑 SSH 地址', 'host:port，不填端口默认 22',
                    help: '电脑的 SSH 地址，形如 host:port，不填端口默认 22。用于远程关机，以及启动/停止 Strata。'),
                _field(sshUserC, 'SSH 用户名', '电脑登录用户名',
                    help: '电脑上的登录用户名。'),
                _field(sshPassC, 'SSH 密码', '电脑的登录密码',
                    help: '电脑的登录密码。', obscure: true),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Strata 启停命令', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                _field(launchC, '启动命令', '启动 Strata 的命令',
                    help: '经 SSH 在电脑上执行的启动命令，例如用 powershell 启动 strata-desktop.exe。', multiline: true),
                _field(stopC, '停止命令', '停止 Strata 的命令',
                    help: '经 SSH 在电脑上执行的停止命令，例如用 taskkill 结束 strata 相关进程。', multiline: true),
              ],
            ),
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            icon: const Icon(Icons.save),
            label: const Text('保存设置'),
            onPressed: _save,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: const Text(
              '关于：本应用不含任何内置地址或密钥，所有接口由用户自行填写。\n'
              '模型切换与系统监控依赖管理接口（Strata 宿主接口默认仅监听本机，\n'
              '需自行代理后方可从手机访问）；推理、测速仅依赖推理接口。',
            ),
          ),
        ),
      ],
    );
  }
}
