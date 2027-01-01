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
import 'package:shared_preferences/shared_preferences.dart';

import 'favorites_page.dart';
import 'home_page.dart';
import 'search_page.dart';
import 'store.dart';
import 'history_page.dart';
import 'settings_page.dart';
import 'about_page.dart';
import 'app_info.dart';
import 'browse_page.dart';
import 'preferences_page.dart';
import 'profile_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  Store.instance = Store(prefs);
  runApp(const GMiuixApp());
}

ThemeData _buildTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final base = ColorScheme.fromSeed(
    seedColor: const Color(0xFF3D7EFF),
    brightness: brightness,
  );
  final surface = isDark ? const Color(0xFF171A20) : Colors.white;
  final background = isDark ? const Color(0xFF0E1014) : const Color(0xFFF4F6FA);
  final container = isDark ? const Color(0xFF22262F) : const Color(0xFFEDF0F6);
  final outlineVariant = isDark
      ? const Color(0xFF333945)
      : const Color(0xFFD9E0EC);
  final onSurface = isDark ? const Color(0xFFF2F5FA) : const Color(0xFF151920);
  final onSurfaceVariant = isDark
      ? const Color(0xFFB8C0CE)
      : const Color(0xFF5B6474);
  final scheme = base.copyWith(
    surface: surface,
    surfaceContainer: container,
    surfaceContainerHighest: container,
    outlineVariant: outlineVariant,
    onSurface: onSurface,
    onSurfaceVariant: onSurfaceVariant,
  );
  return ThemeData(
    brightness: brightness,
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: onSurface,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      hintStyle: TextStyle(color: onSurfaceVariant, fontSize: 14),
      prefixIconColor: onSurfaceVariant,
      suffixIconColor: onSurfaceVariant,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: outlineVariant.withValues(alpha: 0.5)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: outlineVariant.withValues(alpha: 0.5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: scheme.primary, width: 1.4),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primary.withValues(alpha: 0.12),
      labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
        return TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: states.contains(WidgetState.selected)
              ? scheme.primary
              : onSurfaceVariant,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
        return IconThemeData(
          size: 23,
          color: states.contains(WidgetState.selected)
              ? scheme.primary
              : onSurfaceVariant,
        );
      }),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark
          ? const Color(0xFF2B303B)
          : const Color(0xFF252A33),
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dividerTheme: DividerThemeData(
      color: outlineVariant.withValues(alpha: 0.5),
      thickness: 1,
      space: 1,
    ),
  );
}

class GMiuixApp extends StatelessWidget {
  const GMiuixApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.instance,
      builder: (context, _) {
        final theme = Store.instance.theme;
        final mode = theme == 'light'
            ? ThemeMode.light
            : theme == 'dark'
            ? ThemeMode.dark
            : ThemeMode.system;
        return MaterialApp(
          title: 'GMiuix',
          debugShowCheckedModeBanner: false,
          theme: _buildTheme(Brightness.light),
          darkTheme: _buildTheme(Brightness.dark),
          themeMode: mode,
          home: const RootScaffold(),
        );
      },
    );
  }
}

class RootScaffold extends StatefulWidget {
  const RootScaffold({super.key});

  @override
  State<RootScaffold> createState() => _RootScaffoldState();
}

class _RootScaffoldState extends State<RootScaffold> {
  int index = 0;
  late final List<Widget> pages;

  @override
  void initState() {
    super.initState();
    pages = [
      HomePage(onSearchTap: () => setState(() => index = 1)),
      const SearchPage(),
      FavoritesPage(onSearchTap: () => setState(() => index = 1)),
      const ProfilePage(),
    ];
  }

  void _selectTab(int value) {
    Navigator.of(context).pop();
    if (!mounted) return;
    setState(() => index = value);
  }

  void _push(Widget page) {
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: _drawer(context),
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: '首页',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search_rounded),
            label: '搜索',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_border_rounded),
            selectedIcon: Icon(Icons.favorite_rounded),
            label: '收藏',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: '我的',
          ),
        ],
      ),
    );
  }

  Widget _drawer(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Drawer(
      width: 286,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(28)),
      ),
      backgroundColor: scheme.surface,
      child: SafeArea(
        child: Column(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _selectTab(3),
              child: Container(
                margin: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      scheme.primary,
                      scheme.primary.withValues(alpha: 0.68),
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(
                        Icons.person_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '本地账户',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '不用登录 · 收藏和历史保存在本机',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.84),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                children: [
                  _drawerGroup(context, '浏览'),
                  _drawerItem(
                    context,
                    Icons.search_rounded,
                    '搜索',
                    () => _selectTab(1),
                  ),
                  _drawerItem(
                    context,
                    Icons.category_rounded,
                    '分类',
                    () => _push(const BrowsePage(kind: BrowseKind.categories)),
                  ),
                  _drawerItem(
                    context,
                    Icons.label_rounded,
                    '标签',
                    () => _push(const BrowsePage(kind: BrowseKind.tags)),
                  ),
                  _drawerItem(
                    context,
                    Icons.apartment_rounded,
                    '会社',
                    () => _push(const BrowsePage(kind: BrowseKind.companies)),
                  ),
                  _drawerItem(
                    context,
                    Icons.download_for_offline_rounded,
                    '下载管理',
                    () => _push(const DownloadManagerPage()),
                  ),
                  _drawerGroup(context, '偏好设置'),
                  _drawerItem(
                    context,
                    Icons.brightness_6_rounded,
                    '主题',
                    () => _push(const ThemePage()),
                  ),
                  _drawerItem(
                    context,
                    Icons.aspect_ratio_rounded,
                    '显示设置',
                    () => _push(const DisplaySettingsPage()),
                  ),
                  _drawerItem(
                    context,
                    Icons.language_rounded,
                    '语言',
                    () => _push(const LanguagePage()),
                  ),
                  _drawerItem(
                    context,
                    Icons.info_outline_rounded,
                    '关于',
                    () => _push(const AboutPage()),
                  ),
                  _drawerGroup(context, '我的'),
                  _drawerItem(
                    context,
                    Icons.favorite_rounded,
                    '收藏',
                    () => _selectTab(2),
                  ),
                  _drawerItem(
                    context,
                    Icons.history_rounded,
                    '历史记录',
                    () => _push(const HistoryPage()),
                  ),
                  _drawerItem(
                    context,
                    Icons.settings_rounded,
                    '设置',
                    () => _push(const SettingsPage()),
                  ),
                  _drawerItem(
                    context,
                    Icons.gavel_rounded,
                    '免责声明',
                    () => _push(const DisclaimerPage()),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
              child: _drawerItem(
                context,
                Icons.person_rounded,
                '我的',
                () => _selectTab(3),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              child: Text(
                '$appName $appVersion',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerGroup(BuildContext context, String label) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _drawerItem(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: Icon(icon, size: 22, color: scheme.onSurfaceVariant),
      title: Text(label),
      onTap: onTap,
    );
  }
}
