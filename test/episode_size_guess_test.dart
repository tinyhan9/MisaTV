import 'package:flutter_test/flutter_test.dart';

/// 从集名解析文件大小 → 决定是否跳过 jar 的转存。
///
/// 实测依据（2026-11-21，玩偶 LOST10，flag=UC原画）：
///
/// ```
/// [3.4GB]01.mp4  → 转存超时 18035ms（jar 轮询 20 × 500ms，3.4GB 转不完）
/// [1.6GB]02.mp4  → 8592ms 走云播，能播
/// [3.4GB]01.mp4  flag=UC原画(无限) → 6359ms /chunk，能播
/// ```
///
/// 大小写在集名里，所以「大到必然超时」可以在调 jar 之前就判出来，
/// 省掉那 18 秒。阈值 2GB：1.6GB 实测能转完，3.4GB 不能。
///
/// 这里复制一份解析实现做单元测试 —— `_episodeSizeBytes` 是 detail_page 的
/// 私有静态方法，测试无法直接调用，所以用同样的正则验证语义。
void main() {
  const limit = 2 * 1024 * 1024 * 1024;

  int parseSize(String name) {
    if (name.isEmpty) return 0;
    final m = RegExp(
      r'(\d+(?:\.\d+)?)\s*([GMK])\s*B',
      caseSensitive: false,
    ).firstMatch(name);
    if (m == null) return 0;
    final value = double.tryParse(m.group(1)!);
    if (value == null || value <= 0) return 0;
    final mul = switch (m.group(2)!.toUpperCase()) {
      'G' => 1024 * 1024 * 1024,
      'M' => 1024 * 1024,
      _ => 1024,
    };
    return (value * mul).round();
  }

  group('集名大小解析', () {
    test('玩偶的真实集名', () {
      expect(parseSize('[3.4GB]01.mp4【LOST10】'), greaterThan(limit));
      expect(parseSize('[1.6GB]02.mp4【LOST10】'), lessThan(limit));
    });

    test('与实测结论一致：3.4GB 超阈值，1.6GB 不超', () {
      // 3.4GB → 转存超时；1.6GB → 能转存
      expect(parseSize('[3.4GB]01.mp4【LOST10】') >= limit, isTrue);
      expect(parseSize('[1.6GB]02.mp4【LOST10】') >= limit, isFalse);
    });

    test('GB / MB / KB 都认', () {
      expect(parseSize('5GB 全集'), 5 * 1024 * 1024 * 1024);
      expect(parseSize('[800MB] 第01集'), 800 * 1024 * 1024);
      expect(parseSize('200KB'), 200 * 1024);
    });

    test('大小写与空格容错', () {
      expect(parseSize('3.4 gb'), greaterThan(limit));
      expect(parseSize('3.4gb'), greaterThan(limit));
      expect(parseSize('3.4 GB'), greaterThan(limit));
    });

    test('无大小信息返回 0（不预判，行为不变）', () {
      expect(parseSize('第01集'), 0);
      expect(parseSize('LOST10 E01'), 0);
      expect(parseSize(''), 0);
    });

    test('接近阈值的边界', () {
      expect(parseSize('2GB') >= limit, isTrue, reason: '2GB 正好等于阈值');
      expect(parseSize('1.9GB') >= limit, isFalse);
      expect(parseSize('2.1GB') >= limit, isTrue);
    });
  });
}
