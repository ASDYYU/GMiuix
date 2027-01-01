# 发布流程

发布分两部分：GitHub 仓库放源码，GitHub Releases 放 APK 和对应源码包。

## 1. 升级版本

每次发布把下面几处改成同一个版本号：

- `pubspec.yaml` 的 `version: x.y.z+n`
- `lib/app_info.dart` 的 `appVersion`
- `android/app/src/main/kotlin/com/gmiuix/search/MainActivity.kt` 里的下载 UA
- `android/local.properties` 的 `flutter.versionName` / `flutter.versionCode`（本机文件，不提交）
- `CHANGELOG.md` 加一条对应记录

## 2. 跑检查

```sh
flutter pub get
flutter analyze lib test
flutter test
```

## 3. 构建 APK

```sh
flutter build apk --release --target-platform android-arm64
cp build/app/outputs/flutter-apk/app-release.apk GMiuix-x.y.z.apk
```

发布前用 `aapt dump badging GMiuix-x.y.z.apk | head` 或系统应用信息核对 `versionName` 和 `versionCode`。

签名配置放在 `android/key.properties` 和本机密钥里，不提交；没有签名配置时会回退用调试签名构建，公开版本建议使用自己的签名。

## 4. 提交并打标签

```sh
git add .
git commit -m "Release x.y.z"
git tag -a vx.y.z -m "GMiuix x.y.z"
git push origin main --tags
```

如果仓库还没关联远端：

```sh
git remote add origin git@github.com:<用户名>/<仓库名>.git
git push -u origin main --tags
```

## 5. 生成对应源码包

源码包从同一个标签导出，确保和 APK 版本一致，且不包含构建缓存、签名文件：

```sh
git archive --format=zip --prefix=GMiuix-x.y.z/ -o GMiuix-x.y.z-source.zip vx.y.z
sha256sum GMiuix-x.y.z.apk GMiuix-x.y.z-source.zip
```

检查源码包：

```sh
unzip -l GMiuix-x.y.z-source.zip | grep -E 'LICENSE|GPL-3.0|pubspec.lock'
unzip -l GMiuix-x.y.z.apk | grep 'GPL-3.0.txt'
```

## 6. 创建 GitHub Release

在 GitHub 仓库的 Releases 页面新建 Release，选择上面推送的标签 `vx.y.z`，上传这两个文件：

- `GMiuix-x.y.z.apk`
- `GMiuix-x.y.z-source.zip`

也可以使用 GitHub CLI：

```sh
gh release create vx.y.z \
  GMiuix-x.y.z.apk GMiuix-x.y.z-source.zip \
  --title "GMiuix x.y.z" \
  --notes-file CHANGELOG.md
```

Release 说明里写明 APK 的 SHA-256 和“对应源码见 source.zip”。

## 7. 发布后检查

- Release 里同时有 APK 和源码包，版本号一致。
- 源码包里有 `LICENSE`、`assets/GPL-3.0.txt` 和完整 `lib/`、`test/`。
- APK 里能通过“关于 → 查看 GPLv3 许可证”打开全文。
- 仓库和 Release 中都没有 `android/key.properties`、`android/local.properties`、`*.jks`、`*.keystore`。
