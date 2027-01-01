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

import 'detail_page.dart';
import 'models.dart';
import 'services.dart';
import 'store.dart';
import 'widgets.dart';

enum BrowseKind { categories, tags, companies }

class BrowsePage extends StatefulWidget {
  const BrowsePage({super.key, required this.kind});

  final BrowseKind kind;

  @override
  State<BrowsePage> createState() => _BrowsePageState();
}

class _BrowsePageState extends State<BrowsePage> {
  bool loading = true;
  String error = '';
  List<_CategoryEntry> categories = [];
  List<_CatalogEntry> entries = [];

  String get _title => switch (widget.kind) {
    BrowseKind.categories => '分类',
    BrowseKind.tags => '标签',
    BrowseKind.companies => '会社',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = '';
      });
    }
    try {
      final nsfw = Store.instance.contentRating != 'sfw';
      if (widget.kind == BrowseKind.categories) {
        final works = await api.nextmoeList(limit: 100, includeNsfw: nsfw);
        final map = <String, _CategoryEntry>{};
        for (final work in Store.instance.filterWorks(works)) {
          final key = work.medium.trim().toLowerCase();
          if (key.isEmpty) continue;
          final label = work.mediumLabel;
          final current = map[key];
          if (current == null) {
            map[key] = _CategoryEntry(medium: key, label: label, count: 1);
          } else {
            current.count++;
          }
        }
        final list = map.values.toList()
          ..sort((a, b) => b.count.compareTo(a.count));
        if (!mounted) return;
        setState(() {
          categories = list;
          entries = [];
          loading = false;
        });
      } else if (widget.kind == BrowseKind.tags) {
        final rows = await api.nextmoeTags(limit: 100, includeNsfw: nsfw);
        final list =
            rows
                .map(
                  (row) => _CatalogEntry(
                    id: (row['id'] ?? '').toString(),
                    name: (row['display_name'] ?? '').toString(),
                    count:
                        int.tryParse((row['work_count'] ?? '').toString()) ?? 0,
                  ),
                )
                .where((entry) => entry.id.isNotEmpty && entry.name.isNotEmpty)
                .toList()
              ..sort((a, b) => b.count.compareTo(a.count));
        if (!mounted) return;
        setState(() {
          entries = list;
          categories = [];
          loading = false;
        });
      } else {
        final rows = await api.nextmoeCompanies(limit: 100, includeNsfw: nsfw);
        final list = <_CatalogEntry>[];
        for (final row in rows) {
          final localized = row['localized'];
          var name = localized is Map ? textValue(localized['zh-Hans']) : '';
          if (name.isEmpty) name = textValue(row['display_name']);
          final id = (row['id'] ?? '').toString();
          if (id.isEmpty || name.isEmpty) continue;
          list.add(
            _CatalogEntry(
              id: id,
              name: name,
              count: int.tryParse((row['work_count'] ?? '').toString()) ?? 0,
            ),
          );
        }
        list.sort((a, b) => b.count.compareTo(a.count));
        if (!mounted) return;
        setState(() {
          entries = list;
          categories = [];
          loading = false;
        });
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = err.toString();
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget body;
    if (loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (error.isNotEmpty) {
      body = ErrorView(message: error, onRetry: _load);
    } else if (widget.kind == BrowseKind.categories) {
      body = categories.isEmpty
          ? const EmptyView(
              icon: Icons.category_outlined,
              title: '暂时没有分类',
              subtitle: '下拉刷新试试',
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 30),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                    child: Text(
                      '分类按目录前 100 部作品统计，点进去查看该类型作品。',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  for (final entry in categories)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: scheme.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                      child: ListTile(
                        leading: Icon(
                          Icons.category_rounded,
                          color: scheme.primary,
                        ),
                        title: Text(entry.label),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              entry.count.toString() + ' 部',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                        onTap: () =>
                            _openWorks(entry.label, medium: entry.medium),
                      ),
                    ),
                ],
              ),
            );
    } else {
      body = entries.isEmpty
          ? EmptyView(
              icon: Icons.label_outline_rounded,
              title: widget.kind == BrowseKind.tags ? '暂时没有标签' : '暂时没有会社',
              subtitle: '下拉刷新试试',
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 30),
                itemCount: entries.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  return Container(
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                    ),
                    child: ListTile(
                      title: widget.kind == BrowseKind.tags
                          ? Align(
                              alignment: Alignment.centerLeft,
                              child: TagChip(text: entry.name, showHash: true),
                            )
                          : Text(entry.name),
                      subtitle: Text(entry.count.toString() + ' 部作品'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _openWorks(
                        entry.name,
                        tagId: widget.kind == BrowseKind.tags ? entry.id : '',
                        companyId: widget.kind == BrowseKind.companies
                            ? entry.id
                            : '',
                      ),
                    ),
                  );
                },
              ),
            );
    }
    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: body,
    );
  }

  Future<void> _openWorks(
    String title, {
    String medium = '',
    String tagId = '',
    String companyId = '',
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CatalogWorksPage(
          title: title,
          medium: medium,
          tagId: tagId,
          companyId: companyId,
        ),
      ),
    );
  }
}

class CatalogWorksPage extends StatefulWidget {
  const CatalogWorksPage({
    super.key,
    required this.title,
    this.medium = '',
    this.tagId = '',
    this.companyId = '',
  });

  final String title;
  final String medium;
  final String tagId;
  final String companyId;

  @override
  State<CatalogWorksPage> createState() => _CatalogWorksPageState();
}

class _CatalogWorksPageState extends State<CatalogWorksPage> {
  bool loading = true;
  String error = '';
  List<Work> works = [];
  late String _lastContentRating;

  @override
  void initState() {
    super.initState();
    _lastContentRating = Store.instance.contentRating;
    Store.instance.addListener(_onStoreChanged);
    _load();
  }

  @override
  void dispose() {
    Store.instance.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _onStoreChanged() {
    if (Store.instance.contentRating == _lastContentRating) return;
    _lastContentRating = Store.instance.contentRating;
    if (mounted) _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = '';
      });
    }
    try {
      final result = await api.nextmoeList(
        limit: 100,
        tagId: widget.tagId,
        companyId: widget.companyId,
        includeNsfw: Store.instance.contentRating != 'sfw',
      );
      final medium = widget.medium.toLowerCase();
      final filtered = result
          .where(
            (work) => medium.isEmpty || work.medium.toLowerCase() == medium,
          )
          .toList();
      if (!mounted) return;
      setState(() {
        works = filtered;
        loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = err.toString();
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: AnimatedBuilder(
        animation: Store.instance,
        builder: (context, _) {
          if (loading) return const Center(child: CircularProgressIndicator());
          if (error.isNotEmpty)
            return ErrorView(message: error, onRetry: _load);
          final visible = Store.instance.filterWorks(works);
          if (visible.isEmpty) {
            return EmptyView(
              icon: Icons.search_off_rounded,
              title: '这里暂时没有作品',
              subtitle: '可能当前分级隐藏了内容，或这个分类还没有收录',
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 18,
              childAspectRatio: workGridAspectRatio(
                context,
                coverAspect: Store.instance.coverAspect,
              ),
            ),
            itemCount: visible.length,
            itemBuilder: (context, index) {
              final work = visible[index];
              return WorkCard(
                work: work,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => DetailPage(work: work)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _CategoryEntry {
  _CategoryEntry({
    required this.medium,
    required this.label,
    required this.count,
  });

  final String medium;
  final String label;
  int count;
}

class _CatalogEntry {
  _CatalogEntry({required this.id, required this.name, required this.count});

  final String id;
  final String name;
  final int count;
}
