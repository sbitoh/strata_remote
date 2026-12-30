import 'package:flutter/material.dart';
import '../api.dart';
import '../settings.dart';
import '../util.dart';

class StatusPage extends StatefulWidget {
  const StatusPage({super.key});

  @override
  State<StatusPage> createState() => _StatusPageState();
}

class _StatusPageState extends State<StatusPage> {
  String? _error;
  String _currentModel = '';
  String _modelMeta = '';
  SpeedResult? _speed;
  String _speedError = '';
  bool _busy = false;

  Future<void> _refresh() async {
    setState(() => _busy = true);
    final api = apiFromStore();
    try {
      final models = await api.getModels();
      final st = models.isEmpty ? null : models.first['status'];
      setState(() {
        _error = null;
        _currentModel = models.isEmpty ? '' : (models.first['id']?.toString() ?? '');
        _modelMeta = models.isEmpty
            ? ''
            : '上下文 ${fmt(models.first['context_length'])}'
                '${st is Map ? ' · ${st['value']}' : ''}';
      });
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _speedTest() async {
    setState(() {
      _busy = true;
      _speedError = '';
      _speed = null;
    });
    try {
      final r = await apiFromStore().speedTest();
      setState(() {
        _speed = r;
        _speedError = '';
      });
    } catch (e) {
      setState(() => _speedError = '$e');
    } finally {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = SettingsStore.instance;
    final infOk = store.hasInference;
    final adminOk = store.hasAdmin;

    Widget statusChip(String label, bool ok) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: ok ? const Color(0xFFE8F5E9) : const Color(0xFFEFEFF1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          '$label：${ok ? '已配置' : '未配置'}',
          style: TextStyle(fontSize: 13, color: ok ? const Color(0xFF2E7D32) : Colors.black54),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            statusChip('推理接口', infOk),
            const SizedBox(width: 8),
            statusChip('管理接口', adminOk),
            const Spacer(),
            IconButton(
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
              onPressed: _busy ? null : _refresh,
            ),
          ],
        ),
        if (!infOk)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('请先在「设置」中填写推理接口地址，例如 http://192.168.x.x:47832'),
            ),
          ),
        if (_error != null)
          Card(
            color: const Color(0xFFFDEEEE),
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('连接错误：$_error', style: const TextStyle(color: Color(0xFFB71C1C))),
            ),
          ),
        Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('当前模型', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(_currentModel.isEmpty ? '（未加载）' : _currentModel,
                    style: const TextStyle(fontSize: 18)),
                if (_modelMeta.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(_modelMeta, style: TextStyle(color: Colors.black54, fontSize: 13)),
                ],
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
                const Text('测速', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.speed),
                    label: Text(_busy ? '测速中…' : '开始测速'),
                    onPressed: (_busy || !infOk) ? null : _speedTest,
                  ),
                ),
                if (_speed != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '首字延迟 ${_speed!.ttft.toStringAsFixed(2)} 秒 · '
                    '生成速度 ${_speed!.tokPerSec.toStringAsFixed(1)} token/秒 · '
                    '共 ${_speed!.tokens} token · 总耗时 ${_speed!.total.toStringAsFixed(1)} 秒'
                    '${_speed!.exact ? '' : '（估算）'}',
                  ),
                ],
                if (_speedError.isNotEmpty)
                  Text('测速失败：$_speedError', style: const TextStyle(color: Color(0xFFB71C1C))),
              ],
            ),
          ),
        ),
      ],
    );
  }
}