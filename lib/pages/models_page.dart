import 'dart:async';
import 'package:flutter/material.dart';
import '../api.dart';
import '../settings.dart';
import '../util.dart';

class ModelsPage extends StatefulWidget {
  const ModelsPage({super.key});

  @override
  State<ModelsPage> createState() => _ModelsPageState();
}

class _ModelsPageState extends State<ModelsPage> {
  List<Map<String, dynamic>> _installed = [];
  List<Map<String, dynamic>> _instances = [];
  String _loadedModel = '';
  String? _error;
  String? _loadingHint;
  bool _busy = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final api = apiFromStore();
    setState(() => _busy = true);
    try {
      if (api.hasAdmin) {
        final native = await api.getNative();
        final installedRaw = (native['installed'] as Map?)?['models'];
        final instancesRaw = native['instances'];
        setState(() {
          _error = null;
          _installed = installedRaw is List
              ? installedRaw.map((e) => Map<String, dynamic>.from(e as Map)).toList()
              : [];
          _instances = instancesRaw is List
              ? instancesRaw.map((e) => Map<String, dynamic>.from(e as Map)).toList()
              : [];
          _loadedModel = _instances.isEmpty ? '' : (_instances.first['apiModelId']?.toString() ?? '');
        });
      } else if (api.hasInference) {
        final models = await api.getModels();
        setState(() {
          _error = null;
          _installed = [];
          _instances = [];
          _loadedModel = models.isEmpty ? '' : (models.first['id']?.toString() ?? '');
        });
      } else {
        setState(() => _error = '请先在「设置」中填写接口地址');
      }
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      setState(() => _busy = false);
    }
  }

  String _visionOf(Map<String, dynamic> m) {
    final img = m['images'];
    final ve = m['visionEnabled'];
    return (img == 'yes' || img == true || ve == true) ? 'yes' : 'no';
  }

  Future<void> _load(Map<String, dynamic> m) async {
    final modelId = m['model']?.toString() ?? '';
    if (modelId.isEmpty) return;
    final profile = m['resourceProfile']?.toString() ?? 'work';
    setState(() => _loadingHint = '正在提交加载 $modelId …');
    try {
      await apiFromStore().loadModel(modelId, profile, _visionOf(m));
      setState(() => _loadingHint = '已提交，等待 $modelId 就绪（大模型首次加载可能需要几分钟）…');
      _poll?.cancel();
      _poll = Timer.periodic(const Duration(seconds: 5), (t) async {
        if (!mounted) {
          t.cancel();
          return;
        }
        await _refresh();
        if (_loadedModel == modelId) {
          t.cancel();
          setState(() => _loadingHint = null);
        }
      });
      Future.delayed(const Duration(minutes: 5), () {
        if (mounted && _loadingHint != null) {
          _poll?.cancel();
          setState(() => _loadingHint = null);
        }
      });
    } catch (e) {
      setState(() => _loadingHint = '加载失败：$e');
    }
  }

  Future<void> _unload() async {
    if (_instances.isEmpty) return;
    final id = _instances.first['id']?.toString() ?? '';
    if (id.isEmpty) return;
    try {
      await apiFromStore().unloadInstance(id);
      await _refresh();
    } catch (e) {
      setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = SettingsStore.instance;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text('已装模型 ${_installed.length} 个', style: TextStyle(fontWeight: FontWeight.bold)),
            const Spacer(),
            IconButton(
              icon: _busy
                  ? const SizedBox(
                      width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
              onPressed: _busy ? null : _refresh,
            ),
          ],
        ),
        if (_loadingHint != null)
          Card(
            color: const Color(0xFFE3F2FD),
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(_loadingHint!),
            ),
          ),
        if (_error != null)
          Card(
            color: const Color(0xFFFDEEEE),
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('错误：$_error', style: const TextStyle(color: Color(0xFFB71C1C))),
            ),
          ),
        if (!store.hasAdmin && _installed.isEmpty)
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                '未配置管理接口时，这里只能显示当前已加载的模型。\n'
                '模型切换需要管理接口（/api/native）：Strata 宿主接口默认只监听本机，\n'
                '请自行将其代理到局域网或外网后，在「设置」中填写地址。',
              ),
            ),
          ),
        if (_loadedModel.isNotEmpty && _installed.isEmpty)
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('当前已加载：$_loadedModel'),
            ),
          ),
        ..._installed.map((m) {
          final id = m['model']?.toString() ?? '';
          final name = (m['display_name'] ?? m['model_name'] ?? id)?.toString() ?? '';
          final isCurrent = id == _loadedModel;
          final ready = m['ready'] == true;
          return Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(name.isEmpty ? id : name,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                      if (isCurrent)
                        const Text('已加载',
                            style: TextStyle(color: Color(0xFF2E7D32), fontSize: 13)),
                      if (!ready && !isCurrent)
                        const Text('未就绪',
                            style: TextStyle(color: Colors.black54, fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$id\n'
                    '磁盘 ${fmt(m['diskGb'])} GB · 上下文 ${fmt(m['context'])}'
                    '${(m['images'] == 'yes' || m['visionEnabled'] == true) ? ' · 支持视觉' : ''}',
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (!isCurrent && store.hasAdmin)
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.swap_horiz),
                            label: const Text('切换到此模型'),
                            onPressed: _busy ? null : () => _load(m),
                          ),
                        ),
                      if (isCurrent && store.hasAdmin && _instances.isNotEmpty)
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.close),
                            label: const Text('卸载'),
                            onPressed: _busy ? null : _unload,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}