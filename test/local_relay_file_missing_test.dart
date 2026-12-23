import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kniephos/services/relay/local_relay.dart';

/// `/file` 缺文件时的响应契约。
///
/// 单独成一个文件，而不是塞进 `local_relay_test.dart`：
/// `/file` 的实现修复与「代理规则不污染 baseUrl」的测试改动分属两个 PR，
/// 放在同一文件同一区域会让两个 PR 无法单独合并。
///
/// ## 为什么 `.txt` 缺文件必须回 200 + 空正文
///
/// 订阅把 Cookie 写成中继地址是常见写法，例如 `csp_FourKHDR` 的 ext：
///
/// ```
/// "cookie": "http://127.0.0.1:9978/file/TV/4khdr.txt"
/// ```
///
/// 蜘蛛**不校验状态码**，直接把响应体当 Cookie 拼进请求头：
///
/// ```
/// 2026-11-21 11:05 实测
/// GET /file/TV/4khdr.txt → 404 "文件不存在"
/// error=java.lang.IllegalArgumentException:
///   Unexpected char 0x6587 at 0 in Cookie value: 文件不存在
/// ```
///
/// `0x6587` 就是「文」。整条源因此加载失败。
void main() {
  late Directory root;
  late LocalRelay relay;

  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('kniephos-relay-file-');
    // 只放一个非 .txt 文件，用来确认「存在就正常返回」这条没被改坏。
    File('${root.path}/present.bin').writeAsStringSync('present-ok');

    relay = LocalRelay.instance;
    await relay.start(
      fileRoot: root.path,
      driveTokens: () => const {},
      rules: () => const [],
      purifyEnabled: () => false,
      davAuth: (id) => '',
    );
  });

  tearDownAll(() async {
    await relay.stop();
    await root.delete(recursive: true);
  });

  Future<({int status, List<int> bytes})> fetch(String url) async {
    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse(url));
      final res = await req.close();
      final bytes = <int>[];
      await for (final chunk in res) {
        bytes.addAll(chunk);
      }
      return (status: res.statusCode, bytes: bytes);
    } finally {
      client.close(force: true);
    }
  }

  test('存在的文件按原内容返回', () async {
    final result = await fetch('${relay.baseUrl}/file/present.bin');
    expect(result.status, 200);
    expect(utf8.decode(result.bytes), 'present-ok');
  });

  test('/file 缺 .txt 文件回 200 + 空正文（不能把中文当 Cookie）', () async {
    final result = await fetch('${relay.baseUrl}/file/TV/4khdr.txt');
    expect(result.status, 200, reason: '缺 .txt 时不能回 404');
    expect(result.bytes, isEmpty, reason: '正文必须为空，否则被当 Cookie 读走');
  });

  test('/file 缺非 .txt 文件回 404，且正文是 ASCII', () async {
    final missing = await fetch('${relay.baseUrl}/file/TV/nope.bin');
    expect(missing.status, 404);
    final text = utf8.decode(missing.bytes, allowMalformed: true);
    expect(
      text.runes.every((r) => r < 128),
      isTrue,
      reason: '404 正文必须是 ASCII，不能出现非 ASCII 字符（会被当 Cookie 头值）',
    );
  });
}
