package org.mewx.wenku8_flutter.booksource

import android.content.Context
import android.content.pm.ApplicationInfo
import android.provider.Settings
import org.json.JSONObject
import java.io.File

/**
 * 书源脚本看到的宿主身份。
 *
 * 一部分书源会先判断自己跑在哪个客户端，再决定用哪套规则或放不放行：
 * `java.qread()` 是轻阅读，`java.deviceID()` 是苹果端的香色闺阁，两者都不存在
 * 才是「阅读」；按客户端或设备授权的书源（「奇思妙想」一类）还会去读
 * `Packages.io.legado.app.BuildConfig`、`java.getPackageName()`、
 * `java.androidId()` 一类的标识。本应用的真实包名是 `legado.wenku`，
 * 这些都答不上来，书源就会提示「非官方客户端」「设备未授权」。
 *
 * 这里把身份答成手机上的 Legado MD3（默认值取参考工程 `legado-with-MD3`：
 * `app/build.gradle` 的 `applicationId`、`app/version.properties` 的版本），
 * 让这些书源把本应用当作同一个宿主。
 *
 * **只在本地安装时生效**：debug 构建、`reader_preview` 预览包，或应用外部文件
 * 目录放了 [overrideFileName]。正式 Release 包不开启，脚本看到的仍是本应用真实
 * 的包名 `legado.wenku`、显示名与版本，和没有这段逻辑时一致。
 *
 * 本地想换成别的客户端或别的 Legado 分支时有两种办法：
 *
 * 1. 改本文件常量后重新构建；
 * 2. 在应用外部文件目录放一份 `book-source-host.json`（重启应用生效，同时会
 *    开启身份应答），键可只写需要覆盖的项：
 *
 *    ```json
 *    {"packageName": "io.legado.app", "versionName": "3.25.0101", "androidId": "9774d56d682e549c"}
 *    ```
 *
 * 身份只影响脚本可见的返回值；请求实际发送的 UA 与 Cookie、安装与更新用的
 * 包名、文件共享的 authority 仍然是本应用自己的，不跟着伪装。
 */
internal object BookSourceHostIdentity {
    /** Legado MD3 正式包的 applicationId（参考工程 `app/build.gradle`）。 */
    const val defaultPackageName: String = "io.legado.app.release"

    /** Legado 的显示名，书源用它生成提示语或分支。 */
    const val defaultAppName: String = "阅读"

    /** 参考工程 `app/version.properties` 的 `VERSION_MAJOR.VERSION_MINOR.VERSION_PATCH`。 */
    const val defaultVersionName: String = "3.26.32"

    /** 与 [defaultVersionName] 对应的数字版本，脚本做大小比较时用。 */
    const val defaultVersionCode: Long = 32632L

    /** Legado 的 `AppVariant`；官方包为 `official`。 */
    const val appVariant: String = "official"

    /** 分发出去的包都是 release 构建，书源只用它判断「正式版」。 */
    const val buildType: String = "release"

    /** 覆盖文件名，放在应用外部文件目录，改完重启应用生效。 */
    const val overrideFileName: String = "book-source-host.json"

    /** 系统读不到 `ANDROID_ID` 时的兜底设备号，保持书源期望的 16 位十六进制。 */
    const val fallbackAndroidId: String = "0123456789abcdef"

    /** 本应用的包名后缀，即 `-PwenkuReaderPreview=true` 构建出的本地预览包。 */
    private const val previewPackageSuffix: String = ".reader_preview"

    private const val fallbackLocalPackageName: String = "legado.wenku"

    private const val fallbackLocalAppName: String = "文库阅读"

    /** 脚本可见的身份覆盖项；缺省项按本文件里的默认值。 */
    data class Overrides(
        val packageName: String? = null,
        val appName: String? = null,
        val versionName: String? = null,
        val versionCode: Long? = null,
        val androidId: String? = null,
    )

    /** 未伪装时脚本应看到的本应用真实身份。 */
    internal data class LocalIdentity(
        val packageName: String = fallbackLocalPackageName,
        val appName: String = fallbackLocalAppName,
        val versionName: String = "",
        val versionCode: Long = 0L,
    )

    @Volatile
    private var appContext: Context? = null

    @Volatile
    private var overrides: Overrides = Overrides()

    @Volatile
    private var localIdentity: LocalIdentity = LocalIdentity()

    @Volatile
    private var active: Boolean = true

    /** 由书源插件在引擎挂载 / 卸载时调用，同时读一次覆盖文件与本机真实身份。 */
    fun attach(context: Context?) {
        val application = context?.applicationContext
        appContext = application
        overrides = loadOverrides(externalOverrideFile(application))
        localIdentity = readLocalIdentity(application)
        // 没有 Context 的调试 / 单测路径按生效处理，正式运行一定有 Context。
        active = if (application == null) {
            true
        } else {
            shouldAnswerAsLegado(
                debuggable = application.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0,
                packageName = localIdentity.packageName,
                hasOverrides = overrides != Overrides(),
            )
        }
    }

    /** 身份应答是否开启；正式 Release 包为 false。 */
    fun isActive(): Boolean = active

    fun packageName(): String =
        if (active) overrides.packageName ?: defaultPackageName else localIdentity.packageName

    fun appName(): String =
        if (active) overrides.appName ?: defaultAppName else localIdentity.appName

    fun versionName(): String =
        if (active) overrides.versionName ?: defaultVersionName else localIdentity.versionName

    fun versionCode(): Long =
        if (active) overrides.versionCode ?: defaultVersionCode else localIdentity.versionCode

    fun variant(): String = if (active) appVariant else "unknown"

    /**
     * Legado 的 `java.androidId()`：真实 `ANDROID_ID`。
     *
     * Android 8 起系统按应用签名分别下发该值，本应用与手机上的 Legado 读到的不是
     * 同一个；要复用 Legado 那次安装上的授权，用覆盖文件的 `androidId` 填 Legado
     * 显示的设备号（覆盖文件同时会开启身份应答）。
     *
     * 读不到时用 [fallbackAndroidId]：Legado 在这种情况下返回字符串 "null"，但书源
     * 普遍拿它当缓存键或按 16 位十六进制校验，兜底值更不容易误判。
     */
    fun androidId(): String {
        val override = overrides.androidId?.trim().orEmpty()
        if (active && override.isNotEmpty()) return override
        val real = appContext?.let {
            runCatching {
                Settings.System.getString(it.contentResolver, Settings.Secure.ANDROID_ID)
            }.getOrNull()
        }?.trim()
        return if (real.isNullOrEmpty()) fallbackAndroidId else real
    }

    fun appInfoMap(): Map<String, Any?> = linkedMapOf(
        "packageName" to packageName(),
        "appName" to appName(),
        "versionName" to versionName(),
        "versionCode" to versionCode(),
        "appVariant" to variant(),
        "buildType" to buildType,
    )

    /** `java.getAppInfo()` 的 JSON 文本，形状对齐 Legado `AppConst.AppInfo`。 */
    fun appInfoJson(): String = JSONObject(appInfoMap()).toString()

    /**
     * 只有在本地安装上才按 Legado 应答：debug 包、`reader_preview` 预览包，
     * 或用户自己放了覆盖文件。正式 Release 打包保持本应用身份。
     */
    internal fun shouldAnswerAsLegado(
        debuggable: Boolean,
        packageName: String,
        hasOverrides: Boolean,
    ): Boolean = debuggable || packageName.endsWith(previewPackageSuffix) || hasOverrides

    private fun readLocalIdentity(context: Context?): LocalIdentity {
        if (context == null) return LocalIdentity()
        return runCatching {
            val info = context.packageManager.getPackageInfo(context.packageName, 0)
            LocalIdentity(
                packageName = context.packageName,
                appName = context.applicationInfo.loadLabel(context.packageManager).toString()
                    .trim()
                    .ifEmpty { fallbackLocalAppName },
                versionName = info.versionName.orEmpty(),
                versionCode = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.P) {
                    info.longVersionCode
                } else {
                    @Suppress("DEPRECATION")
                    info.versionCode.toLong()
                },
            )
        }.getOrDefault(LocalIdentity(packageName = context.packageName))
    }

    private fun externalOverrideFile(context: Context?): File? = runCatching {
        context?.getExternalFilesDir(null)?.resolve(overrideFileName)
    }.getOrNull()

    internal fun loadOverrides(file: File?): Overrides {
        if (file == null || !file.isFile) return Overrides()
        val text = runCatching { file.readText() }.getOrNull()?.trim()
        return parseOverrides(text.orEmpty())
    }

    /** 宽容解析：写错一个键只忽略该键，不影响其余身份。 */
    internal fun parseOverrides(text: String): Overrides {
        if (text.isEmpty()) return Overrides()
        val json = runCatching { JSONObject(text) }.getOrNull() ?: return Overrides()
        fun string(key: String): String? =
            json.optString(key).trim().ifEmpty { null }
        return Overrides(
            packageName = string("packageName"),
            appName = string("appName"),
            versionName = string("versionName"),
            versionCode = when (val value = json.opt("versionCode")) {
                is Number -> value.toLong()
                is String -> value.trim().toLongOrNull()
                else -> null
            },
            androidId = string("androidId"),
        )
    }
}
