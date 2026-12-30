import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'settings.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class SpeedResult {
  final double ttft; // 首字延迟（秒）
  final double total; // 总耗时（秒）
  final int tokens; // 生成 token 数
  final bool exact; // token 数是否来自 usage（精确）
  const SpeedResult(this.ttft, this.total, this.tokens, this.exact);

  double get genSeconds => (total - ttft) < 0.001 ? total : total - ttft;
  double get tokPerSec => tokens <= 0 ? 0 : tokens / genSeconds;
}

/// 按当前设置构造 API 客户端（所有地址由用户填写，开源通用）
StrataApi apiFromStore() {
  final s = SettingsStore.instance;
  return StrataApi(
    inferenceUrl: s.get(SettingsStore.kInferenceUrl),
    adminUrl: s.get(SettingsStore.kAdminUrl),
    apiKey: s.get(SettingsStore.kApiKey),
  );
}

class StrataApi {
  final String inferenceUrl;
  final String adminUrl;
  final String apiKey;

  StrataApi({required this.inferenceUrl, required this.adminUrl, required this.apiKey});

  bool get hasInference => inferenceUrl.trim().isNotEmpty;
  bool get hasAdmin => adminUrl.trim().isNotEmpty;

  Map<String, String> _headers() {
    final h = <String, String>{};
    if (apiKey.trim().isNotEmpty) {
      h['Authorization'] = 'Bearer ${apiKey.trim()}';
    }
    return h;
  }

  String _clean(String url) {
    var u = url.trim();
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  /// 当前已加载模型（推理接口 /v1/models）
  Future<List<Map<String, dynamic>>> getModels() async {
    if (!hasInference) throw ApiException('未配置推理接口');
    final res = await http
        .get(Uri.parse('${_clean(inferenceUrl)}/v1/models'), headers: _headers())
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw ApiException('推理接口 HTTP ${res.statusCode}');
    final j = jsonDecode(res.body);
    final data = j['data'];
    if (data is! List) return [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// 已装模型 + 实例 + 任务（管理接口 /api/native）
  Future<Map<String, dynamic>> getNative() async {
    if (!hasAdmin) throw ApiException('未配置管理接口');
    final res = await http
        .get(Uri.parse('${_clean(adminUrl)}/api/native'), headers: _headers())
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw ApiException('管理接口 HTTP ${res.statusCode}');
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// 实时遥测（管理接口 /api/monitor）
  Future<Map<String, dynamic>> getMonitor() async {
    if (!hasAdmin) throw ApiException('未配置管理接口');
    final res = await http
        .get(Uri.parse('${_clean(adminUrl)}/api/monitor'), headers: _headers())
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw ApiException('管理接口 HTTP ${res.statusCode}');
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// 切换/加载模型（管理接口 /api/native/operations）
  Future<void> loadModel(String modelId, String resourceProfile, String vision) async {
    if (!hasAdmin) throw ApiException('未配置管理接口');
    final res = await http
        .post(
          Uri.parse('${_clean(adminUrl)}/api/native/operations'),
          headers: {..._headers(), 'content-type': 'application/json'},
          body: jsonEncode({
            'kind': 'load',
            'args': {
              'model': modelId,
              'resourceProfile': resourceProfile,
              'vision': vision,
            },
          }),
        )
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200 && res.statusCode != 202) {
      throw ApiException('加载请求 HTTP ${res.statusCode}');
    }
  }

  /// 卸载实例（管理接口）
  Future<void> unloadInstance(String instanceId) async {
    if (!hasAdmin) throw ApiException('未配置管理接口');
    final res = await http
        .post(Uri.parse('${_clean(adminUrl)}/api/native/instances/$instanceId/unload'), headers: _headers())
        .timeout(const Duration(seconds: 30));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException('卸载 HTTP ${res.statusCode}');
    }
  }

  /// 测速：流式请求，测首字延迟与生成速度
  Future<SpeedResult> speedTest({String prompt = '你好', int maxTokens = 64}) async {
    final models = await getModels();
    final modelId = models.isEmpty ? '' : (models.first['id']?.toString() ?? '');
    if (modelId.isEmpty) throw ApiException('无可用模型，无法测速');

    final sw = Stopwatch()..start();
    final req = http.Request('POST', Uri.parse('${_clean(inferenceUrl)}/v1/chat/completions'));
    req.headers.addAll(_headers());
    req.headers['content-type'] = 'application/json';
    req.body = jsonEncode({
      'model': modelId,
      'messages': [
        {'role': 'user', 'content': prompt},
      ],
      'stream': true,
      'stream_options': {'include_usage': true},
      'max_tokens': maxTokens,
    });

    final client = http.Client();
    final res = await client.send(req).timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) {
      client.close();
      throw ApiException('测速 HTTP ${res.statusCode}');
    }

    double? ttft;
    var tokens = 0;
    final finished = Completer<void>();
    late final StreamSubscription<String> sub;
    sub = res.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
      (String line) {
        if (!line.startsWith('data:')) return;
        final payload = line.substring(5).trim();
        if (payload == '[DONE]') return; // 等待服务端关闭流
        try {
          final j = jsonDecode(payload);
          final choices = j['choices'];
          if (choices is List && choices.isNotEmpty) {
            final delta = (choices.first as Map)['delta'];
            if (delta is Map) {
              final content = delta['content']?.toString() ?? '';
              final reasoning = delta['reasoning_content']?.toString() ?? '';
              if ((content.isNotEmpty || reasoning.isNotEmpty) && ttft == null) {
                ttft = sw.elapsedMicroseconds / 1000000.0;
              }
            }
          }
          final usage = j['usage'];
          if (usage is Map && usage['completion_tokens'] != null) {
            tokens = (usage['completion_tokens'] as num).toInt();
          }
        } catch (_) {
          // 跳过无法解析的块
        }
      },
      onDone: () {
        if (!finished.isCompleted) finished.complete();
        client.close();
      },
      onError: (_) {
        if (!finished.isCompleted) finished.complete(); // 出错也返回已收集的结果
        client.close();
      },
    );

    // 等待流结束；若服务端不主动关闭连接，120 秒后放弃
    await finished.future.timeout(const Duration(seconds: 120), onTimeout: () {
      sub.cancel();
    });

    final total = sw.elapsedMicroseconds / 1000000.0;
    if (ttft == null && tokens == 0) {
      throw ApiException('测速未收到任何内容');
    }
    return SpeedResult(ttft ?? total, total, tokens, tokens > 0);
  }
}