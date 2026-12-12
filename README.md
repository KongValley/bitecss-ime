# bitecss-ime

基于 Flutter 和 Kotlin 的 Android 中英文输入法。安装后打开配套设置应用，按引导在系统中启用并选择输入法。可在设置页的试打区检查中文、英文、数字和密码框。

从 [GitHub Releases](https://github.com/KongValley/bitecss-ime/releases/latest) 下载 `app-release.apk`。v2.3.0 沿用 v2.2.0 的 Android Debug 签名证书，使用 Release 模式构建。已安装 GitHub 版 v2.2.0 的用户可直接覆盖升级，无需先卸载。

## 输入与个性化

- **中文输入** 支持 26 键和九宫格全拼、简拼、手动分词及九宫格首音节筛选。26 键还支持部分全拼简拼混输、平翘舌模糊输入和相邻字母误换纠错。
- **上屏** 空格选择首选，选中前缀时保留剩余草稿。直接输入标点时会保留未被候选覆盖的尾串，例如 `nihaow` 加逗号会提交 `你好w，`。有草稿时按回车或切换中英文会提交拼音。切换输入框时清空草稿，旧会话的回调不能覆盖新输入。
- **键盘** 竖屏支持左右手模式、可选数字行、三档基础高度以及 -24 至 +36 dp 微调。点击单手模式侧边箭头恢复全宽。26 键首排可上滑或长按输入数字。支持空格滑动移动光标、表情、编辑工具、主题、音效和振动。
- **候选** 启动时先用内置高频字词，后台加载扩展字词并建立字母和九宫格索引。整句按多条切分路径、词频和相邻词搭配评分。长按学过的候选可删除个人记忆，内置字词仍可能出现。

## 本地数据与隐私

- 发布版不申请网络权限，Debug 和 Profile 使用 Flutter 开发工具所需的网络权限。拼音、候选排序和偏好学习在本机完成。
- 默认隐藏未上屏的预编辑文本。无痕模式、密码框和请求禁止个性化学习的输入框会暂停学习、个性化排序、最近表情、按键预览和剪贴板自动记录。手动打开剪贴板仍可使用已有记录和常用语。
- 剪贴板自动记录默认开启，只处理新复制事件。跳过系统标记为敏感的内容、非文本、超过 8192 个字符的文本、4 至 8 位纯数字及部分疑似验证码或密钥。规则无法识别所有敏感内容，可在设置页关闭记录。
- 批量清理只删除未置顶记录。可单独删除置顶项。自动清理默认关闭，开启后在读取历史时移除超过 24 小时的未置顶记录。常用语和系统剪贴板不受清理影响。
- 本地词频、剪贴板和常用语通过 Android Keystore 和 AES-256-GCM 加密。旧版明文 JSON 可读取，下次成功写入时加密。加密失败会停止本次写入，无法解密时保留原数据。键盘收到上屏成功结果后才记录选词，后台约 200 毫秒合并一次写入，进程突然退出可能丢失最近的学习记录。

## 开发与验证

```powershell
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter test --no-pub --reporter expanded test/sentence_quality_test.dart
flutter test --no-pub --reporter expanded tool/ime_benchmark_test.dart
flutter build apk --debug --no-pub
```

`test/sentence_quality_test.dart` 在词典预热且无个人记录时查询完整输入，候选文字与目标一致并消费全部输入才算命中。24 句用于调优，另有 12 句用于检查泛化。两组样本都很小，结果仅供回归比较。

| 样本 | 26 键首选 | 26 键前五 | 九宫格首选 | 九宫格前五 |
| --- | --- | --- | --- | --- |
| 调优前 24 句 | 19/24 | 19/24 | 13/24 | 16/24 |
| 调优后 24 句 | 24/24 | 24/24 | 23/24 | 24/24 |
| 追加 12 句 | 12/12 | 12/12 | 8/12 | 11/12 |

`tool/ime_benchmark_test.dart` 对 5 句的逐键前缀预热一轮，再采集 4 轮，每种键盘共 328 次查询。结果只反映当前开发机上引擎查询的中位数和第 95 百分位，不包含手机触控、界面渲染、跨平台通信或目标应用上屏耗时。

## 离线词典

`assets/dict/words.gz` 包含从 Jieba v0.42.1 词频表筛选并转写的 22,674 条记录。原项目的 MIT 许可随应用打包，见 `assets/dict/jieba-LICENSE.txt`。普通构建直接使用仓库中的资源。需要重新生成时，在仓库根目录执行以下 PowerShell 命令。

```powershell
New-Item -ItemType Directory -Force -Path build | Out-Null
$base = 'https://raw.githubusercontent.com/fxsjy/jieba/v0.42.1'
Invoke-WebRequest "$base/jieba/dict.txt" -OutFile build/jieba-0.42.1.txt
Invoke-WebRequest "$base/LICENSE" -OutFile build/jieba-license.txt
if ((Get-FileHash build/jieba-0.42.1.txt).Hash -ne '7197C3211DDD98962B036CDF40324D1EA2BFAA12BD028E68FAA70111A88E12A8') { throw '词典校验失败' }
if ((Get-FileHash build/jieba-license.txt).Hash -ne '18BA0984839F85853B29FADAF992F7DBA8FD0CA0FBEAE34DE2B8735222DC7A37') { throw '许可校验失败' }
dart tool/build_lexicon.dart build/jieba-0.42.1.txt build/jieba-license.txt
```

## 发布签名

默认保留应用 ID `com.example.android_ime_flutter`。调试包位于 `build/app/outputs/flutter-apk/app-debug.apk`。未配置发布密钥时，Release 只生成未签名包，不能直接安装。Gradle 产物为 `build/app/outputs/apk/release/app-release-unsigned.apk`，Flutter 输出目录内的 `app-release.apk` 此时也未签名。

正式发布前，将 `android/key.properties.example` 复制为 `android/key.properties`，填入 `storeFile`、`storePassword`、`keyAlias` 和 `keyPassword`。`storeFile` 可使用相对 `android/` 的路径，Windows 路径建议使用正斜杠。请勿将密钥或密码提交到仓库。

```powershell
flutter build apk --release --no-pub
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
```

`apksigner` 位于 Android SDK 的 `build-tools` 目录。覆盖安装前请核对应用 ID、签名证书与版本号。旧版若为调试签名，换用不同的正式证书后无法直接覆盖安装。卸载会清除本机词库、常用语和设置。
