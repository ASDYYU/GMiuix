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

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'kungal.dart';
import 'models.dart';
import 'native.dart';
import 'resource.dart';
import 'resource_page.dart';
import 'services.dart';
import 'store.dart';
import 'widgets.dart';

class DetailPage extends StatefulWidget {
  const DetailPage({super.key, required this.work});

  final Work work;

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  late Work work;
  bool detailLoading = false;
  bool kungalDetailLoaded = false;
  String kungalLoadedId = '';
  bool kungalExtrasLoading = false;
  String kungalResourceError = '';
  String ratingsError = '';
  String quizzesError = '';
  List<KungalResource> kungalResources = const [];
  List<WorkRating> ratings = const [];
  List<KungalQuiz> quizzes = const [];
  int kungalSeq = 0;

  bool resourceLoading = false;
  String resourceError = '';
  String resourceQuery = '';
  ResourceSearchState? resourceState;
  StreamSubscription<ResourceSearchState>? resourceSub;
  String tab = 'content';
  String resourceSource = '';
  String resourceRuntime = '';
  int resourceSeq = 0;
  bool showAllAliases = false;

  @override
  void initState() {
    super.initState();
    work = Work.fromJson(widget.work.toJson());
    _loadAll();
  }

  @override
  void dispose() {
    resourceSub?.cancel();
    super.dispose();
  }

  Future<void> _loadAll({bool force = false}) async {
    await Future.wait([
      _loadDetail(force: force),
      _loadResources(force: force),
    ]);
  }

  Future<void> _loadDetail({bool force = false}) async {
    if (mounted) setState(() => detailLoading = true);
    final oldKey = workKey(work);
    final wasFavorite = Store.instance.favorites.any(
      (item) => workKey(item) == oldKey,
    );
    final beforeTitle = work.bestTitle;
    var changed = false;
    const known = {'nextmoe', 'ymgal', 'kungal'};

    if (work.sources.where((item) => known.contains(item.source)).isEmpty &&
        work.id.isEmpty &&
        work.title.trim().isNotEmpty) {
      try {
        final found = await api.searchWorks(work.bestTitle, includeNsfw: true);
        final match = bestWorkMatch(work, found);
        if (match != null) {
          mergeInto(work, match);
          changed = true;
          if (mounted) setState(() {});
        }
      } catch (_) {
        // 标题匹配失败时仍保留已有信息。
      }
    }

    final pending = work.sources
        .where((item) => known.contains(item.source) && item.id.isNotEmpty)
        .toList();
    for (final source in pending) {
      try {
        Work? incoming;
        if (source.source == 'nextmoe') {
          incoming = await api.nextmoeDetail(source.id);
        } else if (source.source == 'ymgal') {
          incoming = await api.ymgalDetail(source.id);
        } else if (source.source == 'kungal') {
          incoming = await api.kungalDetail(source.id, includeNsfw: true);
          if (incoming != null) kungalDetailLoaded = true;
        }
        if (incoming == null) continue;
        mergeInto(work, incoming);
        changed = true;
        if (mounted) setState(() {});
      } catch (_) {
        // 一个来源失败时继续尝试其他来源。
      }
    }

    if (work.kungalId.isNotEmpty &&
        work.sources.any((item) => item.source == 'kungal') &&
        !work.sources.any((item) => item.source == 'nextmoe')) {
      try {
        final extra = await api.nextmoeDetail(work.kungalId);
        if (extra != null && workMatchScore(work, extra) > 0) {
          mergeInto(work, extra);
          changed = true;
          if (mounted) setState(() {});
        }
      } catch (_) {
        // NextMoe 只是补充来源，失败不影响鲲站数据。
      }
    }

    if (!kungalDetailLoaded) {
      try {
        final matched = await api.kungalForWork(work, includeNsfw: true);
        if (matched != null) {
          mergeInto(work, matched);
          kungalDetailLoaded = true;
          changed = true;
          if (mounted) setState(() {});
        }
      } catch (_) {
        // 没有匹配到鲲站作品时保留现有来源内容。
      }
    }

    if (!mounted) return;
    final changedTitle = beforeTitle != work.bestTitle;
    if (changed) {
      final newKey = workKey(work);
      if (newKey != oldKey && wasFavorite) {
        await Store.instance.replaceFavorite(oldKey, work);
      }
      setState(() {});
      if (changedTitle) await _loadResources(force: true);
    }
    if (mounted) setState(() => detailLoading = false);
    if (work.kungalId.isNotEmpty) {
      unawaited(_loadKungalExtras(force: force));
    }
  }

  Future<void> _loadKungalExtras({bool force = false}) async {
    final id = work.kungalId;
    if (id.isEmpty) return;
    final current = ++kungalSeq;
    final fresh = force || kungalLoadedId != id;
    if (mounted) {
      setState(() {
        kungalExtrasLoading = true;
        if (fresh) {
          kungalResources = const [];
          ratings = const [];
          quizzes = const [];
        }
        kungalResourceError = '';
        ratingsError = '';
        quizzesError = '';
        kungalLoadedId = id;
        resourceSource = '';
        resourceRuntime = '';
      });
    }
    Future<({List<T>? data, String error})> safe<T>(
      Future<List<T>> future,
    ) async {
      try {
        return (data: await future, error: '');
      } catch (error) {
        return (data: null, error: error.toString());
      }
    }

    final resourcesFuture = safe<KungalResource>(api.kungalResources(id));
    final ratingsFuture = safe<WorkRating>(api.kungalRatings(id));
    final quizzesFuture = safe<KungalQuiz>(api.kungalQuizzes(id));
    final resourceResult = await resourcesFuture;
    final ratingResult = await ratingsFuture;
    final quizResult = await quizzesFuture;
    if (!mounted || current != kungalSeq || work.kungalId != id) return;
    setState(() {
      kungalExtrasLoading = false;
      if (resourceResult.data != null) {
        kungalResources = resourceResult.data!;
      } else {
        kungalResourceError = resourceResult.error;
      }
      if (ratingResult.data != null) {
        ratings = ratingResult.data!;
      } else {
        ratingsError = ratingResult.error;
      }
      if (quizResult.data != null) {
        quizzes = quizResult.data!;
      } else {
        quizzesError = quizResult.error;
      }
    });
  }

  Future<void> _loadResources({bool force = false}) async {
    final query = work.bestTitle;
    if (query.isEmpty) return;
    final current = ++resourceSeq;
    if (mounted) {
      setState(() {
        resourceLoading = true;
        resourceError = '';
        if (force || query != resourceQuery) resourceState = null;
        resourceQuery = query;
      });
    }
    final cached = Store.instance.cachedResources(query);
    if (!force && cached != null) {
      if (!mounted || current != resourceSeq) return;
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
            if (!mounted || current != resourceSeq) return;
            Store.instance.cacheResources(query, state);
            setState(() {
              resourceState = state;
              resourceLoading = state.loading;
            });
          },
          onError: (Object err) {
            if (!mounted || current != resourceSeq) return;
            setState(() {
              resourceError = err.toString();
              resourceLoading = false;
            });
          },
          onDone: () {
            if (!mounted || current != resourceSeq) return;
            setState(() => resourceLoading = false);
          },
        );
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openUrl(String url) async {
    if (url.isEmpty) {
      _snack('没有可打开的链接');
      return;
    }
    final ok = await NativeBridge.openExternal(url);
    if (!ok) _snack('没有可以打开链接的应用');
  }

  Future<void> _copyTitle() async {
    await Clipboard.setData(ClipboardData(text: work.bestTitle));
    _snack('标题已复制');
  }

  Future<void> _openSource() async {
    if (work.sources.isEmpty) {
      _snack('没有来源信息');
      return;
    }
    final source = work.sources.first;
    final url = source.source == 'nextmoe'
        ? 'https://nextmoe.dev/works/' + Uri.encodeComponent(source.id)
        : source.source == 'ymgal'
        ? 'https://www.ymgal.games/ga/' + Uri.encodeComponent(source.id)
        : source.source == 'kungal'
        ? 'https://www.kungal.com/galgame/' + Uri.encodeComponent(source.id)
        : '';
    if (url.isEmpty) {
      _snack('这个来源没有网页入口');
      return;
    }
    await _openUrl(url);
  }

  Future<void> _openKungalWork({String suffix = ''}) async {
    if (work.kungalId.isEmpty) {
      _snack('还没有匹配到鲲站作品');
      return;
    }
    await _openUrl('https://www.kungal.com/galgame/${work.kungalId}$suffix');
  }

  Future<void> _openPurchases() async {
    final links = _purchaseLinks();
    if (links.isEmpty) {
      _snack('暂无正版购买链接');
      return;
    }
    if (links.length == 1) {
      await _openUrl(links.first.url);
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('正版购买'), dense: true),
            for (final link in links)
              ListTile(
                leading: const Icon(Icons.shopping_bag_outlined),
                title: Text(link.displayLabel),
                subtitle: Text(
                  link.url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _openUrl(link.url);
                },
              ),
          ],
        ),
      ),
    );
  }

  List<WorkLink> _purchaseLinks() {
    bool isNetdisk(String url) {
      final lower = url.toLowerCase();
      return lower.contains('pan.baidu.com') ||
          lower.contains('pan.quark.cn') ||
          lower.contains('aliyundrive.com') ||
          lower.contains('alipan.com') ||
          lower.contains('lanzou');
    }

    return work.links.where((link) {
      final site = link.site.toLowerCase();
      final allowed =
          site == 'steam' ||
          site == 'dlsite' ||
          site == 'official_site' ||
          link.label.contains('购买') ||
          link.label.contains('官网');
      return allowed && !isNetdisk(link.url);
    }).toList();
  }

  Future<void> _openWorkResource(ResourceItem item, ResourceGroup group) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ResourcePage(
          url: item.url,
          name: item.name,
          group: group.name,
          image: work.imageUrl,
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

  Future<void> _showKungalDownload(KungalResource resource) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _KungalDownloadSheet(resource: resource),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.instance,
      builder: (context, _) {
        final favorite = Store.instance.isFavorite(work);
        return Scaffold(
          appBar: AppBar(
            title: const Text('作品详情'),
            actions: [
              IconButton(
                onPressed: _openSource,
                tooltip: '打开来源',
                icon: const Icon(Icons.open_in_new_rounded),
              ),
              IconButton(
                onPressed: () async {
                  await Store.instance.toggleFavorite(work);
                },
                tooltip: favorite ? '取消收藏' : '收藏',
                icon: Icon(
                  favorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: favorite ? const Color(0xFFE5484D) : null,
                ),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () => _loadAll(force: true),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _header(context)),
                SliverToBoxAdapter(child: _tabContent(context)),
                const SliverToBoxAdapter(child: SizedBox(height: 34)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tabContent(BuildContext context) {
    switch (tab) {
      case 'games':
        return _kungalResourcesTab(context, patch: false);
      case 'patches':
        return _kungalResourcesTab(context, patch: true);
      case 'ratings':
        return _ratingsTab(context);
      case 'quizzes':
        return _quizzesTab(context);
      case 'resources':
        return _resourcesTab(context);
      default:
        return _contentTab(context);
    }
  }

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final year = work.year ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            work.bestTitle,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (work.rating != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 19,
                      color: Color(0xFFF2A93B),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _numberText(work.rating!) + '/10',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (work.ratingCount > 0) ...[
                      const SizedBox(width: 4),
                      Text(
                        '${work.ratingCount}人',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              if (work.company.isNotEmpty)
                Text(
                  work.company,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              if (year.isNotEmpty)
                Text(
                  year,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              if (work.isAdultWork)
                const TagChip(text: 'R18', color: Color(0xFFE5484D))
              else
                const TagChip(text: 'SFW', color: Color(0xFF2FA36B)),
            ],
          ),
          if (_workBadges().isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: _workBadges()),
          ],
          if (work.tagStats.isNotEmpty || work.tags.isNotEmpty) ...[
            const SizedBox(height: 12),
            _tags(context),
          ],
          if (_hasRatings()) ...[
            const SizedBox(height: 16),
            _ratingsOverview(context),
          ],
          if (work.playtimes.isNotEmpty) ...[
            const SizedBox(height: 10),
            _playtimesOverview(context),
          ],
          if (work.viewCount > 0 ||
              work.likeCount > 0 ||
              work.favoriteCount > 0) ...[
            const SizedBox(height: 12),
            _statsOverview(context),
          ],
          const SizedBox(height: 16),
          _actions(context, Store.instance.isFavorite(work)),
          const SizedBox(height: 18),
          _tabBar(context),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  List<Widget> _workBadges() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final badges = <Widget>[];
    for (final type in work.resourceTypes) {
      badges.add(
        _badge(kungalResourceTypeLabel(type), _typeColor(type), filled: true),
      );
    }
    for (final platform in work.resourcePlatforms) {
      badges.add(
        _badge(kungalPlatformLabel(platform), scheme.onSurfaceVariant),
      );
    }
    for (final language in work.resourceLanguages) {
      badges.add(
        _badge(kungalLanguageLabel(language), const Color(0xFF2F8F6B)),
      );
    }
    return badges;
  }

  Color _typeColor(String type) {
    switch (type.toLowerCase()) {
      case 'game':
        return const Color(0xFF2F6FED);
      case 'patch':
      case 'translation':
      case 'fix':
      case 'save':
      case 'manual':
      case 'crack':
      case 'update':
        return const Color(0xFFD97706);
      case 'collection':
        return const Color(0xFF7C3AED);
      case 'ost':
      case 'music':
        return const Color(0xFFD9468A);
      case 'cg':
        return const Color(0xFF0E9F8A);
      default:
        return const Color(0xFF64748B);
    }
  }

  Widget _badge(String text, Color color, {bool filled = false}) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: filled
            ? color.withValues(alpha: 0.14)
            : color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: color.withValues(alpha: filled ? 0.45 : 0.22),
        ),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _tags(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final stats = work.tagStats.where((tag) => tag.name.isNotEmpty).toList();
    if (stats.isEmpty) {
      return Wrap(
        spacing: 7,
        runSpacing: 7,
        children: work.tags
            .take(8)
            .map((item) => TagChip(text: item, showHash: true))
            .toList(),
      );
    }
    stats.sort((a, b) {
      final aMeta = a.kind == 'meta' ? 1 : 0;
      final bMeta = b.kind == 'meta' ? 1 : 0;
      if (aMeta != bMeta) return aMeta - bMeta;
      return b.count.compareTo(a.count);
    });
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: stats.take(14).map((tag) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '#${tag.name}',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (tag.count > 0) ...[
                const SizedBox(width: 4),
                Text(
                  '+${tag.count}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  bool _hasRatings() {
    if (work.rating != null) return true;
    return work.externalRatings.any(
      (entry) => entry.site.toLowerCase() != 'nextmoe' || work.rating == null,
    );
  }

  Widget _ratingsOverview(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cards = <Widget>[];
    if (work.rating != null) {
      cards.add(
        _scoreCard(
          label: 'Galgame',
          value: _numberText(work.rating!) + '/10',
          count: work.ratingCount,
          primary: true,
        ),
      );
    }
    for (final entry in work.externalRatings) {
      if (entry.site.toLowerCase() == 'nextmoe' && work.rating != null)
        continue;
      if (entry.value <= 0) continue;
      cards.add(
        _scoreCard(
          label: entry.label,
          value: ratingValueText(entry),
          count: entry.voteCount,
          rank: entry.rank,
        ),
      );
    }
    if (cards.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '多站评分',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '数据来自鲲站',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: cards
                  .map(
                    (card) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: card,
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _scoreCard({
    required String label,
    required String value,
    required int count,
    int? rank,
    bool primary = false,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = primary ? scheme.onPrimaryContainer : scheme.onSurface;
    return Container(
      width: 112,
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
      decoration: BoxDecoration(
        color: primary
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: foreground.withValues(alpha: 0.75),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (count > 0) ...[
            const SizedBox(height: 2),
            Text(
              '$count人',
              style: theme.textTheme.labelSmall?.copyWith(
                color: foreground.withValues(alpha: 0.75),
              ),
            ),
          ],
          if (rank != null) ...[
            const SizedBox(height: 2),
            Text(
              '排名 $rank',
              style: theme.textTheme.labelSmall?.copyWith(
                color: foreground.withValues(alpha: 0.75),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _playtimesOverview(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule_rounded, size: 15),
              const SizedBox(width: 5),
              Text(
                '游玩时长',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 7,
            children: work.playtimes.map((stat) {
              final label = stat.site == 'nextmoe'
                  ? '本站'
                  : (stat.site == 'erogamescape' ? '批评空间' : stat.label);
              final duration = stat.durationText;
              if (duration.isEmpty) return const SizedBox.shrink();
              return Text.rich(
                TextSpan(
                  style: theme.textTheme.bodySmall,
                  children: [
                    TextSpan(
                      text: '$label ',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    TextSpan(
                      text: duration,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (stat.voteCount > 0)
                      TextSpan(
                        text: '·${stat.voteCount}人',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _statsOverview(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget item(IconData icon, String label, int count) => Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 15, color: scheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            '$label ',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          Text(
            '$count',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          if (work.viewCount > 0)
            item(Icons.visibility_outlined, '浏览', work.viewCount),
          if (work.likeCount > 0)
            item(Icons.thumb_up_alt_outlined, '点赞', work.likeCount),
          if (work.favoriteCount > 0)
            item(Icons.favorite_border_rounded, '收藏', work.favoriteCount),
        ],
      ),
    );
  }

  Widget _actions(BuildContext context, bool favorite) {
    final purchases = _purchaseLinks();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        FilledButton.icon(
          onPressed: () async {
            await Store.instance.toggleFavorite(work);
          },
          icon: Icon(
            favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            size: 18,
          ),
          label: Text(favorite ? '已收藏' : '收藏'),
        ),
        OutlinedButton.icon(
          onPressed: _copyTitle,
          icon: const Icon(Icons.copy_rounded, size: 17),
          label: const Text('复制标题'),
        ),
        if (work.kungalId.isNotEmpty) ...[
          OutlinedButton.icon(
            onPressed: () => _openKungalWork(),
            icon: const Icon(Icons.bookmark_add_outlined, size: 17),
            label: const Text('标记'),
          ),
          OutlinedButton.icon(
            onPressed: () => _openKungalWork(suffix: '?tab=rating'),
            icon: const Icon(Icons.stars_rounded, size: 17),
            label: const Text('评分'),
          ),
          OutlinedButton.icon(
            onPressed: purchases.isEmpty ? null : _openPurchases,
            icon: const Icon(Icons.shopping_bag_outlined, size: 17),
            label: const Text('正版购买'),
          ),
          OutlinedButton.icon(
            onPressed: () => _openKungalWork(suffix: '/edit'),
            icon: const Icon(Icons.edit_outlined, size: 17),
            label: const Text('编辑资料'),
          ),
        ] else if (purchases.isNotEmpty)
          OutlinedButton.icon(
            onPressed: _openPurchases,
            icon: const Icon(Icons.shopping_bag_outlined, size: 17),
            label: const Text('正版购买'),
          ),
        if (work.kungalId.isNotEmpty)
          OutlinedButton.icon(
            onPressed: () => _openKungalWork(),
            icon: const Icon(Icons.public_rounded, size: 17),
            label: const Text('鲲站原页'),
          ),
      ],
    );
  }

  Widget _tabBar(BuildContext context) {
    const tabs = <(String, String)>[
      ('content', '游戏介绍'),
      ('games', '本体资源下载'),
      ('patches', '补丁资源下载'),
      ('ratings', '评论区'),
      ('quizzes', '题库'),
      ('resources', '资源搜索'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(right: 4),
      child: Row(
        children: [
          for (final item in tabs)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _tabButton(context, item.$1, item.$2),
            ),
        ],
      ),
    );
  }

  Widget _tabButton(BuildContext context, String value, String label) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = tab == value;
    return GestureDetector(
      onTap: () => setState(() {
        if (tab != value) {
          resourceSource = '';
          resourceRuntime = '';
        }
        tab = value;
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? scheme.primary : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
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

  List<String> _aliases() {
    final seen = <String>{};
    final out = <String>[];
    for (final value in [work.titleOrig, work.titleZh, ...work.aliases]) {
      final text = value.trim();
      if (text.isEmpty || text == work.bestTitle) continue;
      if (seen.add(text)) out.add(text);
    }
    return out;
  }

  Widget _infoCard(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final category = work.mediumLabel.isEmpty
        ? (work.tags.isNotEmpty ? work.tags.first : '')
        : work.mediumLabel;
    final author = work.author.isNotEmpty
        ? work.author
        : (work.company.isNotEmpty ? work.company : '');
    final created = formatCnDateTime(work.createdAt);
    final updated = formatCnDateTime(work.updatedAt);
    final aliases = _aliases();
    final shownAliases = showAllAliases ? aliases : aliases.take(8).toList();
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSurfaceVariant,
      fontWeight: FontWeight.w700,
    );
    final valueStyle = theme.textTheme.bodySmall?.copyWith(height: 1.45);
    Widget row(String label, String value) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 64, child: Text(label, style: labelStyle)),
            Expanded(
              child: Text(value.isEmpty ? '暂无' : value, style: valueStyle),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 11),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row('分类', category),
          row('作者', author),
          row('发布时间', created),
          row('更新时间', updated),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 64, child: Text('别名', style: labelStyle)),
                Expanded(
                  child: aliases.isEmpty
                      ? Text('暂无', style: valueStyle)
                      : Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: shownAliases
                              .map(
                                (item) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Text(
                                    item,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ),
              ],
            ),
          ),
          if (aliases.length > 8)
            Padding(
              padding: const EdgeInsets.only(left: 64),
              child: TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () =>
                    setState(() => showAllAliases = !showAllAliases),
                child: Text(
                  showAllAliases ? '收起别名' : '展开全部别名（${aliases.length}）',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _contentTab(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final summary = kungalPlainText(htmlToPlainText(work.summary));
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Store.instance.coverRatio == '16:9' ? 360 : 230,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: AspectRatio(
                  aspectRatio: Store.instance.coverAspect,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: CoverImage(url: work.imageUrl, fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _infoCard(context),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '简介',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (detailLoading)
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  summary.isEmpty
                      ? (detailLoading ? '正在补全简介...' : '暂无简介')
                      : summary,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    height: 1.7,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (work.sources.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: work.sources
                  .map(
                    (item) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.hub_outlined,
                            size: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _sourceLabel(item.source),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionHeader(
    BuildContext context, {
    required String title,
    required String subtitle,
    int? count,
    bool loading = false,
    VoidCallback? onRefresh,
    VoidCallback? onOriginal,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (count != null) ...[
                    const SizedBox(width: 6),
                    Text(
                      '$count',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (loading) ...[
                    const SizedBox(width: 8),
                    const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (onOriginal != null)
          TextButton(onPressed: onOriginal, child: const Text('打开原页')),
        if (onRefresh != null)
          TextButton(onPressed: onRefresh, child: const Text('刷新')),
      ],
    );
  }

  Widget _kungalResourcesTab(BuildContext context, {required bool patch}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final all = kungalResources
        .where((item) => patch ? item.isPatch : !item.isPatch)
        .toList();
    final sourceCounts = <String, int>{};
    for (final item in all) {
      sourceCounts[item.source] = (sourceCounts[item.source] ?? 0) + 1;
    }
    final sources = sourceCounts.keys.toList();
    const sourceOrder = ['forum', 'letmoe', 'moyu'];
    sources.sort((a, b) {
      final ai = sourceOrder.indexOf(a);
      final bi = sourceOrder.indexOf(b);
      if (ai != bi) {
        return (ai < 0 ? sourceOrder.length : ai).compareTo(
          bi < 0 ? sourceOrder.length : bi,
        );
      }
      return a.compareTo(b);
    });
    final currentSourceValid = sources.contains(resourceSource);
    final source = currentSourceValid
        ? resourceSource
        : (sources.isEmpty ? '' : sources.first);
    final sourceItems = all.where((item) => item.source == source).toList();
    final typeCounts = <String, int>{};
    for (final item in sourceItems) {
      for (final type in item.runtimeLabels) {
        typeCounts[type] = (typeCounts[type] ?? 0) + 1;
      }
    }
    final runtime =
        currentSourceValid && typeCounts.containsKey(resourceRuntime)
        ? resourceRuntime
        : '';
    final filtered = runtime.isEmpty
        ? sourceItems
        : sourceItems
              .where((item) => item.runtimeLabels.contains(runtime))
              .toList();
    const typeOrder = ['KRKR', 'Win', '安卓', 'Switch 2', 'GameHub', '其他'];
    final sortedTypes = typeCounts.entries.toList()
      ..sort((a, b) {
        final ai = typeOrder.indexOf(a.key);
        final bi = typeOrder.indexOf(b.key);
        if (ai != bi) {
          return (ai < 0 ? typeOrder.length : ai).compareTo(
            bi < 0 ? typeOrder.length : bi,
          );
        }
        return b.value.compareTo(a.value);
      });
    final title = patch ? '补丁资源下载' : '本体资源下载';
    final subtitle = work.kungalId.isEmpty
        ? '还没匹配到鲲站作品，可以先用资源搜索'
        : '来自鲲站 / SakuGAL / Moyu；点开可获取下载地址';
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            context,
            title: title,
            subtitle: subtitle,
            count: all.length,
            loading: kungalExtrasLoading,
            onRefresh: work.kungalId.isEmpty
                ? null
                : () => _loadKungalExtras(force: true),
            onOriginal: work.kungalId.isEmpty ? null : _openKungalWork,
          ),
          const SizedBox(height: 8),
          if (kungalExtrasLoading && all.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 44),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (kungalResourceError.isNotEmpty && all.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: ErrorView(
                message: kungalResourceError,
                onRetry: () => _loadKungalExtras(force: true),
              ),
            )
          else if (all.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: EmptyView(
                icon: patch
                    ? Icons.extension_outlined
                    : Icons.folder_zip_outlined,
                title: patch ? '没有补丁资源' : '没有本体资源',
                subtitle: work.kungalId.isEmpty
                    ? '还没匹配到鲲站作品'
                    : '鲲站、SakuGAL、Moyu 暂时没有这类资源',
              ),
            )
          else ...[
            Text(
              '资源站点',
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in sources)
                  _resourceSourceTab(
                    item,
                    sourceCounts[item] ?? 0,
                    selected: item == source,
                    onTap: () => setState(() {
                      resourceSource = item;
                      resourceRuntime = '';
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  '类型',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${kungalResourceSourceLabel(source)} 有 ${sourceItems.length} 条',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _resourceTypeChip(
                  '全部',
                  sourceItems.length,
                  selected: runtime.isEmpty,
                  onTap: () => setState(() => resourceRuntime = ''),
                ),
                for (final entry in sortedTypes)
                  _resourceTypeChip(
                    entry.key,
                    entry.value,
                    selected: runtime == entry.key,
                    onTap: () => setState(() => resourceRuntime = entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '当前：${kungalResourceSourceLabel(source)}${runtime.isEmpty ? '' : ' · $runtime'} · ${filtered.length} 条',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            if (filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 20, bottom: 20),
                child: EmptyView(
                  icon: Icons.filter_alt_off_outlined,
                  title: '这个筛选下没有资源',
                  subtitle: '换一个类型或站点看看',
                ),
              )
            else
              for (final resource in filtered)
                _kungalResourceCard(context, resource),
            if (kungalExtrasLoading)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '正在刷新...',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _resourceSourceTab(
    String source,
    int count, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primary
              : scheme.surfaceContainerHighest.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? scheme.primary
                : scheme.outlineVariant.withValues(alpha: 0.55),
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.22),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              kungalResourceSourceLabel(source),
              style: theme.textTheme.labelLarge?.copyWith(
                color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: theme.textTheme.labelSmall?.copyWith(
                color: selected
                    ? scheme.onPrimary.withValues(alpha: 0.85)
                    : scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resourceTypeChip(
    String label,
    int count, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primary.withValues(alpha: 0.14)
              : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? scheme.primary.withValues(alpha: 0.7)
                : scheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        child: Text(
          '$label $count',
          style: theme.textTheme.labelMedium?.copyWith(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _kungalResourceCard(BuildContext context, KungalResource resource) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final meta = <Widget>[];
    meta.add(_miniChip(resource.sourceLabel));
    for (final label in resource.metaTypeLabels) {
      meta.add(_miniChip(label));
    }
    for (final language in resource.languages) {
      meta.add(_miniChip(kungalLanguageLabel(language)));
    }
    if (resource.sizeLabel.isNotEmpty) meta.add(_miniChip(resource.sizeLabel));
    final footer = <String>[];
    if (resource.downloadCount > 0) footer.add('${resource.downloadCount} 次下载');
    if (resource.updatedAt.isNotEmpty)
      footer.add(_dateText(resource.updatedAt));
    if (resource.author.isNotEmpty) footer.add('by ${resource.author}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _showKungalDownload(resource),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _badge(
                      resource.typeLabel,
                      _typeColor(resource.typeKey),
                      filled: true,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        resource.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 5, runSpacing: 5, children: meta),
                if (resource.providers.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    '来源：${resource.providers.map(_providerLabel).join('、')}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (resource.content.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    resource.content,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ],
                if (footer.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    footer.join(' · '),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _showKungalDownload(resource),
                    icon: const Icon(Icons.download_rounded, size: 17),
                    label: const Text('获取下载'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _miniChip(String text) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _ratingsTab(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            context,
            title: '评论区',
            subtitle: work.ratingCount > 0
                ? '评论来自鲲站，共 ${work.ratingCount} 条评价'
                : '评论来自鲲站',
            count: ratings.length,
            loading: kungalExtrasLoading,
            onRefresh: work.kungalId.isEmpty
                ? null
                : () => _loadKungalExtras(force: true),
            onOriginal: work.kungalId.isEmpty
                ? null
                : () => _openKungalWork(suffix: '?tab=rating'),
          ),
          const SizedBox(height: 8),
          if (work.kungalId.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.edit_outlined,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      '评论、评分、点赞和关注在鲲站进行',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _openKungalWork(suffix: '?tab=rating'),
                    child: const Text('去鲲站写评论'),
                  ),
                ],
              ),
            ),
          ],
          if (kungalExtrasLoading && ratings.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 44),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (ratingsError.isNotEmpty && ratings.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: ErrorView(
                message: ratingsError,
                onRetry: () => _loadKungalExtras(force: true),
              ),
            )
          else if (ratings.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 32),
              child: EmptyView(
                icon: Icons.rate_review_outlined,
                title: '还没有评论',
                subtitle: '鲲站上暂时没有这部作品的评分评论',
              ),
            )
          else ...[
            for (final rating in ratings) _ratingCard(context, rating),
            if (work.ratingCount > ratings.length)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 10),
                child: Text(
                  '只展示了最新 ${ratings.length} 条，去鲲站看全部 ${work.ratingCount} 条',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _ratingCard(BuildContext context, WorkRating rating) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final aspects = <Widget>[];
    for (final key in const [
      'art',
      'story',
      'voice',
      'music',
      'system',
      'character',
      'route',
      'replay_value',
    ]) {
      final value = rating.aspectScores[key];
      if (value == null) continue;
      final label = kungalAspectLabels[key] ?? key;
      aspects.add(_miniChip('$label ${_numberText(value)}'));
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 8),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: scheme.primaryContainer,
                child: Text(
                  rating.author.isEmpty
                      ? '?'
                      : rating.author.substring(0, 1).toUpperCase(),
                  style: TextStyle(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rating.author.isEmpty ? '匿名用户' : rating.author,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _timeAgo(rating.createdAt),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (rating.overall != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      rating.scoreText,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFF2A93B),
                      ),
                    ),
                    Text(
                      '/10',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 5,
            children: [
              _miniChip(rating.recommendLabel),
              if (rating.playStatusLabel.isNotEmpty)
                _miniChip(rating.playStatusLabel),
              for (final type in rating.gameTypes)
                _miniChip(kungalGameTypeLabels[type] ?? type),
              if (rating.spoilerLevel.isNotEmpty &&
                  rating.spoilerLevel != 'none')
                _miniChip('含剧透'),
            ],
          ),
          if (rating.text.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              rating.text,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.65),
            ),
          ],
          if (aspects.isNotEmpty) ...[
            const SizedBox(height: 9),
            Wrap(spacing: 5, runSpacing: 5, children: aspects),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.visibility_outlined,
                size: 13,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 3),
              Text(
                '${rating.viewCount}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                Icons.thumb_up_alt_outlined,
                size: 13,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 3),
              Text(
                '${rating.likeCount}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 13,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 3),
              Text(
                '${rating.commentCount}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => _openUrl(
                  'https://www.kungal.com/galgame-rating/${rating.id}',
                ),
                child: const Text('阅读详情'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quizzesTab(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            context,
            title: '题库',
            subtitle: '题目来自鲲站',
            count: quizzes.length,
            loading: kungalExtrasLoading,
            onRefresh: work.kungalId.isEmpty
                ? null
                : () => _loadKungalExtras(force: true),
            onOriginal: work.kungalId.isEmpty ? null : _openKungalWork,
          ),
          const SizedBox(height: 8),
          if (kungalExtrasLoading && quizzes.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 44),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (quizzesError.isNotEmpty && quizzes.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: ErrorView(
                message: quizzesError,
                onRetry: () => _loadKungalExtras(force: true),
              ),
            )
          else if (quizzes.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 32),
              child: EmptyView(
                icon: Icons.help_outline_rounded,
                title: '暂无题目',
                subtitle: '鲲站上这部作品暂时还没有题库',
              ),
            )
          else
            for (final quiz in quizzes) _quizCard(context, quiz),
        ],
      ),
    );
  }

  Widget _quizCard(BuildContext context, KungalQuiz quiz) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openUrl(quiz.webUrl),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        quiz.prompt.isEmpty ? '（无题目文本）' : quiz.prompt,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    if (quiz.category.isNotEmpty) _miniChip(quiz.category),
                    if (quiz.type.isNotEmpty)
                      _miniChip(_quizTypeLabel(quiz.type)),
                    if (quiz.difficulty > 0)
                      _miniChip('难度 ${quiz.difficulty}/5'),
                    if (quiz.author.isNotEmpty) _miniChip('出题 ${quiz.author}'),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  '${quiz.answerCount} 人作答 · 答对 ${quiz.correctCount} 次 · ${quiz.viewCount} 次浏览',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _resourcesTab(BuildContext context) {
    final state = resourceState;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            context,
            title: '资源搜索',
            subtitle: 'SearchGal + SakuGAL，搜同名资源兜底',
            loading: resourceLoading,
            onRefresh: () => _loadResources(force: true),
          ),
          if (state != null && (state.loading || !state.done)) ...[
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: state.total > 0
                    ? (state.completed / state.total).clamp(0.0, 1.0)
                    : null,
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (resourceError.isNotEmpty && state == null)
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: ErrorView(
                message: resourceError,
                onRetry: () => _loadResources(force: true),
              ),
            )
          else if (state == null && resourceLoading)
            const Padding(
              padding: EdgeInsets.only(top: 44),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state == null)
            const Padding(
              padding: EdgeInsets.only(top: 32),
              child: EmptyView(
                icon: Icons.folder_zip_outlined,
                title: '还没有资源',
                subtitle: '可以点右上角刷新重新搜索',
              ),
            )
          else ...[
            for (final group in state.groups)
              ResourceGroupCard(
                group: group,
                imageHint: work.imageUrl,
                onOpen: _openWorkResource,
              ),
            if (state.groups.isEmpty && state.done)
              Padding(
                padding: const EdgeInsets.only(top: 32),
                child: EmptyView(
                  icon: Icons.folder_off_outlined,
                  title: '没有找到资源',
                  subtitle: state.error.isEmpty ? '可以换一个关键词再试' : state.error,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

String _numberText(double value) {
  if (value == value.roundToDouble()) return value.toStringAsFixed(1);
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

String _sourceLabel(String source) {
  switch (source) {
    case 'nextmoe':
      return 'NextMoe';
    case 'ymgal':
      return '月幕';
    case 'kungal':
      return '鲲站';
    default:
      return source;
  }
}

String _providerLabel(String provider) {
  switch (provider.toLowerCase()) {
    case 'quark':
      return '夸克网盘';
    case 'baidu':
      return '百度网盘';
    case 'aliyun':
      return '阿里云盘';
    case 'lanzou':
      return '蓝奏云';
    case 'xunlei':
      return '迅雷';
    case '123pan':
      return '123 云盘';
    case 's3':
      return 'S3 存储';
    default:
      return provider;
  }
}

String _quizTypeLabel(String value) {
  switch (value) {
    case 'single_choice':
      return '单选';
    case 'multiple_choice':
      return '多选';
    case 'true_false':
      return '判断';
    case 'short_answer':
      return '简答';
    default:
      return value;
  }
}

String _dateText(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw;
  final local = parsed.toLocal();
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
}

String _timeAgo(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw;
  final diff = DateTime.now().difference(parsed.toLocal());
  if (diff.inMinutes < 1) return '刚刚';
  if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
  if (diff.inHours < 24) return '${diff.inHours}小时前';
  if (diff.inDays < 30) return '${diff.inDays}天前';
  return _dateText(raw);
}

class _KungalDownloadSheet extends StatefulWidget {
  const _KungalDownloadSheet({required this.resource});

  final KungalResource resource;

  @override
  State<_KungalDownloadSheet> createState() => _KungalDownloadSheetState();
}

class _KungalDownloadSheetState extends State<_KungalDownloadSheet> {
  late Future<KungalDownload> future;

  @override
  void initState() {
    super.initState();
    future = api.kungalDownload(widget.resource);
  }

  void retry() {
    setState(() {
      future = api.kungalDownload(widget.resource);
    });
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已复制')));
    }
  }

  Future<void> _open(String url) async {
    final ok = await NativeBridge.openExternal(url);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('没有可以打开链接的应用')));
    }
  }

  Widget _codeRow(String label, String value) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Text(
            '$label：',
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(onPressed: () => _copy(value), child: const Text('复制')),
        ],
      ),
    );
  }

  Widget _linkCard(KungalDownloadLink link) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 8),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  link.displayProvider,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (link.expired)
                Text(
                  '已失效',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: const Color(0xFFE5484D),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              if (link.isPrimary && !link.expired)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(
                    '首选',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: const Color(0xFF2FA36B),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          SelectableText(
            link.url,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (link.extractionCode.isNotEmpty)
            _codeRow('提取码', link.extractionCode),
          if (link.archivePassword.isNotEmpty)
            _codeRow('解压密码', link.archivePassword),
          if (link.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                link.note,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () => _copy(link.url),
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: const Text('复制链接'),
              ),
              const SizedBox(width: 4),
              FilledButton.icon(
                onPressed: link.expired ? null : () => _open(link.url),
                icon: const Icon(Icons.open_in_new_rounded, size: 15),
                label: const Text('打开'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final resource = widget.resource;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.82,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      resource.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: [
                  Text(
                    resource.typeLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (resource.sizeLabel.isNotEmpty)
                    Text(
                      '· ${resource.sizeLabel}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  Text(
                    '· ${resource.sourceLabel}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                child: SingleChildScrollView(
                  child: FutureBuilder<KungalDownload>(
                    future: future,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const SizedBox(
                          height: 150,
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (snapshot.hasError) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '获取下载地址失败：${snapshot.error}',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              onPressed: retry,
                              icon: const Icon(Icons.refresh_rounded, size: 17),
                              label: const Text('重试'),
                            ),
                          ],
                        );
                      }
                      final data = snapshot.data ?? const KungalDownload();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (data.message.isNotEmpty) ...[
                            Text(
                              data.message,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                          if (data.extractionCode.isNotEmpty)
                            _codeRow('提取码', data.extractionCode),
                          if (data.archivePassword.isNotEmpty)
                            _codeRow('解压密码', data.archivePassword),
                          if (data.links.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 20),
                              child: Text('没有获取到可用的下载链接'),
                            )
                          else
                            for (final link in data.links) _linkCard(link),
                          const SizedBox(height: 4),
                          OutlinedButton.icon(
                            onPressed: resource.webUrl.isEmpty
                                ? null
                                : () => _open(resource.webUrl),
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 16,
                            ),
                            label: const Text('打开原资源页'),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
