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
import 'store.dart';
import 'widgets.dart';

class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key, required this.onSearchTap});

  final VoidCallback onSearchTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.instance,
      builder: (context, _) {
        final allFavorites = Store.instance.favorites;
        final favorites = Store.instance.filterWorks(allFavorites);
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        return SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '收藏',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      favorites.length.toString() + ' 部',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: favorites.isEmpty
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          EmptyView(
                            icon: Icons.favorite_border_rounded,
                            title: allFavorites.isEmpty ? '还没有收藏' : '当前分级下没有收藏',
                            subtitle: allFavorites.isEmpty
                                ? '在作品详情页点收藏，就会出现在这里'
                                : '去显示设置切换内容分级，或收藏其他作品',
                          ),
                          FilledButton.tonal(
                            onPressed: onSearchTap,
                            child: const Text('去搜索'),
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
                        itemCount: favorites.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final work = favorites[index];
                          return _FavoriteTile(work: work);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FavoriteTile extends StatelessWidget {
  const _FavoriteTile({required this.work});

  final Work work;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final aspect = Store.instance.coverAspect;
    final thumbWidth = aspect > 1 ? 112.0 : 68.0;
    final thumbHeight = thumbWidth / aspect;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => DetailPage(work: work))),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Container(
                  width: thumbWidth,
                  height: thumbHeight,
                  color: scheme.surfaceContainerHighest,
                  child: CoverImage(url: work.imageUrl, fit: BoxFit.contain),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      work.bestTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    if (work.titleOrig.isNotEmpty &&
                        work.titleOrig != work.bestTitle) ...[
                      const SizedBox(height: 4),
                      Text(
                        work.titleOrig,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (work.ratingText.isNotEmpty)
                          Text(
                            work.ratingText,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: const Color(0xFFD88A2C),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        if (work.company.isNotEmpty)
                          Text(
                            work.company,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () async {
                  await Store.instance.toggleFavorite(work);
                },
                tooltip: '取消收藏',
                icon: const Icon(
                  Icons.favorite_rounded,
                  color: Color(0xFFE5484D),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
