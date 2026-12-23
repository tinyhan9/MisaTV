import 'package:flutter_test/flutter_test.dart';
import 'package:kniephos/services/play_page_unwrap.dart';

/// UC 云播地址必须被认成「网盘 CDN 直链」，不能当播放页去抓。
///
/// 实测 2026-11-21 11:59:32 / 12:02:00，UC 原画走 jar 兜底拿到的是：
///
///   https://video-play-p-zb.cdn.yun.cn/Rq7YjiT6/9696112341/
///     7857cd91a79f44acb55f0ebb6dc8bfdc6adb7a00/6adb7a004b5281fa...?auth_key=…
///
/// path 是一长串 hex 段、**没有扩展名**，命中了 `needsUnwrap` 的兜底规则
/// （`return !path.contains('.')`），被判成播放页，于是每次播放白抓两次：
///
///   GET `.../cdn.yun.cn/<path>`             → 403，10 秒超时
///   GET `.../cdn.yun.cn/<path>/index.m3u8`  → 403，8 秒
///
/// 日志 `resolve site=玩偶 flag=UC原画 17485ms` 就是这 18 秒。
void main() {
  group('UC 云播地址不再被当成播放页', () {
    test('video-play-p-zb.cdn.yun.cn 的无扩展名路径放行', () {
      const url =
          'https://video-play-p-zb.cdn.yun.cn/Rq7YjiT6/9696112341/'
          '7857cd91a79f44acb55f0ebb6dc8bfdc6adb7a00/'
          '6adb7a004b5281fa11c04d22b0c33d9ec4dfe6d6'
          '?auth_key=abc&sp=1&token=xyz';
      expect(
        PlayPageUnwrap.needsUnwrap(url),
        isFalse,
        reason: '云播地址本身就是媒体流，抓页面只会白等 18 秒',
      );
    });

    test('裸域 cdn.yun.cn 也放行', () {
      expect(PlayPageUnwrap.needsUnwrap('https://cdn.yun.cn/abc/def'), isFalse);
    });

    test('isDriveCdnUrl 认得云播域', () {
      expect(
        PlayPageUnwrap.isDriveCdnUrl(
          'https://video-play-p-zb.cdn.yun.cn/Rq7YjiT6/9696112341/abc',
        ),
        isTrue,
      );
    });
  });

  group('普通播放页仍然需要抓取', () {
    test('/play/<id> 这类页面要抓', () {
      expect(
        PlayPageUnwrap.needsUnwrap('https://www.example.com/play/12345'),
        isTrue,
      );
    });

    test('/vodplay/ 页面要抓（路径关键字优先于扩展名）', () {
      expect(
        PlayPageUnwrap.needsUnwrap('https://www.example.com/vodplay/1-2.html'),
        isTrue,
        reason: '/vodplay/ 是播放页路径关键字，即使带 .html 也要抓',
      );
    });

    test('带媒体扩展名的直链不抓', () {
      expect(
        PlayPageUnwrap.needsUnwrap('https://www.example.com/v/abc.mp4'),
        isFalse,
      );
      expect(
        PlayPageUnwrap.needsUnwrap('https://www.example.com/v/abc.m3u8'),
        isFalse,
      );
    });

    test('本机中继地址不抓', () {
      expect(
        PlayPageUnwrap.needsUnwrap('http://127.0.0.1:9978/chunk?id=abc'),
        isFalse,
      );
    });
  });

  group('网盘 CDN 名单里的既有域名仍然生效', () {
    test('drive.quark.cn 放行', () {
      expect(
        PlayPageUnwrap.needsUnwrap('https://dl-pc-zb.drive.quark.cn/abc/def'),
        isFalse,
      );
    });

    test('drive.uc.cn 裸域放行', () {
      expect(PlayPageUnwrap.needsUnwrap('https://drive.uc.cn/abc'), isFalse);
    });

    test('pcs.baidu.com 放行', () {
      expect(
        PlayPageUnwrap.needsUnwrap('https://d.pcs.baidu.com/file/abc'),
        isFalse,
      );
    });
  });
}
