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

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<Map<String, dynamic>> _maps(dynamic value) => value is List
    ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];

int _int(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse((value ?? '').toString().trim()) ?? 0;
}

double? _double(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse((value ?? '').toString().trim());
}

String _text(dynamic value) {
  if (value == null) return '';
  if (value is String) return value.trim();
  if (value is Map) {
    for (final key in const ['value', 'text', 'name']) {
      final candidate = value[key];
      if (candidate is String && candidate.trim().isNotEmpty) {
        return candidate.trim();
      }
    }
    return '';
  }
  return value.toString().trim();
}

String kungalPlainText(String value) {
  var text = value;
  text = text.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
  text = text.replaceAll(RegExp(r'<[^>]+>'), ' ');
  text = text.replaceAllMapped(RegExp(r'!\[[^\]]*\]\([^)]*\)'), (_) => '');
  text = text.replaceAllMapped(
    RegExp(r'\[([^\]]+)\]\(([^)]+)\)'),
    (m) => m.group(1) ?? '',
  );
  text = text.replaceAll(RegExp(r'^\s{0,3}#{1,6}\s*', multiLine: true), '');
  text = text.replaceAll(RegExp(r'^\s*[-*+]\s+', multiLine: true), '· ');
  text = text.replaceAll(RegExp(r'^\s*>\s?', multiLine: true), '');
  text = text.replaceAll('**', '').replaceAll('__', '').replaceAll('`', '');
  text = text.replaceAll('&nbsp;', ' ');
  text = text.replaceAll('&#x20;', ' ');
  text = text.replaceAll('&#x27;', "'");
  text = text.replaceAll('&quot;', '"');
  text = text.replaceAll('&lt;', '<').replaceAll('&gt;', '>');
  text = text.replaceAll('&amp;', '&');
  text = text.replaceAll(RegExp(r'\\[ \t]*$', multiLine: true), '');
  text = text.replaceAll(RegExp(r'[ \t]+'), ' ');
  text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return text.trim();
}

String kungalDocumentText(dynamic node) {
  if (node == null) return '';
  if (node is String) return node;
  if (node is List) {
    return node.map(kungalDocumentText).where((e) => e.isNotEmpty).join();
  }
  if (node is Map) {
    final object = (node['object'] ?? '').toString();
    if (object == 'text')
      return (node['value'] ?? node['text'] ?? '').toString();
    final children = node['children'];
    final inner = children is List
        ? children.map(kungalDocumentText).join()
        : '';
    if (object == 'paragraph' || object == 'heading' || object == 'listItem') {
      return inner.isEmpty ? '' : '$inner\n';
    }
    if (object == 'codeBlock') return inner.isEmpty ? '' : '$inner\n';
    return inner;
  }
  return '';
}

const Map<String, String> kungalRatingSites = {
  'nextmoe': 'Galgame',
  'vndb': 'VNDB',
  'bangumi': 'Bangumi',
  'dlsite': 'DLsite',
  'erogamescape': '批评空间',
  'steam': 'Steam',
  'egs': '批评空间',
};

String ratingSiteLabel(String site) {
  final key = site.trim().toLowerCase();
  return kungalRatingSites[key] ?? (site.trim().isEmpty ? '其他' : site.trim());
}

double ratingScale(String site) {
  final key = site.trim().toLowerCase();
  if (key == 'dlsite') return 5;
  if (key == 'erogamescape' || key == 'egs') return 100;
  return 10;
}

String ratingValueText(ExternalRating rating) {
  final scale = ratingScale(rating.site);
  if (scale == 5) return rating.value.toStringAsFixed(2) + '/5';
  if (scale == 100) return rating.value.toStringAsFixed(0) + '/100';
  if (rating.value == rating.value.roundToDouble()) {
    return rating.value.toStringAsFixed(1) + '/10';
  }
  return rating.value.toStringAsFixed(2) + '/10';
}

String formatPlaytime(int minutes) {
  if (minutes <= 0) return '';
  final hours = minutes ~/ 60;
  final mins = minutes % 60;
  if (hours > 0 && mins > 0) return '$hours小时$mins分钟';
  if (hours > 0) return '$hours小时';
  return '$mins分钟';
}

class ExternalRating {
  const ExternalRating({
    required this.site,
    required this.value,
    this.voteCount = 0,
    this.rank,
  });

  final String site;
  final double value;
  final int voteCount;
  final int? rank;

  String get label => ratingSiteLabel(site);

  factory ExternalRating.fromJson(dynamic raw) {
    final map = _map(raw);
    final site = _text(map['source'] ?? map['site'] ?? map['name']);
    return ExternalRating(
      site: site,
      value:
          _double(
            map['rating_value'] ??
                map['score'] ??
                map['rating'] ??
                map['value'],
          ) ??
          0,
      voteCount: _int(
        map['vote_count'] ??
            map['voteCount'] ??
            map['count'] ??
            map['rating_count'],
      ),
      rank: _int(map['source_rank'] ?? map['rank']) == 0
          ? null
          : _int(map['source_rank'] ?? map['rank']),
    );
  }

  Map<String, dynamic> toJson() => {
    'site': site,
    'value': value,
    'voteCount': voteCount,
    'rank': rank,
  };
}

class PlaytimeStat {
  const PlaytimeStat({
    required this.site,
    required this.minutes,
    this.voteCount = 0,
  });

  final String site;
  final int minutes;
  final int voteCount;

  String get label => ratingSiteLabel(site);
  String get durationText => formatPlaytime(minutes);

  factory PlaytimeStat.fromJson(dynamic raw) {
    final map = _map(raw);
    return PlaytimeStat(
      site: _text(map['source'] ?? map['site'] ?? map['name']),
      minutes: _int(map['minutes'] ?? map['time'] ?? map['value']),
      voteCount: _int(map['vote_count'] ?? map['voteCount'] ?? map['count']),
    );
  }

  Map<String, dynamic> toJson() => {
    'site': site,
    'minutes': minutes,
    'voteCount': voteCount,
  };
}

class TagCount {
  const TagCount({
    required this.name,
    this.count = 0,
    this.kind = '',
    this.spoiler = false,
  });

  final String name;
  final int count;
  final String kind;
  final bool spoiler;

  factory TagCount.fromJson(dynamic raw) {
    final map = _map(raw);
    return TagCount(
      name: _text(map['name'] ?? map['display_name']),
      count: _int(
        map['count'] ?? map['work_count'] ?? map['catalog_work_count'],
      ),
      kind: _text(map['kind'] ?? map['tag_kind']),
      spoiler:
          map['spoiler'] == true ||
          (map['spoiler'] is String &&
              (map['spoiler'] as String) != 'none' &&
              (map['spoiler'] as String) != ''),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'count': count,
    'kind': kind,
    'spoiler': spoiler,
  };
}

class WorkLink {
  const WorkLink({required this.site, required this.url, this.label = ''});

  final String site;
  final String url;
  final String label;

  String get displayLabel =>
      label.isNotEmpty ? label : (site.isEmpty ? '链接' : ratingSiteLabel(site));

  factory WorkLink.fromJson(dynamic raw) {
    final map = _map(raw);
    return WorkLink(
      site: _text(map['site'] ?? map['source'] ?? map['title']),
      url: _text(map['url'] ?? map['link']),
      label: _text(map['label'] ?? map['title']),
    );
  }

  Map<String, dynamic> toJson() => {'site': site, 'url': url, 'label': label};
}

class WorkRating {
  const WorkRating({
    required this.id,
    this.author = '',
    this.overall,
    this.recommend = '',
    this.playStatus = '',
    this.gameTypes = const [],
    this.text = '',
    this.aspectScores = const {},
    this.viewCount = 0,
    this.likeCount = 0,
    this.commentCount = 0,
    this.createdAt = '',
    this.spoilerLevel = '',
  });

  final String id;
  final String author;
  final double? overall;
  final String recommend;
  final String playStatus;
  final List<String> gameTypes;
  final String text;
  final Map<String, double> aspectScores;
  final int viewCount;
  final int likeCount;
  final int commentCount;
  final String createdAt;
  final String spoilerLevel;

  String get recommendLabel {
    switch (recommend) {
      case 'strong_yes':
        return '强烈推荐';
      case 'yes':
        return '推荐';
      case 'strong_no':
        return '强烈不推荐';
      case 'no':
        return '不推荐';
      case 'neutral':
        return '中立';
      default:
        return recommend.isEmpty ? '未评价' : recommend;
    }
  }

  String get playStatusLabel {
    switch (playStatus) {
      case 'done_all':
        return '全线通关';
      case 'done_one':
        return '单线通关';
      case 'playing':
        return '游玩中';
      case 'planned':
      case 'plan':
        return '想玩';
      case 'on_hold':
        return '搁置';
      case 'dropped':
        return '弃坑';
      default:
        return playStatus.isEmpty ? '' : playStatus;
    }
  }

  String get scoreText => overall == null
      ? ''
      : (overall == overall!.roundToDouble()
            ? overall!.toStringAsFixed(0)
            : overall!.toStringAsFixed(1));

  factory WorkRating.fromJson(dynamic raw) {
    final map = _map(raw);
    final aspects = <String, double>{};
    final rawAspects = _map(map['aspect_scores']);
    for (final entry in rawAspects.entries) {
      final value = _double(entry.value);
      if (value != null) aspects[entry.key] = value;
    }
    final author = _map(map['author']);
    final summary = _text(map['short_summary_text']).isNotEmpty
        ? _text(map['short_summary_text'])
        : kungalDocumentText(map['short_summary']);
    return WorkRating(
      id: _text(map['id']),
      author: _text(author['name'] ?? map['author_name']),
      overall: _double(map['overall']),
      recommend: _text(map['recommend']),
      playStatus: _text(map['play_status']),
      gameTypes: ((map['game_types'] as List?) ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      text: kungalPlainText(summary),
      aspectScores: aspects,
      viewCount: _int(map['view_count']),
      likeCount: _int(map['like_count']),
      commentCount: _int(map['comment_count']),
      createdAt: _text(map['created_at']),
      spoilerLevel: _text(map['spoiler_level']),
    );
  }
}

class KungalResource {
  KungalResource({
    required this.source,
    required this.id,
    required this.typeKey,
    required this.title,
    this.platforms = const [],
    this.languages = const [],
    this.runtimes = const [],
    this.size = 0,
    this.sizeText = '',
    this.providers = const [],
    this.content = '',
    this.downloadCount = 0,
    this.viewCount = 0,
    this.likeCount = 0,
    this.commentCount = 0,
    this.author = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.state = '',
    this.webUrl = '',
    this.hasDirectDownload = false,
    this.compositeCount = 0,
  });

  final String source;
  final String id;
  final String typeKey;
  final String title;
  final List<String> platforms;
  final List<String> languages;
  final List<String> runtimes;
  final int size;
  final String sizeText;
  final List<String> providers;
  final String content;
  final int downloadCount;
  final int viewCount;
  final int likeCount;
  final int commentCount;
  final String author;
  final String createdAt;
  final String updatedAt;
  final String state;
  final String webUrl;
  final bool hasDirectDownload;
  final int compositeCount;

  String get uid => '$source:$id';
  String get typeLabel => kungalResourceTypeLabel(typeKey);
  String get sourceLabel => kungalResourceSourceLabel(source);

  List<String> get runtimeLabels {
    final labels = <String>[];
    void add(String label) {
      final text = label.trim();
      if (text.isNotEmpty && !labels.contains(text)) labels.add(text);
    }

    for (final runtime in runtimes) add(kungalRuntimeLabel(runtime));
    if (labels.isEmpty) {
      for (final platform in platforms) add(kungalRuntimeLabel(platform));
    }
    return labels;
  }

  List<String> get metaTypeLabels {
    final labels = <String>[];
    void add(String label) {
      final text = label.trim();
      if (text.isNotEmpty && !labels.contains(text)) labels.add(text);
    }

    if (runtimes.isEmpty) {
      for (final platform in platforms) add(kungalRuntimeLabel(platform));
      return labels;
    }
    for (final platform in platforms) {
      if (_runtimeCoversPlatform(runtimes, platform)) continue;
      add(kungalPlatformLabel(platform));
    }
    for (final runtime in runtimes) add(kungalRuntimeLabel(runtime));
    return labels;
  }

  bool get isGame {
    final key = typeKey.toLowerCase();
    return key == 'game' || key == 'full' || key == 'main';
  }

  bool get isPatch {
    final key = typeKey.toLowerCase();
    return const [
      'patch',
      'translation',
      'save',
      'manual',
      'fix',
      'crack',
      'update',
      'tool',
    ].contains(key);
  }

  String get sizeLabel {
    if (sizeText.trim().isNotEmpty) return sizeText.trim();
    if (size <= 0) return '';
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var value = size.toDouble();
    var unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    return value.toStringAsFixed(value >= 100 || unit == 0 ? 0 : 1) +
        ' ' +
        units[unit];
  }

  factory KungalResource.fromForum(dynamic raw) {
    final map = _map(raw);
    final author = _map(map['author']);
    final content = kungalPlainText(kungalDocumentText(map['content']));
    final typeKey = _text(map['resource_type']);
    final providers = _strings(map['provider_names']);
    final rawTitle = _text(map['title']);
    final fallbackTitle = providers.isEmpty
        ? kungalResourceTypeLabel(typeKey)
        : '${kungalResourceTypeLabel(typeKey)} · ${providers.first}';
    return KungalResource(
      source: 'forum',
      id: _text(map['id']),
      typeKey: typeKey,
      title: rawTitle.isNotEmpty ? rawTitle : fallbackTitle,
      platforms: _strings(map['resource_platforms']),
      languages: _strings(map['resource_languages']),
      runtimes: _strings(map['resource_runtimes']),
      size: _int(map['size']),
      sizeText: _double(map['size']) == null ? _text(map['size']) : '',
      providers: providers,
      content: content,
      downloadCount: _int(map['download_count']),
      viewCount: _int(map['view_count']),
      likeCount: _int(map['like_count']),
      commentCount: _int(map['comment_count']),
      author: _text(author['name']),
      createdAt: _text(map['created_at']),
      updatedAt: _text(map['updated_at'] ?? map['edited_at']),
      state: _text(map['state']),
      webUrl: 'https://www.kungal.com/galgame/resource/${_text(map['id'])}',
    );
  }

  factory KungalResource.fromLetmoe(dynamic raw) {
    final map = _map(raw);
    final publisher = _map(map['publisher']);
    return KungalResource(
      source: 'letmoe',
      id: _text(map['id']),
      typeKey: _text(map['letmoe_type']),
      title: _text(map['title']).isNotEmpty ? _text(map['title']) : '未命名资源',
      platforms: _strings(map['platforms']),
      languages: _strings(map['languages']),
      runtimes: _strings(map['runtimes']),
      size: _int(map['size']),
      sizeText: _double(map['size']) == null ? _text(map['size']) : '',
      providers: _strings(map['providers']),
      content: kungalPlainText(
        _text(map['note_markdown']) + ' ' + _text(map['content_warning']),
      ),
      downloadCount: _int(map['download_count']),
      author: _text(publisher['name']),
      updatedAt: _text(map['updated_at']),
      webUrl: _text(map['web_url']),
      hasDirectDownload: map['has_direct_download'] == true,
      compositeCount: _int(map['composite_count']),
    );
  }

  factory KungalResource.fromMoyu(dynamic raw) {
    final map = _map(raw);
    final types = _strings(map['types']);
    final publisher = _map(map['publisher']);
    final note = _text(map['note_markdown']);
    final noteHtml = _text(map['note_html']);
    final title = _text(map['name']).isNotEmpty
        ? _text(map['name'])
        : (types.isEmpty
              ? '补丁/存档'
              : types.map(kungalResourceTypeLabel).join(' / '));
    return KungalResource(
      source: 'moyu',
      id: _text(map['id']),
      typeKey: types.isEmpty ? 'patch' : types.first,
      title: title,
      platforms: _strings(map['platforms']),
      languages: _strings(map['languages']),
      size: _int(map['size']),
      sizeText: _double(map['size']) == null ? _text(map['size']) : '',
      providers: _strings(
        map['storage'] is List
            ? map['storage']
            : (map['storage'] == null ? null : [map['storage']]),
      ),
      content: kungalPlainText(note.isNotEmpty ? note : noteHtml),
      downloadCount: _int(map['download_count']),
      author: _text(publisher['name']),
      updatedAt: _text(map['updated_at']),
      webUrl: _text(map['web_url']),
      hasDirectDownload: false,
    );
  }
}

List<String> _strings(dynamic value) {
  if (value is List) {
    return value
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }
  if (value is String && value.trim().isNotEmpty) return [value.trim()];
  return const [];
}

const Map<String, String> _resourceTypeLabels = {
  'game': '游戏本体',
  'patch': '补丁',
  'collection': '合集',
  'ost': '原声带',
  'cg': '鉴赏 CG',
  'translation': '汉化补丁',
  'save': '存档',
  'manual': '攻略',
  'fix': '修正补丁',
  'crack': '破解补丁',
  'update': '更新补丁',
  'tool': '工具',
  'asmr': 'ASMR',
  'music': '音乐',
  'video': '视频',
  'other': '其他',
};

String kungalResourceTypeLabel(String key) {
  final normalized = key.trim().toLowerCase();
  return _resourceTypeLabels[normalized] ??
      (key.trim().isEmpty ? '资源' : key.trim());
}

String kungalResourceSourceLabel(String source) {
  switch (source) {
    case 'forum':
      return '鲲站';
    case 'letmoe':
      return 'SakuGAL';
    case 'moyu':
      return 'Moyu';
    default:
      return source;
  }
}

const Map<String, String> _platformLabels = {
  'win': 'Windows',
  'windows': 'Windows',
  'pc': 'PC',
  'and': '安卓手机',
  'android': '安卓手机',
  'ios': 'iOS',
  'sw2': 'Switch 2',
  'switch': 'Switch',
  'switch2': 'Switch 2',
  'ps4': 'PS4',
  'ps5': 'PS5',
  'psv': 'PS Vita',
  'mac': 'macOS',
  'macos': 'macOS',
  'web': '网页',
  'dreamcast': 'Dreamcast',
  'psp': 'PSP',
};

String kungalPlatformLabel(String key) {
  final normalized = key.trim().toLowerCase();
  return _platformLabels[normalized] ?? key.trim();
}

const Map<String, String> _runtimeLabels = {
  'native-win': 'Win',
  'win': 'Win',
  'windows': 'Win',
  'pc': 'Win',
  'native-and': '安卓',
  'and': '安卓',
  'android': '安卓',
  'kirikiroid2': 'KRKR',
  'krkr': 'KRKR',
  'gamehub': 'GameHub',
  'other': '其他',
  'sw2': 'Switch 2',
  'switch2': 'Switch 2',
  'switch': 'Switch',
  'tyranor': 'Tyranor',
  'exagear': 'ExaGear',
  'winlator': 'Winlator',
  'joiplay': 'JoiPlay',
  'ons': 'ONS',
};

String kungalRuntimeLabel(String key) {
  final normalized = key.trim().toLowerCase();
  return _runtimeLabels[normalized] ?? kungalPlatformLabel(key);
}

bool _runtimeCoversPlatform(List<String> runtimes, String platform) {
  final p = platform.trim().toLowerCase();
  final set = runtimes.map((value) => value.trim().toLowerCase()).toSet();
  if (const ['win', 'windows', 'pc'].contains(p)) {
    return set.contains('native-win') ||
        set.contains('win') ||
        set.contains('windows');
  }
  if (const ['and', 'android'].contains(p)) {
    return set.contains('native-and') ||
        set.contains('android') ||
        set.contains('and');
  }
  return false;
}

const Map<String, String> _languageLabels = {
  'zh-cn': '简体中文',
  'zh-hans': '简体中文',
  'zh-hant': '繁体中文',
  'zh-tw': '繁体中文',
  'ja': '日语',
  'jp': '日语',
  'en': '英语',
  'ko': '韩语',
  'ko-kr': '韩语',
  'ru': '俄语',
  'es': '西班牙语',
  'fr': '法语',
  'de': '德语',
  'pt': '葡萄牙语',
  'it': '意大利语',
  'other': '其他',
};

String kungalLanguageLabel(String key) {
  final normalized = key.trim().toLowerCase().replaceAll('_', '-');
  if (normalized == 'zh' || normalized == 'zh-hans-cn') return '简体中文';
  if (normalized == 'zh-hant-tw' || normalized == 'zh-hant-hk') return '繁体中文';
  return _languageLabels[normalized] ?? key.trim();
}

const Map<String, String> kungalAspectLabels = {
  'art': '画面',
  'story': '剧情',
  'voice': '配音',
  'music': '音乐',
  'system': '系统',
  'character': '角色',
  'route': '分支',
  'replay_value': '重玩',
};

const Map<String, String> kungalGameTypeLabels = {
  'plot': '剧情',
  'moe': '萌系',
  'nukige': '拔作',
  'adv': 'ADV',
  'slg': 'SLG',
  'rpg': 'RPG',
  'vn': '视觉小说',
};

class KungalDownloadLink {
  const KungalDownloadLink({
    required this.url,
    this.provider = '',
    this.label = '',
    this.extractionCode = '',
    this.archivePassword = '',
    this.note = '',
    this.isHosted = false,
    this.isPrimary = false,
    this.expired = false,
  });

  final String url;
  final String provider;
  final String label;
  final String extractionCode;
  final String archivePassword;
  final String note;
  final bool isHosted;
  final bool isPrimary;
  final bool expired;

  String get displayProvider {
    if (label.trim().isNotEmpty) return label.trim();
    if (isHosted) return '直链下载';
    return provider.trim().isEmpty ? '下载链接' : provider.trim();
  }
}

class KungalDownload {
  const KungalDownload({
    this.links = const [],
    this.extractionCode = '',
    this.archivePassword = '',
    this.message = '',
  });

  final List<KungalDownloadLink> links;
  final String extractionCode;
  final String archivePassword;
  final String message;

  bool get isEmpty => links.isEmpty;

  factory KungalDownload.fromForum(
    dynamic raw, {
    List<String> providers = const [],
  }) {
    final map = _map(raw);
    final urls = _strings(map['download_urls']);
    final expiredUrls = _strings(map['expired_download_urls']);
    final links = <KungalDownloadLink>[];
    for (var i = 0; i < urls.length; i++) {
      final url = urls[i];
      links.add(
        KungalDownloadLink(
          url: url,
          provider: i < providers.length ? providers[i] : '',
          label: i < providers.length ? '' : '下载链接 ${i + 1}',
          isPrimary: i == 0,
          expired: expiredUrls.contains(url),
        ),
      );
    }
    return KungalDownload(
      links: links,
      extractionCode: _text(map['extraction_code']),
      archivePassword: _text(map['archive_password']),
    );
  }

  factory KungalDownload.fromLetmoe(dynamic raw) {
    final map = _map(raw);
    final links = <KungalDownloadLink>[];
    for (final entry in [
      ..._maps(map['mirrors']),
      ..._maps(map['composites']),
    ]) {
      final url = _text(entry['url']);
      if (url.isEmpty) continue;
      final hosted = entry['is_hosted'] == true;
      links.add(
        KungalDownloadLink(
          url: url,
          provider: _text(entry['provider']),
          label: hosted ? '直链下载' : '',
          extractionCode: _text(entry['extraction_code']),
          archivePassword: _text(entry['archive_password']),
          note: _text(entry['note']),
          isHosted: hosted,
          isPrimary: entry['is_primary'] == true,
        ),
      );
    }
    return KungalDownload(
      links: links,
      extractionCode: _text(map['extraction_code']),
      archivePassword: _text(map['archive_password']),
    );
  }

  factory KungalDownload.fromMoyu(String webUrl, {String directUrl = ''}) {
    final links = <KungalDownloadLink>[];
    if (directUrl.trim().isNotEmpty) {
      links.add(
        KungalDownloadLink(
          url: directUrl.trim(),
          label: '直链下载',
          isHosted: true,
          isPrimary: true,
        ),
      );
    }
    if (webUrl.trim().isNotEmpty) {
      links.add(
        KungalDownloadLink(
          url: webUrl.trim(),
          label: 'Moyu 原网页',
          isPrimary: links.isEmpty,
          note: links.isEmpty ? '打开原网页获取下载' : '打开原网页查看说明',
        ),
      );
    }
    return KungalDownload(
      links: links,
      message: directUrl.trim().isEmpty ? 'Moyu 的存档/补丁需要打开原网页下载' : '',
    );
  }
}

String kungalExtractMoyuDownloadUrl(String markup) {
  var text = markup.replaceAll('&amp;', '&');
  if (text.trim().isEmpty) return '';
  final patterns = <RegExp>[
    RegExp(r"""https://oss\.moyu\.moe/patch/[^\s\"'<>\\]+"""),
    RegExp(r"""https://dl\.imoe\.uk/moyu/[^\s\"'<>\\]+"""),
  ];
  String finish(String raw) {
    final lower = raw.toLowerCase();
    final zip = lower.indexOf('.zip');
    return zip >= 0 ? raw.substring(0, zip + 4) : raw;
  }

  String pick(String source) {
    for (final pattern in patterns) {
      final match = pattern.firstMatch(source);
      if (match == null) continue;
      final url = finish(match.group(0)!);
      if (url.length > 10) return url;
    }
    return '';
  }

  final direct = pick(text);
  if (direct.isNotEmpty) return direct;
  text = text.replaceAll(r'\u002F', '/').replaceAll(r'\/', '/');
  return pick(text);
}

class KungalQuiz {
  const KungalQuiz({
    required this.id,
    this.prompt = '',
    this.type = '',
    this.category = '',
    this.difficulty = 0,
    this.spoilerLevel = '',
    this.author = '',
    this.answerCount = 0,
    this.correctCount = 0,
    this.viewCount = 0,
    this.createdAt = '',
  });

  final String id;
  final String prompt;
  final String type;
  final String category;
  final int difficulty;
  final String spoilerLevel;
  final String author;
  final int answerCount;
  final int correctCount;
  final int viewCount;
  final String createdAt;

  String get webUrl => 'https://www.kungal.com/galgame-quiz/$id';

  factory KungalQuiz.fromJson(dynamic raw) {
    final map = _map(raw);
    final author = _map(map['author']);
    return KungalQuiz(
      id: _text(map['id']),
      prompt: kungalPlainText(kungalDocumentText(map['prompt'])),
      type: _text(map['quiz_type']),
      category: _text(map['quiz_category']),
      difficulty: _int(map['difficulty']),
      spoilerLevel: _text(map['spoiler_level']),
      author: _text(author['name']),
      answerCount: _int(map['answer_count']),
      correctCount: _int(map['correct_count']),
      viewCount: _int(map['view_count']),
      createdAt: _text(map['created_at']),
    );
  }
}

String encodeKungalJson(dynamic value) => jsonEncode(value);
