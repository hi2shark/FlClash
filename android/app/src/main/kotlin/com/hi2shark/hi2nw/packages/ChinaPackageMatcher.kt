package com.hi2shark.hi2nw.packages

/** Prefixes omit a dot boundary; SKIPPED_PREFIXES applies one to loose matches. */
internal object ChinaPackageMatcher {

    fun isSkipped(packageName: String): Boolean = SKIPPED_PREFIXES.any {
        packageName == it || packageName.startsWith("$it.")
    }

    fun matchesKnownPrefix(name: String): Boolean = name.matches(CHINA_PACKAGE_REGEX)

    fun classNameOf(descriptor: String): String = descriptor
        .removeSurrounding("L", ";")
        .replace('/', '.')
        .replace('$', '.')

    private val SKIPPED_PREFIXES = listOf(
        "com.google",
        "com.android.chrome",
        "com.android.vending",
        "com.microsoft",
        "com.apple",
        "com.zhiliaoapp.musically",
        "com.ss.android.ugc.trill",
        "com.ss.android.ugc.tiktok.lite",
        "com.tiktok.lite.go",
        "com.mxtech",
        "com.stubhub",
    )

    private val CHINA_PACKAGE_PREFIXES = listOf(
        "com.tencent",
        "com.alibaba",
        "com.umeng",
        "com.qihoo",
        "com.ali",
        "com.alipay",
        "com.amap",
        "com.sina",
        "com.weibo",
        "com.vivo",
        "com.xiaomi",
        "com.huawei",
        "com.taobao",
        "com.secneo",
        "s.h.e.l.l",
        "com.stub",
        "com.kiwisec",
        "com.secshell",
        "com.wrapper",
        "cn.securitystack",
        "com.mogosec",
        "com.secoen",
        "com.netease",
        "com.mx",
        "com.qq.e",
        "com.baidu",
        "com.bytedance",
        "com.bugly",
        "com.miui",
        "com.oppo",
        "com.coloros",
        "com.iqoo",
        "com.meizu",
        "com.gionee",
        "cn.nubia",
        "com.oplus",
        "andes.oplus",
        "com.unionpay",
        "cn.wps",
    )

    private val CHINA_PACKAGE_REGEX = CHINA_PACKAGE_PREFIXES
        .joinToString("|", prefix = "(", postfix = ").*") { prefix ->
        Regex.escape(prefix)
        }.toRegex()

    internal val DEX_DESCRIPTOR_PREFIXES: List<ByteArray> = run {
        val descriptorStrings = CHINA_PACKAGE_PREFIXES
            .map { prefix -> "L${prefix.replace('.', '/')}" }
            .distinct()
            .sorted()
        val deduplicated = mutableListOf<String>()
        for (candidate in descriptorStrings) {
            if (deduplicated.lastOrNull()?.let(candidate::startsWith) != true) {
                deduplicated.add(candidate)
            }
        }
        deduplicated.map(String::encodeToByteArray)
    }
}
