import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class SendResult {
  final bool ok;
  final String detail;
  const SendResult(this.ok, this.detail);
}

/// Wake-on-LAN：发送魔术包（6×0xFF + 16×MAC，共 102 字节）
class Wol {
  static bool validate(String mac) {
    final clean = mac.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    return clean.length == 12;
  }

  static Uint8List buildPacket(String mac) {
    final clean = mac.replaceAll(RegExp(r'[^0-9a-fA-F]'), '').toLowerCase();
    final macBytes = <int>[];
    for (var i = 0; i < 6; i++) {
      macBytes.add(int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16));
    }
    final packet = Uint8List(102);
    for (var i = 0; i < 6; i++) {
      packet[i] = 0xFF;
    }
    for (var j = 0; j < 16; j++) {
      for (var k = 0; k < 6; k++) {
        packet[6 + j * 6 + k] = macBytes[k];
      }
    }
    return packet;
  }

  /// 目标地址可以是 IP，也可以是域名（如 example.com）。
  /// 域名先经阿里 DoH 解析成 IP 再发送，公网 IP 变化时不用改设置。
  static Future<InternetAddress> resolveTarget(String host) async {
    host = host.trim();
    try {
      return InternetAddress(host); // 本身就是 IP，直接用
    } catch (_) {
      // 不是 IP，走域名解析
    }
    final uri =
        Uri.parse('https://dns.alidns.com/resolve?name=${Uri.encodeComponent(host)}&type=A');
    final client = HttpClient();
    try {
      final req = await client.getUrl(uri);
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      final data = jsonDecode(body);
      final answers = (data['Answer'] as List?) ?? <dynamic>[];
      for (final a in answers) {
        if (a is Map && a['type'] == 1) {
          return InternetAddress(a['data'] as String);
        }
      }
      throw const FormatException('域名解析没有结果');
    } finally {
      client.close();
    }
  }

  static Future<SendResult> send(String mac, String broadcast, int port) async {
    if (!validate(mac)) return const SendResult(false, 'MAC 地址格式不正确');
    try {
      final target = await resolveTarget(broadcast);
      final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;
      final sent = socket.send(buildPacket(mac), target, port);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      socket.close();
      if (sent > 0) {
        return SendResult(true, '已发送到 $target:$port');
      }
      return const SendResult(false, '发送失败');
    } catch (e) {
      return SendResult(false, '发送出错：$e');
    }
  }
}