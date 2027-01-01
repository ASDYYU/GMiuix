# 参与贡献

## 开发环境

- Flutter 3.50.4（Dart 3.14.4）
- JDK 17、Android SDK
- Android 8.0 及以上设备或模拟器

## 本地检查

提交前在项目根目录执行：

```sh
flutter pub get
flutter analyze lib test
flutter test
```

## 代码约定

- 保持 Miuix 风格的圆角卡片、留白和主题色，不引入与现有界面冲突的组件风格。
- 资源解析和文本提取优先写成可测试的纯函数，放在 `lib/` 内。
- 新增或修改解析逻辑时，在 `test/` 补对应测试；下载失败、解析失败要保留回退路径。
- 版本号统一改 `lib/app_info.dart`；Android 下载 UA 在 `MainActivity.kt` 同步。

## 不要提交

- `android/key.properties`、`android/local.properties`
- `*.jks`、`*.keystore` 和 `android/app/build`、根目录 `build/`
- `.dart_tool/`、`.idea/`、`.flutter-plugins-dependencies`
- 任何包含签名密码、下载路径或本机 SDK 路径的文件

这些路径已经在 `.gitignore` 或 `android/.gitignore` 里忽略，提交前可以再用 `git status` 检查一次。

## 许可

本项目采用 GPLv3。提交 Pull Request 即表示你同意将贡献按 GPLv3 发布，并确认贡献是你有权提交的原创内容，或已遵守原作品的许可要求。
