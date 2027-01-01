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

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'detail_page.dart';
import 'models.dart';
import 'resource.dart';
import 'resource_page.dart';
import 'services.dart';
import 'store.dart';
import 'widgets.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    this.initialQuery = '',
    this.initialMode = 'works',
    this.autoSearch = false,
    this.showBack = false,
  });

  final String initialQuery;
  final String initialMode;
  final bool autoSearch;
  final bool showBack;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController controller = TextEditingController();
  late String mode;
  bool loading = false;
  String error = '';
  List<Work> works = [];
  bool resourceLoading = false;
  String resourceError = '';
  ResourceSearchState? resourceState;
  StreamSubscription<ResourceSearchState>? resourceSub;
  int seq = 0;
  late String _lastContentRating;

  @override
  void initState() {
    super.initState();
    controller.text = widget.initialQuery;
    mode = widget.initialMode == 'resources' ? 'resources' : 'works';
    _lastContentRating = Store.instance.contentRating;
    Store.instance.addListener(_onStoreChanged);
    if (widget.autoSearch && controller.text.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _runSearch());
    }
  }

  void _onStoreChanged() {
    final next = Store.instance.contentRating;
    if (next == _lastContentRating) return;
    _lastContentRating = next;
    if (!mounted || mode != 'works' || controller.text.trim().isEmpty) return;
    _runSearch(force: true);
  }

  @override
  void dispose() {
    Store.instance.removeListener(_onStoreChanged);
    resourceSub?.cancel();
    controller.dispose();
    super.dispose();
  }

  Future<void> _runSearch({bool force = false}) async {
    final query = controller.text.trim();
    final current = ++seq;
    FocusManager.instance.primaryFocus?.unfocus();
    if (query.isEmpty) {
      setState(() {
        loading = false;
        error = '';
        works = [];
        resourceState = null;
        resourceError = '';
        resourceLoading = false;
      });
      return;
    }
    await Store.instance.addHistory(query, mode);
    if (mode == 'works') {
      await resourceSub?.cancel();
      setState(() {
        loading = true;
        error = '';
        works = [];
        resourceLoading = false;
        resourceState = null;
        resourceError = '';
      });
      final cached = Store.instance.cachedWorks(query);
      if (!force && cached.isNotEmpty) {
        if (!mounted || current != seq) return;
        setState(() {
          works = cached;
          loading = false;
        });
        return;
      }
      try {
        final result = await api.searchWorks(
          query,
          includeNsfw: Store.instance.contentRating != 'sfw',
        );
        if (!mounted || current != seq) return;
        Store.instance.cacheWorks(query, result);
        setState(() {
          works = result;
          loading = false;
        });
      } catch (err) {
        if (!mounted || current != seq) return;
        setState(() {
          error = '搜索作品失败：' + err.toString();
          loading = false;
        });
      }
    } else {
      setState(() {
        resourceLoading = true;
        resourceError = '';
        resourceState = null;
        loading = false;
        works = [];
        error = '';
      });
      final cached = Store.instance.cachedResources(query);
      if (!force && cached != null) {
        if (!mounted || current != seq) return;
        setState(() {
          resourceState = cached;
          resourceLoading = false;
        });
        return;
      }
      await resourceSub?.cancel();
      resourceSub = api
          .searchResources(query, line: Store.instance.line, extras: true)
          .listen(
            (state) {
              if (!mounted || current != seq) return;
              Store.instance.cacheResources(query, state);
              setState(() {
                resourceState = state;
                resourceLoading = state.loading;
              });
            },
            onError: (Object err) {
              if (!mounted || current != seq) return;
              setState(() {
                resourceError = '搜索资源失败：' + err.toString();
                resourceLoading = false;
              });
            },
            onDone: () {
              if (!mounted || current != seq) return;
              setState(() => resourceLoading = false);
            },
          );
    }
  }

  void _changeMode(String value) {
    if (mode == value) return;
    setState(() => mode = value);
    if (controller.text.trim().isNotEmpty) _runSearch();
  }

  void _useHistory(HistoryItem item) {
    controller.text = item.query;
    mode = item.mode == 'resources' ? 'resources' : 'works';
    _runSearch();
  }

  Future<void> _openWork(Work work) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => DetailPage(work: work)));
  }

  Future<void> _openResource(ResourceItem item, ResourceGroup group) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ResourcePage(
          url: item.url,
          name: item.name,
          group: group.name,
          onOpenWork: (title) {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => DetailPage(work: Work(title: title)),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = SafeArea(
      top: !widget.showBack,
      child: Column(
        children: [
          if (!widget.showBack) _header(context),
          Padding(
            padding: EdgeInsets.fromLTRB(18, widget.showBack ? 8 : 0, 18, 0),
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _runSearch(),
              decoration: InputDecoration(
                hintText: '搜作品名、别名或资源名',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  onPressed: () {
                    controller.clear();
                    _runSearch(force: true);
                  },
                  tooltip: '清空',
                  icon: const Icon(Icons.close_rounded, size: 19),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
            child: Row(
              children: [
                _modeButton('作品', 'works'),
                const SizedBox(width: 8),
                _modeButton('资源', 'resources'),
                const Spacer(),
                if (widget.showBack)
                  IconButton(
                    onPressed: () => _runSearch(force: true),
                    tooltip: '重新搜索',
                    icon: const Icon(Icons.refresh_rounded),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: AnimatedBuilder(
              animation: Store.instance,
              builder: (context, _) => _content(context),
            ),
          ),
        ],
      ),
    );
    if (widget.showBack) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('搜索'),
          actions: [
            IconButton(
              onPressed: () => _runSearch(force: true),
              tooltip: '重新搜索',
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: body,
      );
    }
    return body;
  }

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 10, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '搜索',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          IconButton(
            onPressed: () => _runSearch(force: true),
            tooltip: '重新搜索',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
    );
  }

  Widget _modeButton(String label, String value) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = mode == value;
    return GestureDetector(
      onTap: () => _changeMode(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? scheme.primary : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final query = controller.text.trim();
    if (query.isEmpty) return _historyView(context);
    if (mode == 'works') return _worksView(context);
    return _resourcesView(context);
  }

  Widget _historyView(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final history = Store.instance.history;
    if (history.isEmpty) {
      return const EmptyView(
        icon: Icons.search_rounded,
        title: '搜点什么',
        subtitle: '可以搜作品名，也可以切到资源搜游戏资源',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '最近搜索',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                await Store.instance.clearHistory();
                if (mounted) setState(() {});
              },
              child: const Text('清空'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: history
              .map(
                (item) => ActionChip(
                  onPressed: () => _useHistory(item),
                  backgroundColor: scheme.surface,
                  side: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        item.mode == 'resources'
                            ? Icons.folder_zip_outlined
                            : Icons.auto_stories_outlined,
                        size: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Text(item.query),
                    ],
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _worksView(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (error.isNotEmpty) {
      return ErrorView(message: error, onRetry: () => _runSearch(force: true));
    }
    final visible = Store.instance.filterWorks(works);
    if (visible.isEmpty) {
      return const EmptyView(
        icon: Icons.search_off_rounded,
        title: '没有找到作品',
        subtitle: '换个关键词试试，或者到显示设置切换内容分级',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
          child: Text(
            '找到 ' + visible.length.toString() + ' 部作品',
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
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
              return WorkCard(work: work, onTap: () => _openWork(work));
            },
          ),
        ),
      ],
    );
  }

  Widget _resourcesView(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = resourceState;
    if (resourceLoading && state == null && resourceError.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (resourceError.isNotEmpty && state == null) {
      return ErrorView(
        message: resourceError,
        onRetry: () => _runSearch(force: true),
      );
    }
    if (state == null) {
      return const EmptyView(
        icon: Icons.folder_zip_outlined,
        title: '没有找到资源',
        subtitle: '可以直接搜资源名，或者到作品详情页看资源',
      );
    }
    final groups = state.groups;
    return RefreshIndicator(
      onRefresh: () => _runSearch(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '聚合结果',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (state.loading || !state.done) ...[
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(strokeWidth: 1.8),
                ),
                const SizedBox(width: 6),
                Text(
                  '搜索中',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ] else
                Text(
                  '已完成',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          if (state.loading && !state.done) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: state.total > 0
                    ? (state.completed / state.total).clamp(0.0, 1.0)
                    : null,
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (groups.isEmpty && state.error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 50),
              child: EmptyView(
                icon: Icons.cloud_off_rounded,
                title: '聚合资源失败',
                subtitle: state.error,
              ),
            ),
          for (final group in groups)
            ResourceGroupCard(group: group, onOpen: _openResource),
          if (groups.isEmpty && state.done)
            const Padding(
              padding: EdgeInsets.only(top: 50),
              child: EmptyView(
                icon: Icons.folder_off_outlined,
                title: '没有找到资源',
                subtitle: '换一个关键词，或者到作品详情页里找',
              ),
            ),
        ],
      ),
    );
  }
}
