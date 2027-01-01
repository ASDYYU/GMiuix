// GMiuix - 作品与资源聚合搜索
// Copyright (C) 2026 GMiuix contributors
//
// This program is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// This program is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with this program.  If not, see <https://www.gnu.org/licenses/>.

import 'package:material_ui/material_ui.dart';

import 'native.dart';
import 'store.dart';

class DisplaySettingsPage extends StatelessWidget {
  const DisplaySettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.instance,
      builder: (context, _) {
        final store = Store.instance;
        return Scaffold(
          appBar: AppBar(title: const Text('显示设置')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
            children: [
              _segmentedGroup(
                context,
                title: '封面比例',
                subtitle: '调整作品列表和详情页的封面显示比例，封面会完整显示',
                options: const [('16:9', '16:9'), ('2:3', '2:3')],
                selected: store.coverRatio,
                onChanged: store.setCoverRatio,
              ),
              const SizedBox(height: 18),
              _segmentedGroup(
                context,
                title: '内容分级',
                subtitle: '控制作品列表是否显示 NSFW 内容',
                options: const [
                  ('SFW', 'sfw'),
                  ('NSFW', 'nsfw'),
                  ('全部', 'all'),
                ],
                selected: store.contentRating,
                onChanged: store.setContentRating,
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant
                        .withValues(alpha: 0.5),
                  ),
                ),
                child: const Text(
                  '分级会作用到首页、搜索和收藏列表；搜索会按当前分级向数据源请求，切换后会重新加载。详情页始终显示你打开的那一部作品。',
                  style: TextStyle(height: 1.6),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _segmentedGroup(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<(String, String)> options,
    required String selected,
    required ValueChanged<String> onChanged,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: Row(
            children: options.map((option) {
              final active = option.$2 == selected;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(option.$2),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: active ? scheme.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      option.$1,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: active
                            ? scheme.onPrimary
                            : scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class ThemePage extends StatelessWidget {
  const ThemePage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.instance,
      builder: (context, _) {
        final store = Store.instance;
        return Scaffold(
          appBar: AppBar(title: const Text('主题')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
            children: [
              _choiceList(
                context,
                [
                  ('跟随系统', '跟随手机当前的浅色或深色外观', 'system'),
                  ('浅色', '使用浅色界面', 'light'),
                  ('深色', '使用深色界面', 'dark'),
                ],
                store.theme,
                store.setTheme,
              ),
            ],
          ),
        );
      },
    );
  }
}

class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('语言')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 0),
              leading: Icon(Icons.language_rounded, color: scheme.primary),
              title: const Text('简体中文'),
              subtitle: const Text('当前界面语言'),
              trailing: Icon(Icons.check_circle_rounded, color: scheme.primary),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '当前版本只提供简体中文，其他语言的界面翻译还没有完成。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DownloadManagerPage extends StatelessWidget {
  const DownloadManagerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('下载管理')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.download_for_offline_rounded,
                  size: 34,
                  color: scheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  '由系统下载器下载',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'GMiuix 不保存资源文件。直链会先预检，确认是文件后交给系统下载，默认保存到 Download/GMiuix；如果链接实际是网页，会改为打开原页面。',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () async {
                    final ok = await NativeBridge.openDownloads();
                    if (!context.mounted) return;
                    if (!ok) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('没有找到系统下载管理')),
                      );
                    }
                  },
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('打开系统下载'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '下载进度和已完成文件都在系统下载管理里查看。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _choiceList(
  BuildContext context,
  List<(String, String, String)> options,
  String selected,
  ValueChanged<String> onChanged,
) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    decoration: BoxDecoration(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
    ),
    child: Column(
      children: options.map((option) {
        final active = option.$3 == selected;
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 0),
          title: Text(option.$1),
          subtitle: Text(option.$2),
          trailing: active
              ? Icon(Icons.check_circle_rounded, color: scheme.primary)
              : Icon(Icons.circle_outlined, color: scheme.outline),
          onTap: () => onChanged(option.$3),
        );
      }).toList(),
    ),
  );
}
