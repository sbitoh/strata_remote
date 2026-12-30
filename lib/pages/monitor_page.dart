import 'dart:async';
import 'package:flutter/material.dart';
import '../api.dart';
import '../settings.dart';
import '../util.dart';

class MonitorPage extends StatefulWidget {
  const MonitorPage({super.key});

  @override
  State<MonitorPage> createState() => _MonitorPageState();
}

class _MonitorPageState extends State<MonitorPage> {
  Map<String, dynamic>? _mon;
  String? _error;
  bool _auto = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (_auto && mounted) _refresh();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  dynamic _pick(Map<String, dynamic> m, String key) {
    final hw = m['hardware'];
    if (hw is Map && hw[key] != null) return hw[key];
    return m[key];
  }

  Future<void> _refresh() async {
    final api = apiFromStore();
    if (!api.hasAdmin) {
      setState(() => _error = null);
      return;
    }
    try {
      final m = await api.getMonitor();
      setState(() {
        _error = null;
        _mon = m;
      });
    } catch (e) {
      setState(() => _error = '$e');
    }
  }

  Widget _kv(String k, dynamic v, [String suffix = '']) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(width: 110, child: Text(k, style: TextStyle(color: Colors.black54, fontSize: 13))),
          Expanded(child: Text('${fmt(v)}$suffix', style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = SettingsStore.instance;
    if (!store.hasAdmin) {
      return Card(
        margin: EdgeInsets.all(16),
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            '实时速度与系统占用数据来自管理接口（/api/monitor）。\n'
            'Strata 宿主接口默认只监听本机，请自行代理到局域网或外网后，\n'
            '在「设置」中填写管理接口地址。',
          ),
        ),
      );
    }

    final m = _mon;
    if (m == null) {
      return Center(
        child: _error == null
            ? const CircularProgressIndicator()
            : Text('错误：$_error', style: const TextStyle(color: Color(0xFFB71C1C))),
      );
    }

    final hw = m['hardware'] is Map ? m['hardware'] as Map : <String, dynamic>{};
    final gpus = hw['gpus'];
    final gpu = (gpus is List && gpus.isNotEmpty) ? Map<String, dynamic>.from(gpus.first as Map) : <String, dynamic>{};
    final queue = m['queue'] is Map ? m['queue'] as Map : <String, dynamic>{};
    final ctx = m['context'] is Map ? m['context'] as Map : <String, dynamic>{};
    final reqs = m['requests'] is List ? (m['requests'] as List).reversed.take(8).toList() : <dynamic>[];

    // 瞬时速度只在生成中有值；空闲时改用最近一条已完成请求的真实速度
    final allReqs = m['requests'] is List ? (m['requests'] as List) : <dynamic>[];
    final doneReqs = allReqs.whereType<Map>().where((r) => r['state'] == 'done').take(8).toList();
    final busy = m['phase'] != 'idle' || (queue['running'] is num && (queue['running'] as num) > 0);
    double? avgTps;
    if (doneReqs.isNotEmpty) {
      final ts = doneReqs.map((r) => r['tps']).whereType<num>().map((x) => x.toDouble()).toList();
      if (ts.isNotEmpty) avgTps = ts.reduce((a, b) => a + b) / ts.length;
    }

    double? cpuLoad;
    final v = _pick(m, 'cpuLoad');
    if (v is num) cpuLoad = v.toDouble();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text('实时监控', style: TextStyle(fontWeight: FontWeight.bold)),
            const Spacer(),
            Switch(
              value: _auto,
              onChanged: (v2) => setState(() => _auto = v2),
            ),
            Text('自动刷新', style: TextStyle(fontSize: 13, color: Colors.black54)),
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _refresh,
            ),
          ],
        ),
        if (_error != null)
          Card(
            color: const Color(0xFFFDEEEE),
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('错误：$_error', style: const TextStyle(color: Color(0xFFB71C1C))),
            ),
          ),
        Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('推理速度', style: TextStyle(fontWeight: FontWeight.bold)),
                _kv(
                    '生成速度',
                    busy ? m['outputTps'] : (doneReqs.isNotEmpty ? doneReqs.first['tps'] : null),
                    busy ? ' token/秒（当前）' : ' token/秒（最近一条）'),
                _kv(
                    '提示处理',
                    busy ? m['promptTps'] : (doneReqs.isNotEmpty ? doneReqs.first['promptTps'] : null),
                    busy ? ' token/秒（当前）' : ' token/秒（最近一条）'),
                if (avgTps != null) _kv('近${doneReqs.length}条平均', avgTps, ' token/秒'),
                _kv('排队', '${queue['running']} 运行 / ${queue['waiting']} 等待'),
                _kv('上下文占用', '${fmt(ctx['usedTokens'])} / ${fmt(ctx['maxTokens'])}'),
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
                const Text('显卡', style: TextStyle(fontWeight: FontWeight.bold)),
                _kv('利用率', gpu['utilizationPct'], '%'),
                _kv('温度', gpu['temperatureC'], ' °C'),
                _kv('显存', '${fmt(gpu['memoryUsedGb'] ?? hw['vramUsedGb'])} / ${fmt(gpu['memoryTotalGb'] ?? hw['vramTotalGb'])} GB'),
                _kv('功耗', '${fmt(gpu['powerW'])} / ${fmt(gpu['powerLimitW'])} W'),
                _kv('风扇', gpu['fanPct'], '%'),
                _kv('核心频率', gpu['clockMhz'], ' MHz'),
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
                const Text('处理器与内存', style: TextStyle(fontWeight: FontWeight.bold)),
                if (cpuLoad != null) _kv('CPU 负载', cpuLoad, '%'),
                _kv('内存', '${fmt(_pick(m, 'ramUsedGb'))} / ${fmt(_pick(m, 'ramTotalGb'))} GB'),
                _kv('显存(总)', '${fmt(_pick(m, 'vramUsedGb'))} / ${fmt(_pick(m, 'vramTotalGb'))} GB'),
                if (_pick(m, 'energyWh') != null) _kv('能耗', _pick(m, 'energyWh'), ' Wh'),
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
                const Text('最近请求', style: TextStyle(fontWeight: FontWeight.bold)),
                ...reqs.map((r) {
                  final rm = Map<String, dynamic>.from(r as Map);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      '${rm['state']} · ${rm['model'] ?? ''} · '
                      '入 ${fmt(rm['tokensIn'])} / 出 ${fmt(rm['tokensOut'])} token · '
                      '${fmt(rm['tps'])} token/秒 · ${fmt(rm['durationMs'])} ms',
                      style: TextStyle(fontSize: 13),
                    ),
                  );
                }),
                if (reqs.isEmpty) const Text('（暂无请求记录）'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}