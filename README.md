# GMiuix

[![License: GPL-3.0](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
![Flutter](https://img.shields.io/badge/Flutter-3.50.4-02569B?logo=flutter&logoColor=white)
![Android](https://img.shields.io/badge/Android-8.0%2B-3DDC84?logo=android&logoColor=white)

GMiuix 是 Flutter 重制的 Android 作品目录与资源索引应用，采用 Miuix 风格的圆角卡片、浅色留白和主题色。

只做作品目录、资源搜索和链接整理，不提供游戏或模拟器功能，也不存储、不上传资源文件。

## 下载

- 安装包：在 [Releases](../../releases) 下载 `GMiuix-<版本>.apk`，当前版本 **2.2.3**，要求 Android 8.0 及以上。
- 对应源码：同一 Release 附带 `GMiuix-<版本>-source.zip`；仓库本身也是完整源码。
- 首次安装需要在系统里允许安装未知来源应用；同一签名的版本可以直接覆盖安装。

## 功能

- 首页：最近收录作品、封面轮播和 3 列封面网格，卡片显示 SFW/R18 标识、评分和标题。
- 搜索：支持作品名、别名和资源名，搜索结果带下拉刷新。
- 详情：大标题、主评分与多站评分（VNDB、Bangumi、批评空间、DLsite 等）、游玩时长、浏览/点赞/收藏、资源类型徽章、平台语言、标签计数、会社与分级、别名、大封面和简介；下方横向切换游戏介绍、本体资源下载、补丁资源下载、评论区、题库和资源搜索。
- 聚合操作：标记、评分、正版购买和编辑资料入口，多站评论卡片（作者、时间、总分、推荐、游玩状态、各维度评分）与题库列表。
- 资源：列出图片、直链、磁力、百度和其他网盘链接；鲲站论坛、SakuGAL（letmoe）和 Moyu 补丁资源统一整理成本体/补丁两组，组内按来源网站分页（鲲站、SakuGAL、Moyu），页内顶部按当前网站的类型筛选（KRKR、Win、安卓、Switch 2、GameHub 等），点开可看直链、网盘、提取码、解压密码和失效标记；Moyu 页面会解析出直链，解析不到时回退到原网页。
- 直链：下载前预检内容类型；命中 HTML 或预检失败时回退打开原网页。
- 收藏和历史：保存在本机；侧边栏可进入分类、标签、会社、下载管理、主题、显示设置、语言、关于。
- 显示设置：封面比例 16:9 / 2:3，内容分级 SFW / NSFW / 全部，设置持久化并作用于首页、搜索和收藏。

## 构建

需要 Flutter 3.50.4、JDK 17 和 Android SDK。

```sh
flutter pub get
flutter analyze lib test
flutter test
flutter build apk --release --target-platform android-arm64
```

构建产物在 `build/app/outputs/flutter-apk/app-release.apk`。

签名配置放在 `android/key.properties` 和本机密钥文件中，不随源码发布；没有签名配置时会回退用调试签名构建。

## 发布

版本号规则、测试、APK/源码包生成和 GitHub Release 步骤见 [docs/RELEASING.md](docs/RELEASING.md)。

## 项目结构

```text
lib/                     Flutter 页面、接口、解析和本地存储
lib/app_info.dart        应用名和版本号（界面统一读取这里）
assets/GPL-3.0.txt       应用内展示的 GPLv3 全文
android/                 Android 壳、下载管理、签名配置
test/                    解析和功能测试
docs/RELEASING.md        发布流程
```

## 数据源

作品目录与聚合信息来自鲲站（Kungal，含多站评分、时长、标签计数和资源）、NextMoe 和月幕；资源搜索聚合 SearchGal 和 SakuGAL 等公开索引，补丁与存档补充 Moyu。数据归属原站，本应用只做索引和跳转。

## 更新记录

见 [CHANGELOG.md](CHANGELOG.md)。

## 许可证

本项目以 GNU General Public License v3.0（GPLv3）发布，完整条款见 [LICENSE](LICENSE)。你可以按 GPLv3 使用、修改和再分发本项目；分发二进制或修改后的版本时，需要保留许可证和版权声明，并按要求提供对应源代码。

版权归 GMiuix contributors 所有。源码随安装包放在同一目录的 `GMiuix-<版本>-source.zip`；应用内“关于 → 查看 GPLv3 许可证”可以查看全文；第三方组件仍遵循各自的许可，可在“关于 → 第三方开源许可”查看。

## 免责声明

作品信息、封面、简介和标签来自公开数据源；下载链接来自第三方聚合接口和资源站点。GMiuix 只做索引和跳转，不对内容的准确性、完整性和长期有效性负责。请遵守你所在地区的法律法规，仅访问和下载你有权使用的内容。

## 贡献

欢迎提交 Issue 和 Pull Request，提交前请阅读 [CONTRIBUTING.md](CONTRIBUTING.md)。
