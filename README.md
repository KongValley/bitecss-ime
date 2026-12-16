<p align="center">
  <img src="android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="88" height="88" alt="bitecss-ime 蓝色拼音键帽图标">
</p>

<h1 align="center">bitecss-ime</h1>

<p align="center">
  Android 离线中英文输入法，支持 26 键和九宫格拼音。整句候选和打字偏好都在本机处理。
</p>

<p align="center">
  <strong><a href="https://github.com/KongValley/bitecss-ime/releases/latest/download/bitecss-ime-v2.4.0.apk">下载 Android 安装包</a></strong>
  · <a href="https://github.com/KongValley/bitecss-ime/releases/tag/v2.4.0">v2.4.0 更新说明</a>
  · <a href="https://github.com/KongValley/bitecss-ime/releases">历史版本</a>
</p>

| 26 键 · 浅色 | 九宫格 · 深色 |
| :---: | :---: |
| ![26 键输入 nihao，首选为“你好”](docs/images/02_qwerty_composing_light.png) | ![九宫格输入“中国”，左侧可筛选拼音音节](docs/images/09_ninekey_composing_dark.png) |

<details>
<summary>查看单手模式、独立数字行和复古像素皮肤</summary>

| 左手模式 · 独立数字行 | 复古像素 · 深色 |
| :---: | :---: |
| ![靠左的九宫格键盘，上方有独立数字行，右侧箭头可恢复全宽](docs/images/27_left_hand_t9.png) | ![复古像素皮肤下的深色 26 键键盘](docs/images/21_pixel_qwerty_dark.png) |

</details>

## 安装与升级

1. 在 **Android 7.0 及以上**设备上下载并安装 `bitecss-ime-v2.4.0.apk`。
2. 打开 **bitecss-ime**，点击「系统设置」，在系统键盘列表中启用 **bitecss-ime**。
3. 返回应用，点击「选择输入法」，选中 **bitecss-ime**。
4. 在「输入测试区」输入 `nihao`，或切换到九宫格后输入 `64426`，按空格即可打出「你好」。

**已安装 GitHub 版 v2.2.0、v2.3.0 或 v2.3.1 的用户可以直接覆盖升级。** v2.4.0 使用 Release 模式构建，沿用 v2.2.0 的 Android Debug 签名证书。

如果系统提示签名冲突，请先核对旧包来源。**卸载会清除个人词库、常用语、剪贴板历史和设置。**

<details>
<summary>核对 v2.4.0 安装包</summary>

| 项目 | 值 |
| --- | --- |
| [v2.4.0 安装包](https://github.com/KongValley/bitecss-ime/releases/download/v2.4.0/bitecss-ime-v2.4.0.apk) | `bitecss-ime-v2.4.0.apk`，约 63.0 MiB |
| 应用 ID | `com.example.android_ime_flutter` |
| 版本 | `2.4.0`，版本代码 `7` |
| 支持的架构 | `arm64-v8a`、`armeabi-v7a`、`x86_64` |

在 PowerShell 中进入下载目录，运行 `Get-FileHash .\bitecss-ime-v2.4.0.apk -Algorithm SHA256`，将结果与下面的 SHA-256 校验值比对。此值仅适用于 v2.4.0。

```text
29cbfb2047b19f8d6030b13ffe5d149b5dc3139de01ca11f542e5dac76d7d64b
```

</details>

## 输入技巧

中文模式下，经典皮肤点工具栏的键盘图标切换 26 键和九宫格，像素皮肤点 `26` 或 `9`。键盘会记住选择。英文始终使用 26 键。点击「中/英」切换语言，长按可打开系统输入法列表。

| 想输入 | 26 键 | 九宫格 |
| --- | --- | --- |
| 你好 | `nihao` | `64426` |
| 输入法（全拼） | `shurufa` | `7487832` |
| 输入法（简拼） | `srf` | `773` |

26 键还支持部分混拼、纠错和模糊音。例如 `shurf` 可以找到「输入法」，`nihoa` 可以找到「你好」，`zongguo` 可以找到「中国」。候选顺序会随个人偏好变化。

| 操作 | 用法 |
| --- | --- |
| 分步选词 | 输入 `nihaoma`，点选「你好」后，剩下的 `ma` 可以继续选字。 |
| 手动分词 | 在 26 键输入 `xi` 后长按逗号，再输入 `an`，得到 `xi'an`。九宫格输入时点「分词」键。 |
| 筛选九宫格读音 | 输入 `23744`，左侧显示 `ce`、`a`、`b`、`c`。点选音节或首字母来筛选候选词，再点一次撤销。 |
| 直接输入拼音 | 有草稿时按回车或切换中英文可提交拼音。九宫格的 `64426` 会提交 `nihao`。 |
| 连着输入标点 | 如果首选只覆盖部分拼音，键盘会保留余下的字符。例如 `nihaow` 加逗号会提交 `你好w，`。 |
| 输入数字 | 在 26 键首排字母上向上滑动或长按。也可以在「外观与输入」开启「独立数字行」。 |
| 九宫格滑选字母 | 开启按键预览后，长按 2–9 键约 380 毫秒，左滑选大写、右滑选小写，松手输入高亮字符。原地松手输入数字。 |
| 移动光标 | 没有拼音草稿时，在空格键上左右滑动。 |
| 保存常用语 | 在设置页的「剪贴板与常用语」添加常用回复。打字时打开剪贴板，切换到「常用语」即可点选插入。 |
| 删除选词记忆 | 长按已学习的候选词，确认删除。内置词仍可能出现。 |

### 自定义键盘

- **外观与输入** 支持极简经典、复古像素和雅黑三款皮肤，主题可选浅色、深色或跟随系统。
- **竖屏单手模式** 可将键盘靠左或靠右显示。点击侧边箭头恢复全宽。键盘有三档高度，竖屏可再微调 −24 至 +36 dp。
- **反馈与动效** 可分别调整振动强度、按键音、按压动效和预览气泡。轻点按键只在键帽上显示反馈，长按才会显示预览。

## 本地数据与隐私

GitHub 发布的 Release APK 不申请网络权限。**打字偏好学习和剪贴板自动记录默认开启**，两项可以分别关闭。

| 设置 | 默认状态 | 如何管理 |
| --- | --- | --- |
| 打字偏好记忆 | 开启 | 在「打字偏好记忆」中查看高频词和自造词，单独删除或清空记忆。 |
| 自动记录剪贴板历史 | 开启 | 在「剪贴板与常用语」中关闭。只处理新复制事件，打开键盘或历史面板不会重新收录已删除的内容。 |
| 自动清理剪贴板 | 关闭 | 开启后，读取历史时移除超过 24 小时的未置顶记录。批量清理也会保留置顶项，常用语和系统剪贴板不受影响。 |
| 全局无痕输入模式 | 关闭 | 在「隐私与防窃取防护」中开启，暂停学习和自动记录，隐藏个人候选、最近表情和按键预览。 |
| 隐藏未上屏草稿 | 开启 | 默认只在键盘显示拼音草稿。切换输入框会清空草稿。 |
| 阻止无障碍服务读取键盘 | 开启 | 如需读屏辅助，可在「隐私与防窃取防护」中关闭此项。 |

密码框和要求禁止个性化学习的输入框会自动应用无痕保护。无痕期间仍可手动打开已有剪贴板历史和常用语。

剪贴板最多保留 50 条记录，会跳过系统标记为敏感的内容、非文本、超过 8,192 个字符的文本、4 至 8 位纯数字和部分疑似验证码或密钥。**过滤规则可能漏掉敏感信息**，经常复制密码或密钥时建议关闭自动记录。

词频、剪贴板和常用语使用 Android Keystore 管理的密钥，通过 AES-256-GCM 加密保存。应用禁用系统云备份。加密失败时停止本次写入，解密失败时保留原数据。旧版明文 JSON 在下次成功写入时加密。

## 本地开发

项目使用 Flutter 绘制键盘和设置页，Kotlin 实现 Android 输入法服务与本地存储。v2.4.0 使用 Flutter 3.47.6、Dart 3.13.5 和 JDK 21 构建。准备好 Flutter 与 Android SDK 后，在仓库根目录执行以下命令。

```powershell
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter build apk --debug --no-pub
```

调试包位于 `build/app/outputs/flutter-apk/app-debug.apk`。Debug 和 Profile 构建会申请 Flutter 开发工具所需的网络权限。调试键盘时，需要在测试设备上启用并选中该输入法。

| 模块 | 入口 |
| --- | --- |
| 设置与键盘 | [main.dart](lib/main.dart) 中的 `main()` 启动设置页，`imeMain()` 启动键盘。 |
| 输入会话 | [ImeController](lib/ime/controller/ime_controller.dart) 管理草稿、候选、上屏和学习时机。 |
| 拼音引擎 | [PinyinEngine](lib/ime/pinyin/pinyin_engine.dart) 生成候选，[SentenceDecoder](lib/ime/pinyin/sentence_decoder.dart) 结合切分、词频、词性和[字级上下文](lib/ime/pinyin/character_model.dart)为整句评分。 |
| Android 服务 | [FlutterImeService](android/app/src/main/kotlin/com/example/android_ime_flutter/ime/FlutterImeService.kt) 连接目标应用，[ImeDataChannel](android/app/src/main/kotlin/com/example/android_ime_flutter/ime/ImeDataChannel.kt) 处理后台存储请求。 |

<details>
<summary>复现候选命中率与查询耗时测试</summary>

```powershell
flutter test --no-pub --reporter expanded test/sentence_quality_test.dart
flutter test --no-pub --reporter expanded tool/article_typing_test.dart
flutter test --no-pub --reporter expanded tool/ime_benchmark_test.dart
```

[整句测试](test/sentence_quality_test.dart) 在词典预热且无个人记录时，每句只查询一次。候选文字与目标一致、覆盖全部输入才算命中。24 句用于调优，另有 12 句用于回归检查。样本量有限，结果不能代表日常输入的整体准确率。

| 样本 | 26 键首选 | 26 键前五 | 九宫格首选 | 九宫格前五 |
| --- | --- | --- | --- | --- |
| 调优前 24 句 | 19/24 | 19/24 | 13/24 | 16/24 |
| 调优后 24 句 | 24/24 | 24/24 | 24/24 | 24/24 |
| 追加 12 句 | 12/12 | 12/12 | 12/12 | 12/12 |

[文章输入测试](tool/article_typing_test.dart) 使用 16 篇自编短文，按标点切成 96 个分句，共 774 个汉字。每种布局逐键输入 2,389 个字母或数字，词典预热后在无个人记录的条件下统计整句命中。首选编辑距离为各分句首选输出与原文之间的最少增、删、改字数之和。

| 样本 | 布局 | 首选命中 | 前五命中 | 首选编辑距离 | 选词次数 | 锁定首音节 |
| --- | --- | --- | --- | --- | --- | --- |
| 原 12 篇 | 26 键 | 62/72 | 68/72 | 19 | 81 | 0 |
| 原 12 篇 | 九宫格 | 46/72 | 57/72 | 53 | 102 | 2 |
| 新增 4 篇 | 26 键 | 15/24 | 18/24 | 19 | 38 | 0 |
| 新增 4 篇 | 九宫格 | 12/24 | 14/24 | 36 | 51 | 1 |

原 12 篇涵盖科技、财经、医疗、教育、体育、文学、政务、生活、交通、农业、科研和文化。确定字级模型权重后，另用天气、手机操作、烹饪和公共服务 4 篇验证。添加 `--dart-define=DETAIL=true` 可查看首选错误和目标排名。

测试还会通过 `ImeController` 和模拟的 Android 通道逐篇回放，篇内保留选词记忆。每次从全部候选中选择匹配原文和拼音的最长前缀，必要时锁定九宫格首音节，逐句核对上屏文字和标点。此策略预先知道目标文字，选词次数不计滑动查找和展开候选的操作。

[性能测试](tool/ime_benchmark_test.dart) 对 5 句的逐键前缀预热一轮，再采集 4 轮，每种键盘共 328 次查询。结果只反映开发机上引擎查询的中位数和第 95 百分位，不包含手机触控、界面渲染、跨平台通信或目标应用上屏耗时。

键盘收到上屏成功结果后才记录选词，后台约每 200 毫秒合并一次写入。进程突然退出时，最近的学习记录可能来不及保存。

</details>

<details>
<summary>生成键盘预览图</summary>

[键盘预览测试](test/keyboard_preview_test.dart) 会把 PNG 输出到 `build/preview/`。README 使用其中的 4 张图，文件名与 [docs/images](docs/images) 中的一致。预览所需的本机字体见 [preview_fonts.dart](test/preview_fonts.dart)。

```powershell
$previous = $env:IME_PREVIEW
try {
    $env:IME_PREVIEW = '1'
    flutter test --no-pub test/keyboard_preview_test.dart
} finally {
    $env:IME_PREVIEW = $previous
}
```

</details>

<details>
<summary>离线词典来源与重新生成</summary>

`assets/dict/words.gz` 包含从 Jieba v0.42.1 词频表筛选并转写的 53,601 条记录，每条包含拼音、汉字、词频和词性大类。Jieba 的 [MIT 许可](assets/dict/jieba-LICENSE.txt) 随应用打包。普通构建直接使用仓库中的资源。需要重新生成时，在仓库根目录执行以下 PowerShell 命令。

```powershell
New-Item -ItemType Directory -Force -Path build | Out-Null
$base = 'https://raw.githubusercontent.com/fxsjy/jieba/v0.42.1'
Invoke-WebRequest "$base/jieba/dict.txt" -OutFile build/jieba-0.42.1.txt
Invoke-WebRequest "$base/LICENSE" -OutFile build/jieba-license.txt
if ((Get-FileHash build/jieba-0.42.1.txt).Hash -ne '7197C3211DDD98962B036CDF40324D1EA2BFAA12BD028E68FAA70111A88E12A8') { throw '词典校验失败' }
if ((Get-FileHash build/jieba-license.txt).Hash -ne '18BA0984839F85853B29FADAF992F7DBA8FD0CA0FBEAE34DE2B8735222DC7A37') { throw '许可校验失败' }
dart tool/build_lexicon.dart build/jieba-0.42.1.txt build/jieba-license.txt
```

`assets/dict/context.gz` 来自 shenmin 与贡献者维护的 [Cassotis Lexicon 简体中文字符统计表](https://github.com/shenmin/cassotis-lexicon/blob/a054702770cd146cfb4b4ca18877583f3bd0a952/data/generated/dict_char_lm_sc.txt)。构建工具将 698,694 条一至四字统计记录的分数和退避代价量化，编译成压缩前缀树。该衍生数据文件以 [CC BY-SA 4.0](assets/dict/context-LICENSE.txt) 单独分发，署名和许可随应用打包。引擎在本机读取模型，用最近至多三个字为后续候选评分。

```powershell
New-Item -ItemType Directory -Force -Path build | Out-Null
$revision = 'a054702770cd146cfb4b4ca18877583f3bd0a952'
Invoke-WebRequest "https://raw.githubusercontent.com/shenmin/cassotis-lexicon/$revision/data/generated/dict_char_lm_sc.txt" -OutFile build/char-lm-sc.txt
if ((Get-FileHash build/char-lm-sc.txt).Hash -ne '77D85609847ACA813A376181B26C1AAD6BFFE37130036475408A47DEF1CE72D1') { throw '模型校验失败' }
dart tool/build_context.dart build/char-lm-sc.txt
```

</details>

<details>
<summary>构建与签署 Release APK</summary>

本地未配置发布密钥时，Release 构建只生成未签名包，不能直接安装。Gradle 产物为 `build/app/outputs/apk/release/app-release-unsigned.apk`，Flutter 输出目录内的 `app-release.apk` 此时也未签名。

自行签名时，将 [key.properties.example](android/key.properties.example) 复制为 `android/key.properties`，填入 `storeFile`、`storePassword`、`keyAlias` 和 `keyPassword`。`storeFile` 可使用相对 `android/` 的路径，Windows 路径建议使用正斜杠。请勿将密钥或密码提交到仓库。

```powershell
flutter build apk --release --no-pub
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
```

`apksigner` 位于 Android SDK 的 `build-tools` 目录。自行签名的包若与已安装版本证书不同，无法直接覆盖安装。请使用独立测试设备或模拟器验证。

</details>
