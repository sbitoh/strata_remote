import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/material.dart';
import '../settings.dart';
import '../wol.dart';

class PowerPage extends StatefulWidget {
  const PowerPage({super.key});

  @override
  State<PowerPage> createState() => _PowerPageState();
}

class _PowerPageState extends State<PowerPage> {
  final SettingsStore s = SettingsStore.instance;

  String _wolResult = '';
  String _launchResult = '';
  String _stopResult = '';
  String _shutdownResult = '';

  bool get _hasSsh =>
      s.get(SettingsStore.kSshHost).trim().isNotEmpty &&
      s.get(SettingsStore.kSshUser).trim().isNotEmpty;

  bool get _hasWol =>
      s.get(SettingsStore.kWolMac).trim().isNotEmpty &&
      s.get(SettingsStore.kWolBroadcast).trim().isNotEmpty;

  Future<void> _wake() async {
    final r = await Wol.send(
      s.get(SettingsStore.kWolMac),
      s.get(SettingsStore.kWolBroadcast),
      s.getWolPort(),
    );
    setState(() => _wolResult = r.ok ? '唤醒包已发送：${r.detail}' : '失败：${r.detail}');
  }

  /// 探测电脑 SSH 是否可连通（只建连，不执行命令）。连不上通常意味着电脑在休眠。
  Future<bool> _sshReachable() async {
    final host = s.get(SettingsStore.kSshHost).trim();
    final user = s.get(SettingsStore.kSshUser).trim();
    if (host.isEmpty || user.isEmpty) return false;
    SSHSocket? socket;
    try {
      final parts = host.contains(':') ? host.split(':') : <String>[host, '22'];
      socket = await SSHSocket.connect(parts[0], int.parse(parts[1]))
          .timeout(const Duration(seconds: 5));
      return true;
    } catch (_) {
      return false;
    } finally {
      try {
        await socket?.close();
      } catch (_) {}
    }
  }

  /// 通过 SSH 连接电脑并执行一条命令，返回可读结果。
  Future<String> _sshRun(String cmd) async {
    final host = s.get(SettingsStore.kSshHost).trim();
    final user = s.get(SettingsStore.kSshUser).trim();
    final pass = s.get(SettingsStore.kSshPass);
    if (host.isEmpty || user.isEmpty) {
      return '未配置：请在「设置」中填写电脑 SSH 地址、用户名与密码';
    }
    SSHClient? client;
    try {
      final parts = host.contains(':') ? host.split(':') : <String>[host, '22'];
      final socket = await SSHSocket.connect(parts[0], int.parse(parts[1]));
      client = SSHClient(
        socket,
        username: user,
        onPasswordRequest: () => pass,
        disableHostkeyVerification: true,
      );
      await client.run(cmd).timeout(const Duration(seconds: 25));
      return '已执行';
    } catch (e) {
      return '失败：$e';
    } finally {
      try {
        await client?.close();
      } catch (_) {}
    }
  }

  /// 启动 Strata：若电脑连不上（多在休眠），自动发 WoL 唤醒并等待其起来，再重试启动。
  Future<void> _launch() async {
    final cmd = s.get(SettingsStore.kLaunchCmd).trim();
    if (cmd.isEmpty) {
      setState(() => _launchResult = '未配置：请在「设置」中填写启动命令');
      return;
    }
    setState(() => _launchResult = '正在启动 Strata…');

    if (!await _sshReachable()) {
      if (!_hasWol) {
        setState(() => _launchResult = '电脑连不上，且未配置 WoL，无法自动唤醒');
        return;
      }
      setState(() => _launchResult = '电脑似乎在休眠，正在发送唤醒包…');
      final wol = await Wol.send(
        s.get(SettingsStore.kWolMac),
        s.get(SettingsStore.kWolBroadcast),
        s.getWolPort(),
      );
      if (!wol.ok) {
        setState(() => _launchResult = '唤醒包发送失败：${wol.detail}');
        return;
      }
      // 等待电脑起来，最多约 90 秒
      bool up = false;
      for (int i = 0; i < 18; i++) {
        await Future.delayed(const Duration(seconds: 5));
        if (!mounted) return;
        if (await _sshReachable()) {
          up = true;
          break;
        }
        setState(() => _launchResult = '等待电脑唤醒…约 ${(i + 1) * 5} 秒');
      }
      if (!up) {
        setState(() => _launchResult = '电脑唤醒超时，请稍后重试');
        return;
      }
      if (!mounted) return;
      setState(() => _launchResult = '电脑已唤醒，正在启动 Strata…');
    }

    final r = await _sshRun(cmd);
    if (mounted) setState(() => _launchResult = r);
  }

  Future<void> _stop() async {
    final cmd = s.get(SettingsStore.kStopCmd).trim();
    if (cmd.isEmpty) {
      setState(() => _stopResult = '未配置：请在「设置」中填写停止命令');
      return;
    }
    setState(() => _stopResult = '正在停止 Strata…');
    final r = await _sshRun(cmd);
    if (mounted) setState(() => _stopResult = r);
  }

  Future<void> _shutdown() async {
    setState(() => _shutdownResult = '正在关机…');
    final r = await _sshRun('shutdown /s /t 0');
    setState(() => _shutdownResult =
        r == '已执行' ? '已发送关机指令，电脑稍后关闭' : r);
  }

  /// 简洁操作卡片：标题 + 按钮 + 结果（不显示命令原文）。
  Widget _actionCard({
    required String title,
    required Future<void> Function() onRun,
    required String result,
    required IconData icon,
    required bool enabled,
  }) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: Icon(icon),
                label: const Text('执行'),
                onPressed: enabled ? onRun : null,
              ),
            ),
            if (result.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(result),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mac = s.get(SettingsStore.kWolMac).trim();
    final bcast = s.get(SettingsStore.kWolBroadcast).trim();
    final port = s.getWolPort();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('远程开机（Wake-on-LAN）',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  mac.isEmpty || bcast.isEmpty
                      ? '未配置：请在「设置」中填写目标 MAC 地址与广播地址'
                      : '目标：$mac → $bcast:$port',
                  style: TextStyle(color: Colors.black54, fontSize: 13),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.power),
                    label: const Text('发送唤醒包'),
                    onPressed: (mac.isEmpty || bcast.isEmpty) ? null : _wake,
                  ),
                ),
                if (_wolResult.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_wolResult),
                  ),
              ],
            ),
          ),
        ),
        _actionCard(
          title: '启动 Strata',
          onRun: _launch,
          result: _launchResult,
          icon: Icons.play_arrow,
          enabled: _hasSsh,
        ),
        _actionCard(
          title: '停止 Strata',
          onRun: _stop,
          result: _stopResult,
          icon: Icons.stop,
          enabled: _hasSsh,
        ),
        Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('远程关机', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  _hasSsh
                      ? '已配置：通过 SSH 发送关机指令'
                      : '未配置：请在「设置」中填写电脑 SSH 地址、用户名与密码',
                  style: TextStyle(color: Colors.black54, fontSize: 13),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.power_settings_new),
                    label: const Text('发送关机请求'),
                    onPressed: _hasSsh ? _shutdown : null,
                  ),
                ),
                if (_shutdownResult.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_shutdownResult),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}