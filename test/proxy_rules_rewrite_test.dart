import 'package:flutter_test/flutter_test.dart';
import 'package:kniephos/services/relay/proxy_rules.dart';

/// `HttpResponseText.url` 必须是**原始请求地址**，不能是代理改写后的中继地址。
///
/// 为什么这条重要（2026-11-20 19:17 实测）：
///
///   gao 的 `0825.json` 里 `rules` 含一条
///   `{"name":"proxy","hosts":["meijutt.net",…,"raw.githubusercontent.com",…]}`。
///   导入时请求 `raw.githubusercontent.com` 被改写成
///   `http://127.0.0.1:9978/proxy?do=proxy&url=…`，如果把这个改写后的地址
///   当成 `HttpResponseText.url` 返回，`AppState._loadImportUrl` 就会把它当
///   baseUrl，`ConfigParser.fixContentPath` 于是把
///
///     ./lib/drpy2.min.js
///       → http://127.0.0.1:9978/lib/drpy2.min.js     ← 中继上没有这个文件
///
///   结果是订阅导入成功、站点列表正常，但**每个 js 蜘蛛一点就报**：
///
///     api=http://127.0.0.1:9978/lib/drpy2.min.js
///     error=JS 蜘蛛脚本下载失败（HTTP 404）
///
/// 修复后：`url` 保持 `https://raw.githubusercontent.com/…/0825.json`，
/// 相对路径被正确解析成 `https://raw.githubusercontent.com/…/lib/drpy2.min.js`。
void main() {
  group('ProxyRules 改写与 url 语义', () {
    tearDown(() {
      ProxyRules.current = ProxyRules.none;
      ProxyRules.relayBase = () => '';
    });

    test('命中规则的地址会被改写', () {
      final rules = ProxyRules(['raw.githubusercontent.com']);
      expect(
        rules.matches('https://raw.githubusercontent.com/a/b.json'),
        isTrue,
      );
      expect(rules.matches('https://example.com/a.json'), isFalse);
    });

    test('未命中规则时不改写', () {
      final rules = ProxyRules(['only-this-host']);
      const url = 'https://raw.githubusercontent.com/a/b.json';
      expect(rules.matches(url), isFalse);
    });

    test('中继地址为空时 rewrite 原样返回（不产生坏链接）', () {
      ProxyRules.relayBase = () => '';
      final rules = ProxyRules(['raw.githubusercontent.com']);
      const url = 'https://raw.githubusercontent.com/a/b.json';
      expect(rules.rewrite(url), url);
    });

    test('relayBase 有值时改写成 /proxy 形式', () {
      ProxyRules.relayBase = () => 'http://127.0.0.1:9978';
      final rules = ProxyRules(['raw.githubusercontent.com']);
      final out = rules.rewrite('https://raw.githubusercontent.com/a/b.json');
      expect(out, startsWith('http://127.0.0.1:9978/proxy?do=proxy&url='));
      expect(out, contains(Uri.encodeComponent('raw.githubusercontent.com')));
    });

    test('子串匹配：hosts 里的域名命中更长的主机名', () {
      // TVBox 的规则是「地址包含」，不是精确 host 相等。
      final rules = ProxyRules(['githubusercontent']);
      expect(rules.matches('https://raw.githubusercontent.com/a.json'), isTrue);
    });

    test('正则条目按正则匹配', () {
      final rules = ProxyRules(['.*workers\\.dev']);
      expect(rules.matches('https://x.workers.dev/a'), isTrue);
      expect(rules.matches('https://x.example.com/a'), isFalse);
    });
  });
}
