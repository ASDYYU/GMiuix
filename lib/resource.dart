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

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

const String gmiuixUserAgent =
    'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36 GMiuix/2.0';

class ResourceItem {
  ResourceItem({required this.name, required this.url});

  final String name;
  final String url;

  factory ResourceItem.fromJson(dynamic raw) {
    if (raw is! Map) return ResourceItem(name: '', url: '');
    return ResourceItem(
      name: (raw['name'] ?? '').toString(),
      url: (raw['url'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {'name': name, 'url': url};
}

class ResourceGroup {
  ResourceGroup({
    required this.name,
    this.color = '',
    this.tags = const [],
    this.items = const [],
    this.error = '',
  });

  final String name;
  final String color;
  final List<String> tags;
  final List<ResourceItem> items;
  final String error;

  ResourceGroup copyWith({List<ResourceItem>? items, String? error}) {
    return ResourceGroup(
      name: name,
      color: color,
      tags: tags,
      items: items ?? this.items,
      error: error ?? this.error,
    );
  }
}

class ResourceSearchState {
  ResourceSearchState({
    this.query = '',
    this.loading = false,
    this.total = 0,
    this.completed = 0,
    this.done = false,
    this.error = '',
    this.groups = const [],
    this.cache = false,
  });

  final String query;
  final bool loading;
  final int total;
  final int completed;
  final bool done;
  final String error;
  final List<ResourceGroup> groups;
  final bool cache;

  int get itemCount => groups.fold(0, (sum, group) => sum + group.items.length);
}

class ResourceMeta {
  ResourceMeta({
    required this.kind,
    required this.kindLabel,
    required this.direct,
    required this.formats,
    required this.resolver,
  });

  final String kind;
  final String kindLabel;
  final bool direct;
  final List<String> formats;
  final String resolver;
}

class ResourceEntry {
  ResourceEntry({
    required this.url,
    required this.name,
    required this.kind,
    required this.kindLabel,
    required this.direct,
    required this.formats,
    required this.resolver,
  });

  final String url;
  final String name;
  final String kind;
  final String kindLabel;
  final bool direct;
  final List<String> formats;
  final String resolver;
}

class AlistInfo {
  AlistInfo({
    required this.host,
    required this.label,
    required this.api,
    required this.origin,
  });

  final String host;
  final String label;
  final String api;
  final String origin;
}

class ResolvedResource {
  ResolvedResource({
    this.directUrl = '',
    this.title = '',
    this.site = '',
    this.resolver = '',
    this.size = 0,
    this.readme = '',
    this.image = '',
  });

  final String directUrl;
  final String title;
  final String site;
  final String resolver;
  final int size;
  final String readme;
  final String image;
}

class ResourceDetail {
  ResourceDetail({
    required this.url,
    required this.site,
    required this.title,
    this.pageTitle = '',
    this.description = '',
    this.sizeText = '',
    this.size = 0,
    this.image = '',
    this.files = const [],
    this.source = '',
    this.resolver = '',
  });

  final String url;
  String site;
  String title;
  String pageTitle;
  String description;
  String sizeText;
  int size;
  String image;
  List<ResourceEntry> files;
  final String source;
  final String resolver;
}

const Map<String, String> resourceFormatLabels = {
  'krkr': 'KRKR',
  'windows': 'Windows',
  'android': 'Android',
  'psp': 'PSP',
  'psv': 'PSV',
  'switch': 'Switch',
  'ons': 'ONS',
  'tyrano': 'Tyrano',
  'artemis': 'Artemis',
  'rpgmaker': 'RPG Maker',
  'renpy': 'RenPy',
  'other': '其他',
};

const Map<String, String> resourceKindLabels = {
  'web': '网页',
  'direct': '直链',
  'magnet': '磁力',
  'baidu': '百度',
  'other': '其他',
};

String decodeResourceText(String value) {
  return value
      .replaceAllMapped(
        RegExp(r'&#x([0-9a-fA-F]+);'),
        (match) => String.fromCharCode(int.parse(match.group(1)!, radix: 16)),
      )
      .replaceAllMapped(
        RegExp(r'&#([0-9]+);'),
        (match) => String.fromCharCode(int.parse(match.group(1)!)),
      )
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&');
}

String htmlToPlainText(String value) {
  return decodeResourceText(value)
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(
        RegExp(
          r'</(?:p|div|li|h[1-6]|tr|section|article|blockquote)>',
          caseSensitive: false,
        ),
        '\n',
      )
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), ' ')
      .replaceAllMapped(RegExp(r'\[([^\]]+)\]\(([^)]+)\)'), (match) {
        return (match.group(1) ?? '') + ' (' + (match.group(2) ?? '') + ')';
      })
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .replaceAll(RegExp(r'\n\s*\n\s*\n+'), '\n\n')
      .replaceAll(RegExp(r'\n +'), '\n')
      .trim();
}

bool looksDirectPath(String path) {
  final lower = path.split('?').first.split('#').first.toLowerCase();
  return RegExp(
    r'\.(?:7z|zip|rar|tar|tgz|tbz2|gz|xz|bz2|zst|lz4|001|apk|exe|msi|iso|img|mdf|nrg|dmg|pkg|deb|rpm|nsp|xci|cia|3ds|vpk|rpa|rpy|rpyc|pdf|epub|mp4|mkv|m4v|flv|mov|avi)$',
  ).hasMatch(lower);
}

String shinnkuDirectUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return '';
  final host = uri.host.toLowerCase();
  if (!(host == 'shinnku.com' || host.endsWith('.shinnku.com'))) return '';
  if (!uri.path.startsWith('/files/')) return '';
  final query = uri.hasQuery ? '?' + uri.query : '';
  return 'https://zd.shinnku.top/file/' +
      uri.path.substring('/files/'.length) +
      query;
}

AlistInfo? alistPage(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return null;
  final host = uri.host.toLowerCase();
  if (host == 'www.nullcloud.top' || host == 'nullcloud.top') {
    return AlistInfo(
      host: 'unknown',
      label: '未知云盘',
      api: 'https://www.nullcloud.top/api/fs/get',
      origin: 'https://www.nullcloud.top',
    );
  }
  if (host == 'catcat.cloud' || host == 'www.catcat.cloud') {
    final prefix = host == 'www.catcat.cloud' ? 'www.' : '';
    return AlistInfo(
      host: 'catcat',
      label: '猫盘',
      api: 'https://' + prefix + 'catcat.cloud/api/fs/get',
      origin: 'https://' + prefix + 'catcat.cloud',
    );
  }
  return null;
}

String resourceResolver(String url) {
  if (shinnkuDirectUrl(url).isNotEmpty) return 'shinnku';
  if (alistPage(url) != null) return 'alist';
  return '';
}

bool _hostMatches(String host, String domain) {
  return host == domain || host.endsWith('.' + domain);
}

String netdiskKind(String host) {
  final lower = host.toLowerCase();
  if (_hostMatches(lower, 'pan.baidu.com') ||
      _hostMatches(lower, 'yun.baidu.com')) {
    return 'baidu';
  }
  const domains = [
    'pan.quark.cn',
    'quark.cn',
    'pan.xunlei.com',
    'xunlei.com',
    'drive.uc.cn',
    '115.com',
    '115cdn.com',
    'cloud.189.cn',
    'caiyun.139.com',
    'weiyun.com',
    'ctfile.com',
    'jianguoyun.com',
    'cowtransfer.com',
    'wetransfer.com',
    'dropbox.com',
    'gofile.io',
    'lanzou.com',
    'lanzn.com',
    'lanzoui.com',
    'lanzoux.com',
    '1drv.ms',
    'onedrive.live.com',
    'drive.google.com',
    'docs.google.com',
    'terabox.com',
    '4funbox.com',
    '123pan.com',
    '123684.com',
    '123865.com',
    'aliyundrive.com',
    'alipan.com',
    'mega.nz',
    'mediafire.com',
    'pikpak.com',
    'mypikpak.com',
  ];
  for (final domain in domains) {
    if (_hostMatches(lower, domain)) return 'other';
  }
  return '';
}

List<String> detectResourceFormats(String name, String url, String group) {
  final uri = Uri.tryParse(url);
  final path = uri == null ? url : Uri.decodeComponent(uri.path);
  final text = (name + ' ' + path).toLowerCase();
  final found = <String>[];
  void add(String key, RegExp re) {
    if (re.hasMatch(text) && !found.contains(key)) found.add(key);
  }

  add('krkr', RegExp(r'krkr|kirikiroid|kirikiri|吉里吉里|(^|[^a-z])kr([^a-z]|$)'));
  add(
    'windows',
    RegExp(
      r'windows|win10|win11|win7|win8|(^|[^a-z])win([^a-z]|$)|(^|[^a-z])pc([^a-z]|$)|电脑|\.exe|\.msi',
    ),
  );
  add('android', RegExp(r'android|安卓|\.apk'));
  add('psp', RegExp(r'ppsspp|(^|[^a-z])psp([^a-z]|$)'));
  add('psv', RegExp(r'psvita|(^|[^a-z])psv([^a-z]|$)|vita3k|\.vpk'));
  add(
    'switch',
    RegExp(
      r'(^|[^a-z])switch([^a-z]|$)|switch版|yuzu模拟器|yuzu模拟|ryujinx模拟|\.nsp|\.xci',
    ),
  );
  add('ons', RegExp(r'(^|[^a-z])ons([^a-z]|$)|onscripter|onスクリプト'));
  add('tyrano', RegExp(r'tyrano'));
  add('artemis', RegExp(r'artemis'));
  add(
    'rpgmaker',
    RegExp(
      r'rpg\s*maker|rpgmaker|(^|[^a-z])rpg\s*m[vz]([^a-z]|$)|\.rpgmvp|www/data',
    ),
  );
  add('renpy', RegExp(r"ren'?py|\.rpa|\.rpyc?"));
  if (found.isEmpty && group.contains('PC')) found.add('windows');
  return found.isEmpty ? ['other'] : found;
}

ResourceMeta resourceMeta({
  required String name,
  required String url,
  String group = '',
}) {
  final uri = Uri.tryParse(url);
  final path = uri == null ? url : Uri.decodeComponent(uri.path);
  final formats = detectResourceFormats(name, url, group);
  if (url.toLowerCase().startsWith('magnet:')) {
    return ResourceMeta(
      kind: 'magnet',
      kindLabel: '磁力',
      direct: false,
      formats: formats,
      resolver: '',
    );
  }
  final host = uri == null ? '' : uri.host.toLowerCase();
  final disk = netdiskKind(host);
  if (disk.isNotEmpty) {
    return ResourceMeta(
      kind: disk,
      kindLabel: disk == 'baidu' ? '百度' : '其他',
      direct: false,
      formats: formats,
      resolver: '',
    );
  }
  final resolver = resourceResolver(url);
  if (resolver.isNotEmpty || looksDirectPath(path)) {
    return ResourceMeta(
      kind: 'direct',
      kindLabel: '直链',
      direct: true,
      formats: formats,
      resolver: resolver,
    );
  }
  return ResourceMeta(
    kind: 'web',
    kindLabel: '网页',
    direct: false,
    formats: formats,
    resolver: '',
  );
}

ResourceEntry resourceFileEntry(String url, String name) {
  final meta = resourceMeta(name: name, url: url);
  return ResourceEntry(
    url: url,
    name: name.isEmpty ? meta.kindLabel : name,
    kind: meta.kind,
    kindLabel: meta.kindLabel,
    direct: meta.direct,
    formats: meta.formats,
    resolver: meta.resolver,
  );
}

String downloadName({required String name, required String url}) {
  var result = '';
  final uri = Uri.tryParse(url);
  if (uri != null && uri.pathSegments.isNotEmpty) {
    result = Uri.decodeComponent(uri.pathSegments.last);
  }
  final extPattern = RegExp(r'\.[A-Za-z0-9]{1,8}$');
  if (result.isEmpty || !extPattern.hasMatch(result)) {
    result = name.isNotEmpty ? name : result;
  }
  if (result.isEmpty) result = 'resource';
  result = result.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_');
  result = result.replaceFirst(RegExp(r'^\.+'), '').trim();
  if (result.isEmpty) result = 'resource';
  if (result.length > 120) {
    final match = extPattern.firstMatch(result);
    final ext = match?.group(0) ?? '';
    result = result.substring(0, 120 - ext.length) + ext;
  }
  return result;
}

String metaContent(String html, List<String> names) {
  final found = <String, String>{};
  final tags = RegExp(r'<meta\b[^>]*>', caseSensitive: false).allMatches(html);
  for (final match in tags) {
    final tag = match.group(0) ?? '';
    final keyMatch = RegExp(
      r'\b(?:name|property)\s*=\s*["\x27]([^"\x27]+)["\x27]',
      caseSensitive: false,
    ).firstMatch(tag);
    final contentMatch = RegExp(
      r'\bcontent\s*=\s*["\x27]([^"\x27]*)["\x27]',
      caseSensitive: false,
    ).firstMatch(tag);
    if (keyMatch != null && contentMatch != null) {
      found[keyMatch.group(1)!.toLowerCase()] = decodeResourceText(
        contentMatch.group(1)!,
      );
    }
  }
  for (final name in names) {
    final value = found[name.toLowerCase()];
    if (value != null && value.trim().isNotEmpty) return value.trim();
  }
  return '';
}

String pageTitle(String html) {
  final match = RegExp(
    r'<title[^>]*>([\s\S]*?)</title>',
    caseSensitive: false,
  ).firstMatch(html);
  if (match == null) return '';
  return htmlToPlainText(match.group(1) ?? '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String pageBodyText(String html) {
  var source = html
      .replaceAll(
        RegExp(r'<script\b[\s\S]*?</script>', caseSensitive: false),
        ' ',
      )
      .replaceAll(
        RegExp(r'<style\b[\s\S]*?</style>', caseSensitive: false),
        ' ',
      )
      .replaceAll(
        RegExp(r'<noscript\b[\s\S]*?</noscript>', caseSensitive: false),
        ' ',
      )
      .replaceAll(RegExp(r'<svg\b[\s\S]*?</svg>', caseSensitive: false), ' ');
  final patterns = [
    RegExp(r'<article\b[^>]*>([\s\S]*?)</article>', caseSensitive: false),
    RegExp(r'<main\b[^>]*>([\s\S]*?)</main>', caseSensitive: false),
    RegExp(
      r'''<div\b[^>]*(?:class|id)=["'][^"']*(?:markdown|article|post-content|entry-content|content-body|detail-content|game-content|description|summary|intro)[^"']*["'][^>]*>([\s\S]*?)</div>''',
      caseSensitive: false,
    ),
  ];
  var best = '';
  for (final pattern in patterns) {
    for (final match in pattern.allMatches(source)) {
      final text = htmlToPlainText(match.group(1) ?? '');
      if (text.length > best.length) best = text;
    }
  }
  if (best.length < 40) {
    final body = RegExp(
      r'<body\b[^>]*>([\s\S]*?)</body>',
      caseSensitive: false,
    ).firstMatch(source);
    best = htmlToPlainText(body?.group(1) ?? source);
  }
  if (best.length > 4000) best = best.substring(0, 4000);
  return best.trim();
}

String fileNameFromUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.pathSegments.isEmpty) return '';
  return Uri.decodeComponent(uri.pathSegments.last);
}

String? _attr(String tag, String name) {
  final match = RegExp(
    '\\b' + name + r'\s*=\s*["\x27]([^"\x27]*)["\x27]',
    caseSensitive: false,
  ).firstMatch(tag);
  return match?.group(1);
}

List<ResourceEntry> extractResourceLinks(String html, String baseUrl) {
  final out = <ResourceEntry>[];
  final seen = <String>{};
  void add(String url, String name) {
    if (url.isEmpty || seen.contains(url)) return;
    seen.add(url);
    out.add(resourceFileEntry(url, name));
  }

  final anchors = RegExp(
    r'<a\b([^>]*)>([\s\S]*?)</a>',
    caseSensitive: false,
  ).allMatches(html);
  for (final match in anchors) {
    final attrs = match.group(1) ?? '';
    final href = decodeResourceText(_attr(attrs, 'href') ?? '').trim();
    if (href.isEmpty ||
        RegExp(
          r'^(?:javascript:|#|mailto:|tel:)',
          caseSensitive: false,
        ).hasMatch(href)) {
      continue;
    }
    final absolute = Uri.tryParse(baseUrl)?.resolve(href);
    if (absolute == null) continue;
    final url = absolute.toString();
    if (!url.toLowerCase().startsWith('http://') &&
        !url.toLowerCase().startsWith('https://')) {
      continue;
    }
    final label = htmlToPlainText(match.group(2) ?? '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final meta = resourceMeta(name: label, url: url);
    if (meta.kind == 'web') continue;
    if (meta.kind == 'direct' &&
        meta.resolver.isEmpty &&
        !RegExp(
          r'下载|直链|直接|本体|游戏|资源|点击|立即|获取|保存|download|\.(?:7z|zip|rar|apk|exe|iso|tar|gz)',
          caseSensitive: false,
        ).hasMatch(label)) {
      continue;
    }
    add(url, label.isEmpty ? meta.kindLabel : label);
  }
  final magnetRe = RegExp("magnet:\\?[^\\s\"'<>]+", caseSensitive: false);
  for (final match in magnetRe.allMatches(html)) {
    add(match.group(0)!, '磁力链接');
  }
  return out;
}

String _resolveImage(String baseUrl, String image) {
  if (image.isEmpty) return '';
  final resolved = Uri.tryParse(baseUrl)?.resolve(image);
  if (resolved == null) return '';
  return safeImageUrl(resolved.toString());
}

ResourceDetail parseResourcePage(
  String html,
  String baseUrl, {
  String name = '',
}) {
  final files = extractResourceLinks(html, baseUrl);
  final text = pageBodyText(html);
  final direct = shinnkuDirectUrl(baseUrl);
  String description;
  String sizeText = '';
  if (direct.isNotEmpty) {
    final path =
        RegExp(r'路径\s*[:：]\s*([^\n]+)').firstMatch(text)?.group(1)?.trim() ??
        '';
    final size =
        RegExp(r'大小\s*[:：]\s*([^\n]+)').firstMatch(text)?.group(1)?.trim() ??
        '';
    final lines = <String>[];
    if (name.isNotEmpty) {
      lines.add('文件：' + name);
    } else if (fileNameFromUrl(baseUrl).isNotEmpty) {
      lines.add('文件：' + fileNameFromUrl(baseUrl));
    }
    if (path.isNotEmpty) lines.add('路径：' + path);
    if (size.isNotEmpty) lines.add('大小：' + size);
    lines.add('来源：真红小站');
    description = lines.join('\n');
    sizeText = size;
  } else {
    final desc = metaContent(html, [
      'description',
      'og:description',
      'twitter:description',
    ]);
    description = htmlToPlainText(desc);
    if (description.isEmpty) {
      description = text.length > 1600 ? text.substring(0, 1600) : text;
    }
  }
  final rawImage = metaContent(html, ['og:image', 'twitter:image', 'image']);
  return ResourceDetail(
    url: baseUrl,
    site: Uri.tryParse(baseUrl)?.host.replaceFirst(RegExp(r'^www\.'), '') ?? '',
    title: name.isNotEmpty ? name : fileNameFromUrl(baseUrl),
    pageTitle: pageTitle(html),
    description: description,
    sizeText: sizeText,
    image: _resolveImage(baseUrl, rawImage),
    files: files,
    resolver: direct.isNotEmpty ? 'shinnku' : '',
  );
}

Future<ResolvedResource> resolveResource(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return ResolvedResource();
  final resolver = resourceResolver(url);
  if (resolver == 'shinnku') {
    return ResolvedResource(
      directUrl: shinnkuDirectUrl(url),
      title: fileNameFromUrl(url),
      site: '真红小站',
      resolver: resolver,
    );
  }
  if (resolver == 'alist') {
    final info = alistPage(url)!;
    final client = http.Client();
    try {
      final response = await client
          .post(
            Uri.parse(info.api),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Referer': info.origin + '/',
              'User-Agent': gmiuixUserAgent,
            },
            body: jsonEncode({
              'path': Uri.decodeComponent(uri.path),
              'password': '',
            }),
          )
          .timeout(const Duration(seconds: 25));
      final decoded = jsonDecode(response.body);
      final map = decoded is Map ? decoded : <String, dynamic>{};
      final data = map['data'] is Map ? map['data'] as Map : map;
      final code = map['code'];
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          (code != null && int.tryParse(code.toString()) != 200) ||
          data.isEmpty) {
        return ResolvedResource();
      }
      var direct = (data['raw_url'] ?? data['url'] ?? '').toString();
      if (direct.isNotEmpty) {
        final resolved = Uri.tryParse(info.origin)?.resolve(direct);
        direct = resolved?.toString() ?? '';
      }
      final thumb = (data['thumb'] ?? '').toString();
      final image = thumb.isEmpty ? '' : _resolveImage(info.origin, thumb);
      return ResolvedResource(
        directUrl: direct,
        title: (data['name'] ?? fileNameFromUrl(url)).toString(),
        site: info.label,
        resolver: resolver,
        size: int.tryParse((data['size'] ?? 0).toString()) ?? 0,
        readme: (data['readme'] ?? data['description'] ?? '').toString(),
        image: image,
      );
    } catch (_) {
      return ResolvedResource();
    } finally {
      client.close();
    }
  }
  return ResolvedResource();
}

Future<ResourceDetail> fetchResourceDetail(
  String url, {
  String name = '',
  String group = '',
  String image = '',
}) async {
  final meta = resourceMeta(name: name, url: url, group: group);
  final resolver = resourceResolver(url);
  final host =
      Uri.tryParse(url)?.host.replaceFirst(RegExp(r'^www\.'), '') ?? '';
  final detail = ResourceDetail(
    url: url,
    site: host,
    title: name.isNotEmpty ? name : fileNameFromUrl(url),
    source: group,
    image: safeImageUrl(image),
    resolver: resolver,
    files: <ResourceEntry>[],
  );
  void addEntry(ResourceEntry entry) {
    if (entry.url.isEmpty) return;
    if (!detail.files.any((item) => item.url == entry.url)) {
      detail.files.add(entry);
    }
  }

  if (meta.kind == 'magnet') {
    addEntry(resourceFileEntry(url, detail.title));
    detail.description = '原站提供的磁力链接，复制后用支持 BT 的下载工具打开。';
    return detail;
  }
  if (meta.kind == 'baidu' || meta.kind == 'other') {
    addEntry(resourceFileEntry(url, detail.title));
    detail.description = '原站给出的' + meta.kindLabel + '链接，打开后按网盘页面提示保存。';
    return detail;
  }
  if (meta.kind == 'direct' && resolver.isEmpty) {
    addEntry(resourceFileEntry(url, detail.title));
    detail.description =
        '原站提供的直连文件' +
        (detail.title.isEmpty ? '' : '：' + detail.title) +
        '。原站没有提供文字介绍，可直接下载或打开原页面确认。';
    return detail;
  }
  if (resolver == 'shinnku') {
    try {
      final response = await http
          .get(
            Uri.parse(url),
            headers: {
              'Accept': 'text/html,application/xhtml+xml',
              'User-Agent': gmiuixUserAgent,
            },
          )
          .timeout(const Duration(seconds: 25));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        detail.description = '原站页面读取失败，仍可从下面的直连地址下载。';
      } else {
        final parsed = parseResourcePage(
          response.body,
          url,
          name: detail.title,
        );
        detail.pageTitle = parsed.pageTitle;
        detail.description = parsed.description;
        detail.sizeText = parsed.sizeText;
        if (parsed.image.isNotEmpty) detail.image = parsed.image;
        for (final entry in parsed.files) {
          addEntry(entry);
        }
      }
    } catch (_) {
      detail.description = '原站页面读取失败，仍可从下面的直连地址下载。';
    }
    final directUrl = shinnkuDirectUrl(url);
    if (directUrl.isNotEmpty)
      addEntry(resourceFileEntry(directUrl, detail.title));
    return detail;
  }
  if (resolver == 'alist') {
    try {
      final info = await resolveResource(url);
      if (detail.title.isEmpty) detail.title = info.title;
      detail.pageTitle = info.title;
      detail.description = htmlToPlainText(info.readme);
      detail.size = info.size;
      detail.site = info.site.isNotEmpty ? info.site : host;
      if (info.image.isNotEmpty) detail.image = info.image;
      if (info.directUrl.isNotEmpty) {
        addEntry(resourceFileEntry(info.directUrl, detail.title));
      }
    } catch (error) {
      detail.description = '读取原站信息失败：' + error.toString();
    }
    if (detail.description.isEmpty) {
      detail.description = '原站没有提供文字介绍，可直接尝试下载或打开原页面确认。';
    }
    return detail;
  }
  try {
    final response = await http
        .get(
          Uri.parse(url),
          headers: {
            'Accept': 'text/html,application/xhtml+xml',
            'User-Agent': gmiuixUserAgent,
          },
        )
        .timeout(const Duration(seconds: 25));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      detail.description = '读取原站介绍失败：HTTP ' + response.statusCode.toString();
    } else {
      final parsed = parseResourcePage(response.body, url, name: detail.title);
      detail.pageTitle = parsed.pageTitle;
      detail.description = parsed.description;
      detail.sizeText = parsed.sizeText;
      if (parsed.image.isNotEmpty) detail.image = parsed.image;
      for (final entry in parsed.files) {
        addEntry(entry);
      }
    }
  } catch (error) {
    detail.description = '读取原站介绍失败：' + error.toString();
  }
  if (detail.description.isEmpty) {
    detail.description = '原站没有提供文字介绍，可打开原页面查看或下载。';
  }
  return detail;
}
