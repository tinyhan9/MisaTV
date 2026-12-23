import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// drpy2 系脚本的蜘蛛对象识别。
///
/// 背景（2026-11-20 23:54 实测）：导入 gao 的 `0825.json` 后，
/// 「直播」源（`api=./lib/lf_live_min.js`）报：
///
///     Bad state: JS 蜘蛛加载失败：脚本未导出可识别的蜘蛛对象
///     （__jsEvalReturn / default / 方法集）
///
/// 原因：`lf_live_min.js` 尾部是（已反混淆）
///
///     __JS_SPIDER__ = {'init':f1,'home':f2,'homeVod':f3,
///                      'category':f4,'detail':f5,'play':f6,'search':f7};
///
/// 而 `__pickSpider` 只认 `__jsEvalReturn()` / `default` / 导出对象本身 /
/// `G.spider` / `G.rule`，没有 `__JS_SPIDER__`。
void main() {
  group('__pickSpider 的识别判据', () {
    const methodNames = {
      'home': ['homeContent', 'home'],
      'homeVod': ['homeVideoContent', 'homeVod', 'homeVid'],
      'category': ['categoryContent', 'category'],
      'detail': ['detailContent', 'detail'],
      'search': ['searchContent', 'search'],
      'play': ['playerContent', 'play'],
      'live': ['liveContent', 'live'],
    };

    bool looksLikeSpider(Map<String, Object?>? o) {
      if (o == null) return false;
      for (final names in methodNames.values) {
        for (final n in names) {
          if (o[n] is Function) return true;
        }
      }
      return false;
    }

    test('drpy2 的 __JS_SPIDER__ 形态能被识别', () {
      final sp = <String, Object?>{
        'init': () {},
        'home': () {},
        'homeVod': () {},
        'category': () {},
        'detail': () {},
        'play': () {},
        'search': () {},
      };
      expect(
        looksLikeSpider(sp),
        isTrue,
        reason: 'drpy2 尾部 __JS_SPIDER__ 里就有这些方法',
      );
    });

    test('CatVod 的 __jsEvalReturn 形态能被识别', () {
      final sp = <String, Object?>{
        'homeContent': () {},
        'categoryContent': () {},
        'detailContent': () {},
        'playerContent': () {},
      };
      expect(looksLikeSpider(sp), isTrue);
    });

    test('只有 init 不算蜘蛛', () {
      expect(looksLikeSpider(<String, Object?>{'init': () {}}), isFalse);
    });

    test('空对象 / null 不算蜘蛛', () {
      expect(looksLikeSpider(<String, Object?>{}), isFalse);
      expect(looksLikeSpider(null), isFalse);
    });

    test('方法名对应的值不是函数时不算蜘蛛', () {
      expect(
        looksLikeSpider(<String, Object?>{'home': 'not-a-function'}),
        isFalse,
      );
    });
  });

  group('bootstrap 源码必须保留 __JS_SPIDER__ 分支（防回归）', () {
    test('js_bootstrap.dart 里存在 G.__JS_SPIDER__ 判定', () {
      final f = File('lib/services/js_spider/js_bootstrap.dart');
      expect(f.existsSync(), isTrue, reason: '测试工作目录应该是项目根（src/）');
      final src = f.readAsStringSync();
      expect(
        src.contains('__JS_SPIDER__'),
        isTrue,
        reason:
            '缺这个分支会让所有 drpy2 系脚本（lf_live_min / drpy.min）'
            '报「脚本未导出可识别的蜘蛛对象」',
      );
    });
  });
}
