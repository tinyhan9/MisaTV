package android.net;

import java.net.URLDecoder;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/// <summary>
/// Android SDK 桩：android.net.UrlQuerySanitizer（带真实 query 解析）。
/// </summary>
///
/// 桌面端跑 Android jar 蜘蛛时用本类顶替 Android SDK。
///
/// ★ 这里**必须**真的解析 query string：`pg.jar` 的 AliShare / QuarkShare /
///   UCShare 用 `new UrlQuerySanitizer(url).getValue(name)` 从分享链接里取
///   `share_id` / `pwd_id` / `fid` 之类的参数。返回 null 会让调用方走
///   「链接无效」分支，整个源不可用。
///
/// 实测来源（2026-11-20 22:05）：导入 gao 的 0825.json 后，
/// `csp_AliShare` 报 `java.lang.ClassNotFoundException: android.net.UrlQuerySanitizer`。
public class UrlQuerySanitizer {
    /// 一个 query 参数（与 Android 的嵌套类同名同形）。
    public static class ParameterValuePair {
        public String mParameter;
        public String mValue;

        public ParameterValuePair(String parameter, String value) {
            this.mParameter = parameter;
            this.mValue = value;
        }
    }

    private final List<ParameterValuePair> list = new ArrayList<ParameterValuePair>();
    private final Map<String, String> values = new LinkedHashMap<String, String>();

    public UrlQuerySanitizer() {
        // 无参构造：配合 setAllowUnregisteredParamaters 用，桩里不需要额外处理
    }

    public UrlQuerySanitizer(String url) {
        if (url == null) return;
        parseUrl(url);
    }

    /// 解析整个 URL，取 `?` 之后的部分（`#` 之前）。
    private void parseUrl(String url) {
        final int q = url.indexOf('?');
        if (q < 0) return;
        String query = url.substring(q + 1);
        final int hash = query.indexOf('#');
        if (hash >= 0) query = query.substring(0, hash);
        for (String pair : query.split("&")) {
            if (pair.isEmpty()) continue;
            final int eq = pair.indexOf('=');
            final String name;
            final String val;
            if (eq < 0) {
                name = decode(pair);
                val = "";
            } else {
                name = decode(pair.substring(0, eq));
                val = decode(pair.substring(eq + 1));
            }
            if (name.isEmpty()) continue;
            values.put(name, val);
            list.add(new ParameterValuePair(name, val));
        }
    }

    private static String decode(String s) {
        try {
            return URLDecoder.decode(s, "UTF-8");
        } catch (Exception e) {
            return s;
        }
    }

    /// 取某个参数的值；没有则返回 null（与 Android 一致）。
    public String getValue(String parameter) {
        if (parameter == null) return null;
        return values.get(parameter);
    }

    public List<ParameterValuePair> getParameterList() {
        return list;
    }

    public void setAllowUnregisteredParamaters(boolean allow) {
        // 桩：没有白名单机制，全部参数都能取到
    }

    public boolean getAllowUnregisteredParamaters() {
        return true;
    }

    public void setPreventC14n(boolean prevent) {
        // no-op
    }

    public boolean getPreventC14n() {
        return false;
    }
}
