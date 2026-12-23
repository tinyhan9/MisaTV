import 'package:flutter_test/flutter_test.dart';
import 'package:kniephos/services/jar_spider/serve_preference.dart';

/// 转存超时后的「换兄弟线路」记忆。
///
/// 实测 2026-11-21 13:33（玩偶 LOST10 3.4GB）：
///
/// ```
/// 13:33:23  flag=UC原画       转存超时            18035ms
/// 13:33:23  replayViaServe    ← 无效（不换 flag，jar 仍走转存）
/// 13:33:35  播放回退专用 host 仍失败 转存超时       12 秒
/// 13:33:51  播放回退专用 host 仍失败 转存超时       16 秒
///           合计 27621ms 仍失败                     ← 比不做还慢 10 秒
///
/// 13:34:19  flag=UC原画(无限)  6359ms  url=/chunk?...  ✅ 直接能播
/// ```
///
/// jar 按 `flag` 决定取链路径，所以只能换线路，不能换 host。
void main() {
  setUp(ServePreference.resetForTest);
  tearDown(ServePreference.resetForTest);

  group('线路 → 兄弟线路 的映射', () {
    test('初始没有映射', () {
      expect(ServePreference.preferredFlagFor('玩偶', 'UC原画'), isNull);
    });

    test('记下映射后能取回', () {
      ServePreference.preferFlag('玩偶', 'UC原画', 'UC原画(无限)');
      expect(ServePreference.preferredFlagFor('玩偶', 'UC原画'), 'UC原画(无限)');
    });

    test('不同站点互不影响', () {
      ServePreference.preferFlag('玩偶', 'UC原画', 'UC原画(无限)');
      expect(ServePreference.preferredFlagFor('夸克', 'UC原画'), isNull);
    });

    test('自己映射到自己被忽略', () {
      ServePreference.preferFlag('玩偶', 'UC原画', 'UC原画');
      expect(
        ServePreference.preferredFlagFor('玩偶', 'UC原画'),
        isNull,
        reason: '同一条线路不算映射，否则会无限循环',
      );
    });

    test('空串不记录', () {
      ServePreference.preferFlag('玩偶', '', 'UC原画(无限)');
      ServePreference.preferFlag('玩偶', 'UC原画', '');
      expect(ServePreference.preferredFlagFor('玩偶', ''), isNull);
      expect(ServePreference.preferredFlagFor('玩偶', 'UC原画'), isNull);
    });

    test('reset 会清掉映射', () {
      ServePreference.preferFlag('玩偶', 'UC原画', 'UC原画(无限)');
      ServePreference.resetForTest();
      expect(ServePreference.preferredFlagFor('玩偶', 'UC原画'), isNull);
    });
  });

  group('转存超时计数', () {
    test('记一次就达到跳过阈值', () {
      ServePreference.noteTranscodeTimeout('玩偶', 'UC原画');
      expect(ServePreference.shouldSkipJar('玩偶', 'UC原画'), isTrue);
    });

    test('clear 后恢复', () {
      ServePreference.noteTranscodeTimeout('玩偶', 'UC原画');
      ServePreference.clear('玩偶', 'UC原画');
      expect(ServePreference.shouldSkipJar('玩偶', 'UC原画'), isFalse);
    });
  });
}
