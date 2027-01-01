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
import 'services.dart';
import 'settings_page.dart';
import 'store.dart';
import 'widgets.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.onSearchTap});

  final VoidCallback onSearchTap;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final PageController pageController = PageController(viewportFraction: 0.9);
  List<Work> works = [];
  bool loading = true;
  String error = '';
  Timer? timer;
  int pageIndex = 0;
  late String _contentRating;

  @override
  void initState() {
    super.initState();
    _contentRating = Store.instance.contentRating;
    Store.instance.addListener(_onStoreChanged);
    _load();
    timer = Timer.periodic(const Duration(seconds: 5), (_) {
      final banners = _banners();
      if (!mounted || !pageController.hasClients || banners.length < 2) return;
      final next = (pageIndex + 1) % banners.length;
      pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _onStoreChanged() {
    final next = Store.instance.contentRating;
    if (next == _contentRating) return;
    _contentRating = next;
    if (mounted) _load(force: true);
  }

  @override
  void dispose() {
    Store.instance.removeListener(_onStoreChanged);
    timer?.cancel();
    pageController.dispose();
    super.dispose();
  }

  Future<void> _load({bool force = false}) async {
    final store = Store.instance;
    if (!force && store.homeWorks != null) {
      if (mounted) {
        setState(() {
          works = store.homeWorks!;
          loading = false;
        });
      }
      return;
    }
    if (mounted) {
      setState(() {
        loading = true;
        error = '';
      });
    }
    try {
      final result = await api.nextmoeList(
        limit: 30,
        includeNsfw: Store.instance.contentRating != 'sfw',
      );
      store.homeWorks = result;
      store.homeAt = DateTime.now();
      if (!mounted) return;
      setState(() {
        works = result;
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

  List<Work> _banners() {
    final visible = works
        .where(Store.instance.shows)
        .where((work) => work.banner.isNotEmpty)
        .toList();
    if (visible.isEmpty) {
      return works.where(Store.instance.shows).take(5).toList();
    }
    return visible.take(5).toList();
  }

  Future<void> _openWork(Work work) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => DetailPage(work: work)));
  }

  Future<void> _openSettings() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const SettingsPage()));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.instance,
      builder: (context, _) {
        final banners = _banners();
        final visible = Store.instance.filterWorks(works);
        return SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: () => _load(force: true),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _header(context)),
                if (banners.isNotEmpty && !loading) ...[
                  SliverToBoxAdapter(child: _banner(context, banners)),
                ],
                if (loading)
                  _skeletonGrid()
                else if (error.isNotEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: ErrorView(message: error, onRetry: _load),
                  )
                else if (visible.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyView(
                      icon: Icons.inbox_outlined,
                      title: '暂时没有作品',
                      subtitle: '可以下拉刷新，或者到搜索页搜搜看',
                    ),
                  )
                else ...[
                  SliverToBoxAdapter(
                    child: SectionHeader(
                      title: '最近收录',
                      trailing: Text(
                        visible.length.toString() + ' 部',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    ),
                  ),
                  _grid(visible),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 26)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Scaffold.of(context).openDrawer(),
            tooltip: '菜单',
            icon: const Icon(Icons.menu_rounded),
          ),
          Expanded(
            child: GestureDetector(
              onTap: widget.onSearchTap,
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.55),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '搜作品、会社或资源',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: _openSettings,
            tooltip: '设置',
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
    );
  }

  Widget _banner(BuildContext context, List<Work> banners) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 176,
      child: PageView.builder(
        controller: pageController,
        itemCount: banners.length,
        onPageChanged: (index) => setState(() => pageIndex = index),
        itemBuilder: (context, index) {
          final work = banners[index];
          final image = work.banner.isNotEmpty ? work.banner : work.imageUrl;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: GestureDetector(
              onTap: () => _openWork(work),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CoverImage(url: image),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.02),
                            Colors.black.withValues(alpha: 0.72),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 14,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (work.company.isNotEmpty)
                            Text(
                              work.company,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.82),
                              ),
                            ),
                          const SizedBox(height: 3),
                          Text(
                            work.bestTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (banners.length > 1)
                      Positioned(
                        right: 14,
                        top: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.38),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            (index + 1).toString() +
                                '/' +
                                banners.length.toString(),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _grid(List<Work> visible) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 10,
          mainAxisSpacing: 18,
          childAspectRatio: workGridAspectRatio(
            context,
            coverAspect: Store.instance.coverAspect,
          ),
        ),
        delegate: SliverChildBuilderDelegate((context, index) {
          final work = visible[index];
          return WorkCard(work: work, onTap: () => _openWork(work));
        }, childCount: visible.length),
      ),
    );
  }

  Widget _skeletonGrid() {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 10,
          mainAxisSpacing: 18,
          childAspectRatio: workGridAspectRatio(
            context,
            coverAspect: Store.instance.coverAspect,
          ),
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) => const SkeletonCard(),
          childCount: 9,
        ),
      ),
    );
  }
}
