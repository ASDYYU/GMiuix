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

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'native.dart';
import 'resource.dart';
import 'widgets.dart';

class ResourcePage extends StatefulWidget {
  const ResourcePage({
    super.key,
    required this.url,
    this.name = '',
    this.group = '',
    this.image = '',
    this.onOpenWork,
  });

  final String url;
  final String name;
  final String group;
  final String image;
  final void Function(String title)? onOpenWork;

  @override
  State<ResourcePage> createState() => _ResourcePageState();
}

class _ResourcePageState extends State<ResourcePage> {
  ResourceDetail? detail;
  bool loading = true;
  String error = '';
  String? busyUrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = '';
    });
    try {
      final result = await fetchResourceDetail(
        widget.url,
        name: widget.name,
        group: widget.group,
        image: widget.image,
      );
      if (!mounted) return;
      setState(() {
        detail = result;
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

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openExternal(String url) async {
    final ok = await NativeBridge.openExternal(url);
    if (!ok) _snack('没有可以打开这个链接的应用');
  }

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    _snack(label + '已复制');
  }

  Future<void> _download(ResourceEntry entry) async {
    if (busyUrl != null) return;
    setState(() => busyUrl = entry.url);
    try {
      final checked = await preflightDownload(entry.url);
      if (!mounted) return;
      if (!checked.ok) {
        setState(() => busyUrl = null);
        await _offerFallback(checked.message);
        return;
      }
      final name = downloadName(
        name: detail?.title ?? widget.name,
        url: entry.url,
      );
      final result = await NativeBridge.download(checked.url, name);
      if (!mounted) return;
      if (result['ok'] == true) {
        _snack('已交给系统下载，保存到 Download/GMiuix');
      } else {
        setState(() => busyUrl = null);
        await _offerFallback((result['message'] ?? '下载器启动失败').toString());
        return;
      }
    } catch (err) {
      if (!mounted) return;
      await _offerFallback('检查直链失败：' + err.toString());
    }
    if (mounted) setState(() => busyUrl = null);
  }

  Future<void> _offerFallback(String message) async {
    if (!mounted) return;
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('直链不可用'),
        content: Text(message + '\n\n可以打开原网页手动下载。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('先不下载'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('打开原网页'),
          ),
        ],
      ),
    );
    if (open == true) await _openExternal(widget.url);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('资源详情'),
        actions: [
          IconButton(
            onPressed: () => _openExternal(widget.url),
            tooltip: '打开原网页',
            icon: const Icon(Icons.open_in_new_rounded),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error.isNotEmpty
          ? ErrorView(message: error, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
                children: [
                  _buildHero(context),
                  const SizedBox(height: 18),
                  _buildSummary(context),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '下载方式',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        detail?.files.length.toString() ?? '0',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (detail == null || detail!.files.isEmpty)
                    _emptyFiles(context)
                  else
                    for (final entry in detail!.files)
                      _entryCard(context, entry),
                  const SizedBox(height: 14),
                  _sourceCard(context),
                ],
              ),
            ),
    );
  }

  Widget _buildHero(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final image = (detail?.image.isNotEmpty ?? false)
        ? detail!.image
        : widget.image;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: image.isEmpty
            ? Container(
                color: scheme.surfaceContainerHighest,
                alignment: Alignment.center,
                child: Icon(
                  Icons.inventory_2_outlined,
                  size: 46,
                  color: scheme.outline,
                ),
              )
            : CoverImage(url: image),
      ),
    );
  }

  Widget _buildSummary(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final data = detail;
    if (data == null) return const SizedBox.shrink();
    final meta = resourceMeta(
      name: data.title,
      url: data.url,
      group: data.source,
    );
    final sizeLabel = data.size > 0
        ? _fmtSize(data.size)
        : (data.sizeText.isNotEmpty ? data.sizeText : '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          data.title.isEmpty ? '资源' : data.title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.25,
          ),
        ),
        if (data.pageTitle.isNotEmpty && data.pageTitle != data.title) ...[
          const SizedBox(height: 5),
          Text(
            data.pageTitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
        if (widget.onOpenWork != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () {
              final title = data.pageTitle.trim().isNotEmpty
                  ? data.pageTitle.trim()
                  : data.title.trim();
              if (title.isNotEmpty) widget.onOpenWork!(title);
            },
            icon: const Icon(Icons.hub_outlined, size: 17),
            label: const Text('查看聚合作品详情'),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ResourceBadge(label: meta.kindLabel, kind: meta.kind),
            if (data.site.isNotEmpty)
              _metaChip(context, Icons.public_rounded, data.site),
            if (sizeLabel.isNotEmpty)
              _metaChip(context, Icons.sd_storage_outlined, sizeLabel),
            if (data.source.isNotEmpty)
              _metaChip(context, Icons.hub_outlined, data.source),
          ],
        ),
        if (data.description.isNotEmpty) ...[
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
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
                Text(
                  '原站介绍与提示',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  data.description,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    height: 1.6,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _metaChip(BuildContext context, IconData icon, String text) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: scheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            text,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyFiles(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Text(
        '没有自动识别到下载方式，可以直接打开原网页查看。',
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _entryCard(BuildContext context, ResourceEntry entry) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final meta = resourceMeta(
      name: entry.name,
      url: entry.url,
      group: detail?.source ?? '',
    );
    final formats = entry.formats.toSet().toList();
    final busy = busyUrl == entry.url;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ResourceBadge(label: meta.kindLabel, kind: meta.kind),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  entry.name.isEmpty ? meta.kindLabel : entry.name,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (formats.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: formats
                  .map((format) => FormatChip(format: format))
                  .toList(),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (meta.kind == 'direct')
                FilledButton.icon(
                  onPressed: busy ? null : () => _download(entry),
                  icon: busy
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download_rounded, size: 17),
                  label: const Text('下载'),
                )
              else if (meta.kind == 'magnet') ...[
                FilledButton.icon(
                  onPressed: () => _copy(entry.url, '磁力链接'),
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: const Text('复制磁力'),
                ),
                OutlinedButton(
                  onPressed: () => _openExternal(entry.url),
                  child: const Text('用其他应用打开'),
                ),
              ] else ...[
                FilledButton.icon(
                  onPressed: () => _openExternal(entry.url),
                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                  label: Text(
                    meta.kind == 'web' ? '打开网页' : '打开' + meta.kindLabel,
                  ),
                ),
                OutlinedButton(
                  onPressed: () => _copy(entry.url, '链接'),
                  child: const Text('复制链接'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _sourceCard(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(Icons.link_rounded, color: scheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '原网页',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _openExternal(widget.url),
            child: const Text('打开'),
          ),
        ],
      ),
    );
  }
}

String _fmtSize(int bytes) {
  if (bytes <= 0) return '';
  if (bytes >= 1024 * 1024 * 1024) {
    return (bytes / (1024 * 1024 * 1024)).toStringAsFixed(2) + ' GB';
  }
  if (bytes >= 1024 * 1024) {
    return (bytes / (1024 * 1024)).toStringAsFixed(1) + ' MB';
  }
  if (bytes >= 1024) {
    return (bytes / 1024).toStringAsFixed(1) + ' KB';
  }
  return bytes.toString() + ' B';
}
