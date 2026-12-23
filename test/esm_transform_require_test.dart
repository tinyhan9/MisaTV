import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kniephos/services/js_spider/esm_transform.dart';

/// ESM→CJS 转换器不能生成 `require(` 调用。
///
/// 背景（2026-11-21 00:04 实测）：导入 gao 的 `0825.json` 后，「88看球」源
/// （`api=./lib/drpy.min.js`）报：
///
///     Bad state: JS 蜘蛛加载失败：MOBILE_UA is not initialized
///         at request (<input>)
///         at require (<input>)
///         at anonymous (<input>:3)
///         at __evalModule (kniephos:bootstrap:221)
///
/// 原因链：
///
///   1. `drpy.min.js` 自己定义了 `function require(url){eval(request(url))}`
///      （函数声明提升，覆盖了包装器传入的 `require` 参数）；
///   2. 它还有 `function request(url){ ... MOBILE_UA ... }`
///   3. `const MOBILE_UA = "Mozilla/5.0 ...";` 声明在文件中部；
///   4. 转换器把头部 `import ... from "..."` 变成文件顶部的 `require("...")`；
///   5. 顶部执行 → 命中 drpy 的 require → request → 读 MOBILE_UA → TDZ 报错。
///
/// 修法：转换器改用 `__cjsRequire`，不与脚本自己的 `require` 撞名。
void main() {
  group('转换器不生成 require( 调用', () {
    test('import default', () {
      final out = transformToCjs(
        'import cheerio from "https://x/cheerio.min.js";\n'
            'function home(){ return 1; }\n'
            'export default { home };',
        'spider.js',
      );
      expect(out.contains('__cjsRequire('), isTrue);
      // 必须没有裸的 require( 调用
      expect(
        RegExp(r'(?<!__cjs)\brequire\(').hasMatch(out),
        isFalse,
        reason: '不能生成 require( —— 会和脚本自己声明的 require 撞名',
      );
    });

    test('import side-effect only', () {
      final out = transformToCjs(
        'import "https://x/drT.js";\n'
            'function home(){}\nexport default { home };',
        'spider.js',
      );
      expect(out.contains('__cjsRequire('), isTrue);
      expect(RegExp(r'(?<!__cjs)\brequire\(').hasMatch(out), isFalse);
    });

    test('import named', () {
      final out = transformToCjs(
        'import { gbkTool } from "https://x/gbk.js";\n'
            'function home(){}\nexport default { home };',
        'spider.js',
      );
      expect(out.contains('__cjsRequire('), isTrue);
      expect(RegExp(r'(?<!__cjs)\brequire\(').hasMatch(out), isFalse);
    });

    test('import * as ns', () {
      final out = transformToCjs(
        'import * as ts from "https://x/模板.js";\n'
            'function home(){}\nexport default { home };',
        'spider.js',
      );
      expect(out.contains('__cjsRequire('), isTrue);
      expect(RegExp(r'(?<!__cjs)\brequire\(').hasMatch(out), isFalse);
    });

    test('export { A } from "p"', () {
      final out = transformToCjs(
        'export { foo } from "https://x/a.js";\n'
            'function home(){}\nexport default { home };',
        'spider.js',
      );
      expect(out.contains('__cjsRequire('), isTrue);
      expect(RegExp(r'(?<!__cjs)\brequire\(').hasMatch(out), isFalse);
    });

    test('纯 CJS 脚本（无 import/export）原样返回，不动它的 require', () {
      const src =
          'function require(u){ return u; }\n'
          'function home(){ return require("x"); }\n'
          'module.exports = { home };';
      final out = transformToCjs(src, 'spider.js');
      expect(out, src, reason: '脚本自己的 require 必须原样保留，它调的是自己那个函数');
    });
  });

  group('bootstrap 包装器必须提供 __cjsRequire（防回归）', () {
    test('js_bootstrap.dart 的 new Function 参数里有 __cjsRequire', () {
      final f = File('lib/services/js_spider/js_bootstrap.dart');
      expect(f.existsSync(), isTrue);
      final src = f.readAsStringSync();
      expect(
        src.contains("'__cjsRequire'"),
        isTrue,
        reason: '包装器要传这个参数，否则转换后的代码找不到它',
      );
      expect(
        RegExp(r"fn\(module, module\.exports, __req, __req, key\)")
            .hasMatch(src),
        isTrue,
        reason: 'require 与 __cjsRequire 都要传（前者留给脚本自己用）',
      );
    });
  });
}
