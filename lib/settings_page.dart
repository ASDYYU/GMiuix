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

import 'preferences_page.dart';
import 'app_info.dart';
import 'store.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.instance,
      builder: (context, _) {
        final store = Store.instance;
        return Scaffold(
          appBar: AppBar(title: const Text('设置')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
            children: [
              _sectionLabel(context, '外观与内容'),
              _card(context, [
                _tile(
                  context,
                  icon: Icons.brightness_6_rounded,
                  title: '主题',
                  subtitle: _themeLabel(store.theme),
                  onTap: () => _chooseTheme(context),
                ),
                _divider(context),
                _tile(
                  context,
                  icon: Icons.aspect_ratio_rounded,
                  title: '显示设置',
                  subtitle:
                      '封面比例 ' +
                      store.coverRatio +
                      ' · 内容分级 ' +
                      store.contentRatingLabel,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const DisplaySettingsPage(),
                    ),
                  ),
                ),
              ]),
              _sectionLabel(context, '资源搜索'),
              _card(context, [
                _tile(
                  context,
                  icon: Icons.route_outlined,
                  title: '聚合线路',
                  subtitle: _lineLabel(store.line),
                  onTap: () => _chooseLine(context),
                ),
                _divider(context),
                _tile(
                  context,
                  icon: Icons.delete_sweep_outlined,
                  title: '清空搜索历史',
                  subtitle: '当前有 ' + store.history.length.toString() + ' 条记录',
                  onTap: () async {
                    await store.clearHistory();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('搜索历史已清空')));
                  },
                ),
              ]),
              _sectionLabel(context, '关于'),
              _card(context, [
                _tile(
                  context,
                  icon: Icons.info_outline_rounded,
                  title: '版本',
                  subtitle: '$appName $appVersion',
                ),
                _divider(context),
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'GMiuix 只做内容聚合和搜索，不存储资源，也不提供游戏或模拟器功能。',
                    style: TextStyle(height: 1.6),
                  ),
                ),
              ]),
            ],
          ),
        );
      },
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(
        text,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _card(BuildContext context, List<Widget> children) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(children: children),
    );
  }

  Widget _divider(BuildContext context) {
    return Divider(
      height: 1,
      indent: 42,
      color: Theme.of(context).colorScheme.outlineVariant
          .withValues(alpha: 0.4),
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String title,
    String subtitle = '',
    VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, color: scheme.onSurfaceVariant),
      title: Text(title),
      subtitle: subtitle.isEmpty
          ? null
          : Text(
              subtitle,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
      trailing: onTap == null
          ? null
          : Icon(Icons.chevron_right_rounded, color: scheme.outline),
      onTap: onTap,
    );
  }

  String _themeLabel(String value) {
    if (value == 'light') return '浅色';
    if (value == 'dark') return '深色';
    return '跟随系统';
  }

  String _lineLabel(String value) {
    if (value == 'netlify') return 'Netlify';
    if (value == '0721') return '0721';
    return '自动（优先 Netlify，失败换 0721）';
  }

  Future<void> _chooseTheme(BuildContext context) async {
    final value = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('主题'),
        children: [
          _choice(context, '跟随系统', 'system'),
          _choice(context, '浅色', 'light'),
          _choice(context, '深色', 'dark'),
        ],
      ),
    );
    if (value != null) Store.instance.setTheme(value);
  }

  Future<void> _chooseLine(BuildContext context) async {
    final value = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('聚合线路'),
        children: [
          _choice(context, '自动', 'auto'),
          _choice(context, 'Netlify', 'netlify'),
          _choice(context, '0721', '0721'),
        ],
      ),
    );
    if (value != null) Store.instance.setLine(value);
  }

  Widget _choice(BuildContext context, String label, String value) {
    final selected =
        (value == 'system' && Store.instance.theme == 'system') ||
        (value == 'light' && Store.instance.theme == 'light') ||
        (value == 'dark' && Store.instance.theme == 'dark') ||
        (value == 'auto' && Store.instance.line == 'auto') ||
        (value == 'netlify' && Store.instance.line == 'netlify') ||
        (value == '0721' && Store.instance.line == '0721');
    return SimpleDialogOption(
      onPressed: () => Navigator.pop(context, value),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          if (selected)
            Icon(
              Icons.check_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
        ],
      ),
    );
  }
}
