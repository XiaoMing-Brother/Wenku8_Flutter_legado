package io.legado.app

import org.mewx.wenku8_flutter.booksource.BookSourceHostIdentity

/**
 * 书源脚本里 `Packages.io.legado.app.BuildConfig` 的兼容类。
 *
 * 判断客户端身份的书源会直接读宿主 APK 的编译常量，例如
 * `Packages.io.legado.app.BuildConfig.APPLICATION_ID` 或 `VERSION_NAME`：
 * 在 Legado 里这是构建产物自带的类，在本应用里这个包名不存在，
 * 脚本拿到的就是 `ClassNotFoundException`，书源随即判成「非官方客户端」。
 *
 * 这里在同一个包名下补一份只读常量，值来自 [BookSourceHostIdentity]：
 * 本地安装（debug、`reader_preview` 预览包或放了覆盖文件）答 Legado 的包名与
 * 版本，正式 Release 包答本应用自己的值。本应用自己的
 * `org.mewx.wenku8_flutter.BuildConfig` 不受影响，安装、更新与文件共享仍用
 * `legado.wenku`。值在类首次加载时取一次，改身份覆盖文件后与其余身份一样需要
 * 重启应用。
 *
 * Rhino 通过 `Packages` 按类名加载，只有静态字段能被读到，因此统一用
 * `@JvmField` 暴露（`const val` 会让同一份值在两个文件里各写一遍）。
 */
object BuildConfig {
    @JvmField
    val LIBRARY_PACKAGE_NAME: String = "io.legado.app"

    @JvmField
    val APPLICATION_ID: String = BookSourceHostIdentity.packageName()

    /** 分发出去的都是 release 包；脚本只用它判断「正式版」。 */
    @JvmField
    val BUILD_TYPE: String = "release"

    @JvmField
    val DEBUG: Boolean = false

    @JvmField
    val FLAVOR: String = ""

    @JvmField
    val VERSION_NAME: String = BookSourceHostIdentity.versionName()

    @JvmField
    val VERSION_CODE: Int = BookSourceHostIdentity.versionCode().toInt()
}
