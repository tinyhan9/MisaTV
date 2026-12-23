import 'package:flutter_test/flutter_test.dart';
import 'package:kniephos/services/drive/drive_line_hint.dart';

/// 三条实测报错的识别与文案。
///
/// ## 1) UC TV Token 提示（2026-11-21 11:22）
///
/// UC 原画失败时蜘蛛给两种文案：
///
///     消息 A: [uc](tvToken) 非高会需要配置 UC TV Token，请到配置中心扫码获取
///     消息 B: [uc](tvPlay)  UC TV播放地址获取失败：UC接口返回异常
///
/// `_ucTokenPattern` 原来只认 `token|高会|电视端|TV\s*授权`：
/// 消息 A 命中（含 "token"），消息 B 不命中 —— 于是 B 直接报「播放失败」，
/// 用户不知道要去配 UC TV 授权。
void main() {
  group('UC TV Token 提示识别', () {
    test('tvToken 文案要求 Token', () {
      final hint = driveHintFromMessage(
        '[uc](tvToken) 非高会需要配置 UC TV Token，请到配置中心扫码获取',
      );
      expect(hint, isNotNull);
      expect(hint!.provider, 'uc');
      expect(hint.needsToken, isTrue);
    });

    test('tvPlay 文案同样要求 Token（回归点）', () {
      final hint = driveHintFromMessage('[uc](tvPlay) UC TV播放地址获取失败：UC接口返回异常');
      expect(hint, isNotNull);
      expect(hint!.provider, 'uc');
      expect(
        hint.needsToken,
        isTrue,
        reason: '认不出 tvPlay 时应用不弹配 Token 的引导，用户只能看到「播放失败」',
      );
    });

    test('UC 普通失败（不带 TV 字样）不误判为需要 Token', () {
      final hint = driveHintFromMessage('[uc] 免转存直链不可用（CDN 响应 HTTP 403）');
      expect(hint, isNotNull);
      expect(hint!.provider, 'uc');
      expect(
        hint.needsToken,
        isFalse,
        reason: '只有 TV 授权相关的失败才该引导去扫码，普通取链失败不该弹配置窗',
      );
    });

    test('高会文案要求 Token', () {
      final hint = driveHintFromMessage('UC 非高会需要开通或配置');
      expect(hint?.needsToken, isTrue);
    });

    test('电视端文案要求 Token', () {
      final hint = driveHintFromMessage('UC 需要电视端授权');
      expect(hint?.needsToken, isTrue);
    });
  });

  group('无关键字的报错不产生 hint', () {
    test('和网盘无关的失败不误判', () {
      expect(driveHintFromMessage('网络连接超时'), isNull);
    });
  });
}
