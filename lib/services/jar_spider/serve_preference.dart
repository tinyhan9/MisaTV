/// 记住「哪条线路取链时必然走 jar 转存并超时」。
///
/// ## 为什么需要
///
/// 实测 2026-11-21 12:34（玩偶 / `UC原画` / 3.4GB）：
///
/// ```
/// 12:34:38  UC 免转存解链失败（14.6 MB ≠ 3.36 GB）
/// 12:34:54  [uc](task) UC转存任务超时，未获得文件 ID
/// 12:34:54  resolve 17772ms url=（空）
/// ```
///
/// jar 的 `merge/u0/b.z()` 是一个 20 × 500ms 的轮询循环，加上前面的
/// `share/sharepage/save` 请求，一共 16~17 秒才失败。大文件在那 10 秒窗口里
/// **根本转不完** —— 等下去只是白等。
///
/// 同源的 `UC原画(无限)` 走壳内 `/chunk` 5.7 秒出链，说明分享本身有效。
///
/// ## 策略
///
/// 第一次踩到转存超时后记下 `站点|线路`，之后的播放**直接走壳内取流**，
/// 不再白等那 17 秒。只记进程内（不落盘）：
///
/// - 蜘蛛更新、登录态变化、文件变小都可能让它重新可用，
///   重启应用就能重试，不会永久把线路拉黑；
/// - 落盘会让「偶尔网络抖动导致的一次超时」永久禁用线路，代价太大。
class ServePreference {
  ServePreference._();

  /// `站点key|线路名` → 命中次数。
  static final Map<String, int> _transcodeTimeouts = <String, int>{};

  /// 连续超时几次后改走壳内取流。首次超时之后就一直走壳内 —— 实测两个不同的
  /// 大文件（3.36GB / 1.61GB）在这条线路上都是同一种失败，等第二次没有价值。
  static const int threshold = 1;

  static String _key(String siteKey, String flag) => '$siteKey|$flag';

  /// 记一次转存超时。
  static void noteTranscodeTimeout(String siteKey, String flag) {
    final k = _key(siteKey, flag);
    _transcodeTimeouts[k] = (_transcodeTimeouts[k] ?? 0) + 1;
  }

  /// 这条线路是否应当跳过 jar、直接走壳内取流。
  static bool shouldSkipJar(String siteKey, String flag) =>
      (_transcodeTimeouts[_key(siteKey, flag)] ?? 0) >= threshold;

  /// 成功后清掉记录（这条线路又能用了）。
  static void clear(String siteKey, String flag) {
    _transcodeTimeouts.remove(_key(siteKey, flag));
  }

  /// `站点key|线路名` → 建议改用的兄弟线路（如 `UC原画` → `UC原画(无限)`）。
  ///
  /// 为什么需要：jar 按 `flag` 决定取链路径。`UC原画` 走「转存到本人网盘 →
  /// 轮询任务」，3.4GB 在它 10 秒的轮询窗口里转不完；同源的 `UC原画(无限)`
  /// 走壳内 `/chunk`，6.4 秒就出链。换 host 没用（replayViaServe 不换 flag），
  /// 换线路才有用。
  static final Map<String, String> _preferredFlag = <String, String>{};

  /// 记住「这条线路改用另一条」。
  static void preferFlag(String siteKey, String flag, String target) {
    if (flag.isEmpty || target.isEmpty || flag == target) return;
    _preferredFlag[_key(siteKey, flag)] = target;
  }

  /// 这条线路推荐的替代线路；没有则返回 null。
  static String? preferredFlagFor(String siteKey, String flag) =>
      _preferredFlag[_key(siteKey, flag)];

  /// 测试用：清空全部记录。
  static void resetForTest() {
    _transcodeTimeouts.clear();
    _preferredFlag.clear();
  }

  /// 测试用：看当前记录。
  static Map<String, int> snapshot() =>
      Map<String, int>.unmodifiable(_transcodeTimeouts);
}
