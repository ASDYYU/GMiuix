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

import 'kungal.dart';

String normalizeTitle(String value) {
  return value
      .trim()
      .toLowerCase()
      .replaceAll(
        RegExp(
          r'[\s\u3000·・:：!！?？\-—_~～＊*+＋&＆「」『』【】《》〈〉\[\]\x27"“”‘’(),，。.、/\\|]+',
        ),
        '',
      )
      .trim();
}

List<String> uniqueStrings(Iterable<dynamic> values) {
  final seen = <String>{};
  final out = <String>[];
  for (final value in values) {
    final text = (value ?? '').toString().trim();
    if (text.isEmpty || !seen.add(text)) continue;
    out.add(text);
  }
  return out;
}

String textValue(dynamic value) {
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

const Map<String, String> workMediumLabels = {
  'galgame': 'Galgame',
  'manga': '漫画',
  'novel': '小说',
  'anime': '动画',
  'asmr': 'ASMR',
  'doujin_game': '同人游戏',
  'music': '音乐',
};

String workMediumLabel(String medium) {
  final raw = medium.trim();
  if (raw.isEmpty) return '';
  final mapped = workMediumLabels[raw.toLowerCase()];
  if (mapped != null) return mapped;
  return raw;
}

String formatCnDateTime(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return '';
  final parsed = DateTime.tryParse(text);
  if (parsed == null) return text;
  final local = parsed.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.year}年${local.month}月${local.day}日 $hour:$minute';
}

String nextmoeCreditsAuthor(dynamic raw) {
  if (raw is! List) return '';
  const wanted = [
    'scenario',
    '原作',
    'illustration',
    'developer',
    'director',
    'producer',
  ];
  final parts = <String>[];
  for (final key in wanted) {
    Map? role;
    for (final entry in raw.whereType<Map>()) {
      if ((entry['role_key'] ?? '').toString() == key) {
        role = entry;
        break;
      }
    }
    if (role == null) continue;
    final names = <String>[];
    final credits = role['credits'];
    if (credits is List) {
      for (final person in credits.whereType<Map>()) {
        final localized = person['localized'];
        var name = localized is Map ? textValue(localized['zh-Hans']) : '';
        if (name.isEmpty) name = textValue(person['display_name']);
        if (name.isNotEmpty && !names.contains(name)) names.add(name);
        if (names.length >= 2) break;
      }
    }
    if (names.isEmpty) continue;
    final label = textValue(role['role_name']);
    parts.add(label.isEmpty ? names.join('、') : '$label：${names.join('、')}');
    if (parts.length >= 2) break;
  }
  return parts.join(' / ');
}

double? numberValue(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

String kungalIntro(dynamic raw) {
  if (raw is! List) return '';
  final entries = raw.whereType<Map>().toList();
  for (final locale in const [
    'zh-Hans',
    'zh-Hant',
    'zh-Hans-CN',
    'zh-Hant-TW',
    'ja',
    'en',
  ]) {
    for (final entry in entries) {
      if (entry['locale'] == locale) {
        final value = (entry['value'] ?? '').toString().trim();
        if (value.isNotEmpty) return value;
      }
    }
  }
  for (final entry in entries) {
    final value = (entry['value'] ?? '').toString().trim();
    if (value.isNotEmpty) return value;
  }
  return '';
}

String kungalCreditsAuthor(dynamic raw) {
  if (raw is! List) return '';
  const wanted = [
    'scenario',
    'illustration',
    'director',
    'producer',
    'publisher',
    'music',
    'composer',
    'character-design',
  ];
  final parts = <String>[];
  for (final key in wanted) {
    Map? role;
    for (final entry in raw.whereType<Map>()) {
      if ((entry['role_key'] ?? '').toString() == key) {
        role = entry;
        break;
      }
    }
    if (role == null) continue;
    final names = <String>[];
    final people = role['people'];
    if (people is List) {
      for (final person in people.whereType<Map>()) {
        var name = '';
        final localized = person['localized'];
        if (localized is Map) name = textValue(localized['zh-Hans']);
        if (name.isEmpty) name = textValue(person['display_name']);
        if (name.isNotEmpty && !names.contains(name)) names.add(name);
        if (names.length >= 2) break;
      }
    }
    if (names.isEmpty) continue;
    final label = textValue(role['display_name']);
    parts.add(label.isEmpty ? names.join('、') : '$label：${names.join('、')}');
    if (parts.length >= 3) break;
  }
  return parts.join(' / ');
}

String workLinkLabel(String site) {
  switch (site.trim().toLowerCase()) {
    case 'vndb':
      return 'VNDB';
    case 'bangumi':
      return 'Bangumi';
    case 'erogamescape':
    case 'egs':
      return '批评空间';
    case 'dlsite':
      return 'DLsite';
    case 'steam':
      return 'Steam';
    case 'official_site':
      return '官网';
    case 'web':
      return '网页';
    case 'nextmoe':
      return 'Galgame';
    default:
      return site.trim();
  }
}

String safeImageUrl(dynamic value) {
  var url = (value ?? '').toString().trim();
  if (url.isEmpty) return '';
  if (url.startsWith('//')) url = 'https:$url';
  if (!url.toLowerCase().startsWith('https://')) return '';
  return url;
}

class SourceRef {
  SourceRef({required this.source, required this.id});

  final String source;
  final String id;

  factory SourceRef.fromJson(dynamic raw) {
    if (raw is Map) {
      return SourceRef(
        source: (raw['source'] ?? '').toString(),
        id: (raw['id'] ?? '').toString(),
      );
    }
    return SourceRef(source: '', id: '');
  }

  Map<String, dynamic> toJson() => {'source': source, 'id': id};
}

class Work {
  Work({
    this.source = '',
    this.id = '',
    this.title = '',
    this.titleZh = '',
    this.titleOrig = '',
    this.aliases = const [],
    this.cover = '',
    this.coverSfw = '',
    this.banner = '',
    this.tags = const [],
    this.company = '',
    this.medium = '',
    this.releaseDate = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.author = '',
    this.rating,
    this.ratingCount = 0,
    this.ratingText = '',
    this.contentLimit = '',
    this.contentRating = '',
    this.restricted = false,
    this.summary = '',
    this.externalRatings = const [],
    this.playtimes = const [],
    this.tagStats = const [],
    this.resourceTypes = const [],
    this.resourcePlatforms = const [],
    this.resourceLanguages = const [],
    this.viewCount = 0,
    this.likeCount = 0,
    this.favoriteCount = 0,
    this.links = const [],
    this.kungalId = '',
    this.sources = const [],
  });

  String source;
  String id;
  String title;
  String titleZh;
  String titleOrig;
  List<String> aliases;
  String cover;
  String coverSfw;
  String banner;
  List<String> tags;
  String company;
  String medium;
  String releaseDate;
  String createdAt;
  String updatedAt;
  String author;
  double? rating;
  int ratingCount;
  String ratingText;
  String contentLimit;
  String contentRating;
  bool restricted;
  String summary;
  List<ExternalRating> externalRatings;
  List<PlaytimeStat> playtimes;
  List<TagCount> tagStats;
  List<String> resourceTypes;
  List<String> resourcePlatforms;
  List<String> resourceLanguages;
  int viewCount;
  int likeCount;
  int favoriteCount;
  List<WorkLink> links;
  String kungalId;
  List<SourceRef> sources;

  String get key => workKey(this);

  String get mediumLabel => workMediumLabel(medium);

  String get bestTitle {
    if (title.trim().isNotEmpty) return title.trim();
    if (titleZh.trim().isNotEmpty) return titleZh.trim();
    if (titleOrig.trim().isNotEmpty) return titleOrig.trim();
    return '未命名作品';
  }

  String get imageUrl {
    final candidate = safeImageUrl(cover);
    if (candidate.isNotEmpty) return candidate;
    return safeImageUrl(coverSfw);
  }

  bool get isAdultWork {
    if (restricted) return true;
    if (contentLimit.toLowerCase() == 'nsfw') return true;
    final rating = contentRating.toLowerCase();
    return rating == 'r18' || rating == 'adult';
  }

  String? get year {
    final match = RegExp(r'\d{4}').firstMatch(releaseDate);
    return match?.group(0);
  }

  static Work nextmoe(Map<String, dynamic> item) {
    final localized = item['localized'];
    String localizedFor(String lang) {
      if (localized is Map) {
        return textValue(localized[lang] ?? localized[lang.toLowerCase()]);
      }
      return '';
    }

    final zh = localizedFor('zh-Hans');
    final orig = textValue(item['display_name']);
    final latin = textValue(item['latin']);
    final display = zh.isNotEmpty ? zh : (orig.isNotEmpty ? orig : latin);
    final tags = uniqueStrings(
      ((item['tags'] as List?) ?? const [])
          .whereType<Map>()
          .where((tag) => tag['tag_kind'] != 'meta')
          .map((tag) => textValue(tag['display_name'])),
    ).take(8).toList();
    final tagStats = <TagCount>[
      for (final tag in ((item['tags'] as List?) ?? const []).whereType<Map>())
        TagCount(
          name: textValue(tag['display_name']),
          count:
              int.tryParse(
                (tag['work_count'] ?? tag['count'] ?? '').toString(),
              ) ??
              0,
          kind: textValue(tag['tag_kind']),
          spoiler:
              tag['spoiler'] == true ||
              (tag['spoiler'] is String &&
                  (tag['spoiler'] as String) != 'none' &&
                  (tag['spoiler'] as String) != ''),
        ),
    ].where((tag) => tag.name.isNotEmpty).toList();
    final externalRatings = <ExternalRating>[
      for (final entry
          in ((item['ratings'] as List?) ?? const []).whereType<Map>())
        if (numberValue(entry['score']) != null &&
            (entry['source'] ?? '').toString().isNotEmpty)
          ExternalRating(
            site: (entry['source'] ?? '').toString(),
            value: numberValue(entry['score'])!,
            voteCount:
                int.tryParse(
                  (entry['vote_count'] ?? entry['count'] ?? '').toString(),
                ) ??
                0,
            rank: int.tryParse((entry['rank'] ?? '').toString()),
          ),
    ];
    final companies = ((item['companies'] as List?) ?? const [])
        .whereType<Map>()
        .toList();
    Map? developer;
    for (final company in companies) {
      if (company['attribution_role'] == 'developer') {
        developer = company;
        break;
      }
    }
    developer ??= companies.isEmpty ? null : companies.first;
    double? rating;
    int ratingCount = 0;
    for (final source in const ['nextmoe', 'vndb', 'bangumi']) {
      for (final entry in (item['ratings'] as List?) ?? const []) {
        if (entry is! Map) continue;
        if ((entry['source'] ?? '').toString().toLowerCase() != source)
          continue;
        final score = numberValue(entry['score']);
        if (score != null) {
          rating = score > 10 ? score / 10 : score;
          ratingCount =
              int.tryParse(
                (entry['vote_count'] ?? entry['count'] ?? '').toString(),
              ) ??
              0;
          break;
        }
      }
      if (rating != null) break;
    }
    final cover = safeImageUrl(
      (item['cover'] is Map) ? item['cover']['url'] : '',
    );
    final coverSfw = safeImageUrl(
      (item['cover_sfw'] is Map) ? item['cover_sfw']['url'] : '',
    );
    final banner = safeImageUrl(
      (item['banner'] is Map) ? item['banner']['url'] : '',
    );
    final aliases = <String>[
      orig,
      latin,
      zh,
      if (localized is Map)
        for (final value in localized.values) textValue(value),
      for (final title
          in ((item['titles'] as List?) ?? const []).whereType<Map>())
        textValue(title['title']),
    ];
    final contentLimit = (item['content_limit'] ?? '').toString();
    final contentRating = (item['content_rating'] ?? '').toString();
    final adult =
        contentLimit.toLowerCase() == 'nsfw' ||
        contentRating.toLowerCase() == 'r18' ||
        contentRating.toLowerCase() == 'adult';
    return Work(
      source: 'nextmoe',
      id: (item['id'] ?? '').toString(),
      title: display,
      titleZh: zh,
      titleOrig: orig.isNotEmpty ? orig : latin,
      aliases: uniqueStrings(aliases),
      cover: cover,
      coverSfw: coverSfw,
      banner: banner,
      tags: tags,
      company: developer == null ? '' : textValue(developer['display_name']),
      medium: (item['medium'] ?? '').toString(),
      releaseDate: (item['release_date'] ?? '').toString(),
      createdAt: (item['created_at'] ?? '').toString(),
      updatedAt: (item['updated_at'] ?? '').toString(),
      author: nextmoeCreditsAuthor(item['credits']),
      rating: rating,
      ratingCount: ratingCount,
      ratingText: rating == null ? '' : '★ ${rating.toStringAsFixed(1)}',
      contentLimit: contentLimit,
      contentRating: contentRating,
      restricted: adult,
      summary: textValue(item['description']),
      externalRatings: externalRatings,
      tagStats: tagStats,
      sources: [
        SourceRef(source: 'nextmoe', id: (item['id'] ?? '').toString()),
      ],
    );
  }

  static Work ymgal(Map<String, dynamic> item) {
    final orig = textValue(item['name']);
    final zh = textValue(item['chineseName']);
    final id = (item['id'] ?? item['gid'] ?? '').toString();
    final restricted = item['restricted'] == true;
    final aliases = <String>[orig, zh];
    final extensions = item['extensionName'];
    if (extensions is List) {
      for (final extension in extensions) {
        if (extension is Map) {
          final name = textValue(extension['name']);
          if (name.isNotEmpty) aliases.add(name);
        }
      }
    }
    final typeDesc = textValue(item['typeDesc']);
    final company = textValue(item['orgName'] ?? item['developerName']);
    final links = <WorkLink>[];
    for (final entry
        in ((item['website'] as List?) ?? const []).whereType<Map>()) {
      final url = (entry['link'] ?? '').toString();
      if (url.isEmpty) continue;
      final title = textValue(entry['title']);
      final site = url.contains('steam')
          ? 'steam'
          : (url.contains('dlsite') ? 'dlsite' : 'official_site');
      links.add(
        WorkLink(
          site: site,
          url: url,
          label: title.isNotEmpty ? title : workLinkLabel(site),
        ),
      );
    }
    final staff = <String>[];
    for (final entry
        in ((item['staff'] as List?) ?? const []).whereType<Map>()) {
      final job = textValue(entry['jobName']);
      final name = textValue(entry['empName']);
      if (name.isEmpty) continue;
      final part = job.isEmpty ? name : '$job：$name';
      if (!staff.contains(part)) staff.add(part);
      if (staff.length >= 3) break;
    }
    final platforms = <String>[];
    final languages = <String>[];
    for (final entry
        in ((item['releases'] as List?) ?? const []).whereType<Map>()) {
      final platform = textValue(entry['platform']);
      final language = textValue(entry['releaseLanguage']);
      if (platform.isNotEmpty) platforms.add(kungalPlatformLabel(platform));
      if (language.isNotEmpty) languages.add(kungalLanguageLabel(language));
    }
    return Work(
      source: 'ymgal',
      id: id,
      title: zh.isNotEmpty ? zh : orig,
      titleZh: zh,
      titleOrig: orig,
      aliases: uniqueStrings(aliases),
      cover: safeImageUrl(item['mainImg']),
      tags: typeDesc.isEmpty ? const [] : [typeDesc],
      company: company,
      medium: typeDesc,
      releaseDate: (item['releaseDate'] ?? '').toString(),
      rating: null,
      ratingText: '',
      author: staff.join(' / '),
      contentRating: restricted ? 'r18' : '',
      restricted: restricted,
      summary: textValue(item['introduction'] ?? item['summary']),
      resourcePlatforms: uniqueStrings(platforms),
      resourceLanguages: uniqueStrings(languages),
      links: links,
      sources: [SourceRef(source: 'ymgal', id: id)],
    );
  }

  static Work kungal(Map<String, dynamic> item) {
    final localized = item['localized'];
    String localizedFor(String lang) {
      if (localized is Map) {
        return textValue(localized[lang] ?? localized[lang.toLowerCase()]);
      }
      return '';
    }

    final id = (item['id'] ?? '').toString();
    final zhHans = localizedFor('zh-Hans');
    final zh = zhHans.isNotEmpty ? zhHans : localizedFor('zh-Hant');
    final orig = textValue(item['display_name']);
    final latin = textValue(item['latin']);
    final title = zh.isNotEmpty ? zh : (orig.isNotEmpty ? orig : latin);
    final aliases = <String>[
      orig,
      latin,
      if (localized is Map)
        for (final value in localized.values) textValue(value),
      for (final alias in ((item['aliases'] as List?) ?? const []))
        alias.toString(),
    ];
    final tagsRaw = ((item['tags'] as List?) ?? const [])
        .whereType<Map>()
        .toList();
    final tags = uniqueStrings(
      tagsRaw
          .where((tag) => (tag['tag_kind'] ?? '') != 'meta')
          .map((tag) => textValue(tag['display_name'])),
    ).take(8).toList();
    final tagStats = <TagCount>[
      for (final tag in tagsRaw)
        TagCount(
          name: textValue(tag['display_name']),
          count:
              int.tryParse(
                (tag['catalog_work_count'] ?? tag['work_count'] ?? '')
                    .toString(),
              ) ??
              0,
          kind: textValue(tag['tag_kind']),
          spoiler:
              tag['spoiler'] == true ||
              (tag['spoiler'] is String &&
                  (tag['spoiler'] as String) != 'none' &&
                  (tag['spoiler'] as String) != ''),
        ),
    ].where((tag) => tag.name.isNotEmpty).toList();
    final links = <WorkLink>[];
    for (final entry
        in ((item['links'] as List?) ?? const []).whereType<Map>()) {
      final site = (entry['site'] ?? '').toString();
      final url = (entry['url'] ?? '').toString();
      if (url.isEmpty) continue;
      links.add(WorkLink(site: site, url: url, label: workLinkLabel(site)));
    }
    final dlsite = item['dlsite'];
    if (dlsite is Map) {
      final purchaseUrl = (dlsite['purchase_url'] ?? '').toString();
      if (purchaseUrl.isNotEmpty &&
          !links.any((link) => link.url == purchaseUrl)) {
        links.add(
          WorkLink(site: 'dlsite', url: purchaseUrl, label: 'DLsite 购买'),
        );
      }
    }
    final rating = numberValue(item['rating_score']);
    final ratingCount =
        int.tryParse((item['rating_count'] ?? '').toString()) ?? 0;
    final contentRating = textValue(item['content_rating']);
    final nsfw =
        item['is_nsfw'] == true || contentRating.toLowerCase() == 'r18';
    final maker = item['maker'];
    final company = maker is Map
        ? textValue(maker['display_name'] ?? maker['name'])
        : textValue(maker);
    final cover = item['cover'];
    final coverSfw = item['cover_sfw'];
    final banner = item['banner'];
    return Work(
      source: 'kungal',
      id: id,
      kungalId: id,
      title: title,
      titleZh: localizedFor('zh-Hans'),
      titleOrig: orig,
      aliases: uniqueStrings(aliases),
      cover: safeImageUrl(cover is Map ? cover['url'] : cover),
      coverSfw: safeImageUrl(coverSfw is Map ? coverSfw['url'] : coverSfw),
      banner: safeImageUrl(banner is Map ? banner['url'] : banner),
      tags: tags,
      company: company,
      medium: 'galgame',
      releaseDate: (item['release_date'] ?? '').toString(),
      createdAt: (item['created_at'] ?? '').toString(),
      updatedAt: (item['updated_at'] ?? '').toString(),
      author: kungalCreditsAuthor(item['credits']),
      rating: rating,
      ratingCount: ratingCount,
      ratingText: rating == null ? '' : '★ ${rating.toStringAsFixed(1)}',
      contentLimit: nsfw ? 'nsfw' : '',
      contentRating: contentRating,
      restricted: nsfw,
      summary: kungalIntro(item['intros']),
      externalRatings: [
        for (final entry in ((item['external_ratings'] as List?) ?? const []))
          ExternalRating.fromJson(entry),
      ].where((entry) => entry.site.isNotEmpty && entry.value > 0).toList(),
      playtimes: [
        for (final entry in ((item['playtimes'] as List?) ?? const []))
          PlaytimeStat.fromJson(entry),
      ].where((entry) => entry.site.isNotEmpty && entry.minutes > 0).toList(),
      tagStats: tagStats,
      resourceTypes: uniqueStrings(
        ((item['resource_types'] as List?) ?? const []),
      ),
      resourcePlatforms: uniqueStrings(
        ((item['resource_platforms'] as List?) ?? const []),
      ),
      resourceLanguages: uniqueStrings(
        ((item['resource_languages'] as List?) ?? const []),
      ),
      viewCount: int.tryParse((item['view_count'] ?? '').toString()) ?? 0,
      likeCount: int.tryParse((item['like_count'] ?? '').toString()) ?? 0,
      favoriteCount:
          int.tryParse((item['favorite_count'] ?? '').toString()) ?? 0,
      links: links,
      sources: [SourceRef(source: 'kungal', id: id)],
    );
  }

  static Work fromJson(dynamic raw) {
    if (raw is! Map) return Work();
    final tags = ((raw['tags'] as List?) ?? const [])
        .map((item) => item.toString())
        .toList();
    final aliases = ((raw['aliases'] as List?) ?? const [])
        .map((item) => item.toString())
        .toList();
    final sources = ((raw['sources'] as List?) ?? const [])
        .map(SourceRef.fromJson)
        .where((item) => item.source.isNotEmpty && item.id.isNotEmpty)
        .toList();
    return Work(
      source: (raw['source'] ?? '').toString(),
      id: (raw['id'] ?? '').toString(),
      title: (raw['title'] ?? '').toString(),
      titleZh: (raw['titleZh'] ?? '').toString(),
      titleOrig: (raw['titleOrig'] ?? '').toString(),
      aliases: aliases,
      cover: safeImageUrl(raw['cover']),
      coverSfw: safeImageUrl(raw['coverSfw']),
      banner: safeImageUrl(raw['banner']),
      tags: tags,
      company: (raw['company'] ?? '').toString(),
      medium: (raw['medium'] ?? '').toString(),
      releaseDate: (raw['releaseDate'] ?? '').toString(),
      createdAt: (raw['createdAt'] ?? '').toString(),
      updatedAt: (raw['updatedAt'] ?? '').toString(),
      author: (raw['author'] ?? '').toString(),
      rating: numberValue(raw['rating']),
      ratingCount: int.tryParse((raw['ratingCount'] ?? '').toString()) ?? 0,
      ratingText: (raw['ratingText'] ?? '').toString(),
      contentLimit: (raw['contentLimit'] ?? '').toString(),
      contentRating: (raw['contentRating'] ?? '').toString(),
      restricted: raw['restricted'] == true,
      summary: (raw['summary'] ?? '').toString(),
      externalRatings: [
        for (final entry in ((raw['externalRatings'] as List?) ?? const []))
          ExternalRating.fromJson(entry),
      ],
      playtimes: [
        for (final entry in ((raw['playtimes'] as List?) ?? const []))
          PlaytimeStat.fromJson(entry),
      ],
      tagStats: [
        for (final entry in ((raw['tagStats'] as List?) ?? const []))
          TagCount.fromJson(entry),
      ],
      resourceTypes: ((raw['resourceTypes'] as List?) ?? const [])
          .map((item) => item.toString())
          .toList(),
      resourcePlatforms: ((raw['resourcePlatforms'] as List?) ?? const [])
          .map((item) => item.toString())
          .toList(),
      resourceLanguages: ((raw['resourceLanguages'] as List?) ?? const [])
          .map((item) => item.toString())
          .toList(),
      viewCount: int.tryParse((raw['viewCount'] ?? '').toString()) ?? 0,
      likeCount: int.tryParse((raw['likeCount'] ?? '').toString()) ?? 0,
      favoriteCount: int.tryParse((raw['favoriteCount'] ?? '').toString()) ?? 0,
      links: [
        for (final entry in ((raw['links'] as List?) ?? const []))
          WorkLink.fromJson(entry),
      ],
      kungalId: (raw['kungalId'] ?? '').toString(),
      sources: sources,
    );
  }

  Map<String, dynamic> toJson() => {
    'source': source,
    'id': id,
    'title': title,
    'titleZh': titleZh,
    'titleOrig': titleOrig,
    'aliases': aliases,
    'cover': cover,
    'coverSfw': coverSfw,
    'banner': banner,
    'tags': tags,
    'company': company,
    'medium': medium,
    'releaseDate': releaseDate,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'author': author,
    'rating': rating,
    'ratingCount': ratingCount,
    'ratingText': ratingText,
    'contentLimit': contentLimit,
    'contentRating': contentRating,
    'restricted': restricted,
    'summary': summary,
    'externalRatings': externalRatings.map((item) => item.toJson()).toList(),
    'playtimes': playtimes.map((item) => item.toJson()).toList(),
    'tagStats': tagStats.map((item) => item.toJson()).toList(),
    'resourceTypes': resourceTypes,
    'resourcePlatforms': resourcePlatforms,
    'resourceLanguages': resourceLanguages,
    'viewCount': viewCount,
    'likeCount': likeCount,
    'favoriteCount': favoriteCount,
    'links': links.map((item) => item.toJson()).toList(),
    'kungalId': kungalId,
    'sources': sources.map((item) => item.toJson()).toList(),
  };
}

String workKey(Work work) {
  final title = normalizeTitle(work.bestTitle);
  final year = work.year ?? '';
  if (title.isNotEmpty) {
    return year.isEmpty ? 'w:$title' : 'w:$title:$year';
  }
  if (work.sources.isNotEmpty) {
    final first = work.sources.first;
    return 'w:${first.source}:${first.id}';
  }
  return 'w:${work.id}';
}

void mergeInto(Work target, Work incoming) {
  if (target.title.trim().isEmpty && incoming.title.trim().isNotEmpty) {
    target.title = incoming.title;
  }
  if (target.titleZh.trim().isEmpty && incoming.titleZh.trim().isNotEmpty) {
    target.titleZh = incoming.titleZh;
  }
  if (target.titleOrig.trim().isEmpty && incoming.titleOrig.trim().isNotEmpty) {
    target.titleOrig = incoming.titleOrig;
  }
  if (target.source.isEmpty) target.source = incoming.source;
  if (target.id.isEmpty) target.id = incoming.id;
  if (target.cover.isEmpty) target.cover = incoming.cover;
  if (target.coverSfw.isEmpty) target.coverSfw = incoming.coverSfw;
  if (target.banner.isEmpty) target.banner = incoming.banner;
  if (target.company.isEmpty) target.company = incoming.company;
  if (target.medium.isEmpty) target.medium = incoming.medium;
  if (target.releaseDate.isEmpty) target.releaseDate = incoming.releaseDate;
  if (target.createdAt.isEmpty) target.createdAt = incoming.createdAt;
  if (target.updatedAt.isEmpty) target.updatedAt = incoming.updatedAt;
  if (target.author.isEmpty) target.author = incoming.author;
  if (target.summary.isEmpty) target.summary = incoming.summary;
  if (target.contentLimit.isEmpty) target.contentLimit = incoming.contentLimit;
  if (target.contentRating.isEmpty) {
    target.contentRating = incoming.contentRating;
  }
  if (incoming.cover.isNotEmpty &&
      target.cover.isNotEmpty &&
      incoming.source == 'nextmoe' &&
      target.source != 'nextmoe') {
    target.cover = incoming.cover;
    target.coverSfw = incoming.coverSfw;
    target.source = incoming.source;
    target.id = incoming.id;
  }
  final incomingKungal = incoming.source == 'kungal';
  if ((target.rating == null || incomingKungal) && incoming.rating != null) {
    target.rating = incoming.rating;
    target.ratingCount = incoming.ratingCount;
    target.ratingText = incoming.ratingText;
  } else if (target.ratingCount == 0 && incoming.ratingCount > 0) {
    target.ratingCount = incoming.ratingCount;
  }
  if (target.kungalId.isEmpty && incoming.kungalId.isNotEmpty) {
    target.kungalId = incoming.kungalId;
  }
  target.restricted = target.restricted || incoming.restricted;
  target.tags = uniqueStrings([...target.tags, ...incoming.tags])
      .take(8)
      .toList();
  target.aliases = uniqueStrings([...target.aliases, ...incoming.aliases]);
  final ratingMap = <String, ExternalRating>{
    for (final item in target.externalRatings) item.site: item,
  };
  for (final item in incoming.externalRatings) {
    final current = ratingMap[item.site];
    if (current == null || item.voteCount >= current.voteCount) {
      ratingMap[item.site] = item;
    }
  }
  target.externalRatings = ratingMap.values.toList();
  final playtimeMap = <String, PlaytimeStat>{
    for (final item in target.playtimes) item.site: item,
  };
  for (final item in incoming.playtimes) {
    final current = playtimeMap[item.site];
    if (current == null || item.voteCount >= current.voteCount) {
      playtimeMap[item.site] = item;
    }
  }
  target.playtimes = playtimeMap.values.toList();
  final tagStatMap = <String, TagCount>{
    for (final item in target.tagStats) item.name: item,
  };
  for (final item in incoming.tagStats) {
    final current = tagStatMap[item.name];
    if (current == null || item.count > current.count) {
      tagStatMap[item.name] = item;
    }
  }
  target.tagStats = tagStatMap.values.toList();
  target.resourceTypes = uniqueStrings([
    ...target.resourceTypes,
    ...incoming.resourceTypes,
  ]);
  target.resourcePlatforms = uniqueStrings([
    ...target.resourcePlatforms,
    ...incoming.resourcePlatforms,
  ]);
  target.resourceLanguages = uniqueStrings([
    ...target.resourceLanguages,
    ...incoming.resourceLanguages,
  ]);
  target.viewCount = target.viewCount > incoming.viewCount
      ? target.viewCount
      : incoming.viewCount;
  target.likeCount = target.likeCount > incoming.likeCount
      ? target.likeCount
      : incoming.likeCount;
  target.favoriteCount = target.favoriteCount > incoming.favoriteCount
      ? target.favoriteCount
      : incoming.favoriteCount;
  final linkMap = <String, WorkLink>{
    for (final item in target.links) item.url: item,
  };
  for (final item in incoming.links) {
    if (item.url.isNotEmpty) linkMap[item.url] = item;
  }
  target.links = linkMap.values.toList();
  final sources = <SourceRef>[...target.sources, ...incoming.sources];
  final seen = <String>{};
  target.sources = sources
      .where((item) => seen.add('${item.source}:${item.id}'))
      .where((item) => item.source.isNotEmpty && item.id.isNotEmpty)
      .toList();
}

List<Work> mergeWorks(Iterable<Work> works) {
  final map = <String, Work>{};
  final order = <String>[];
  for (final work in works) {
    final key = workKey(work);
    if (key.isEmpty) continue;
    final current = map[key];
    if (current == null) {
      map[key] = work;
      order.add(key);
    } else {
      mergeInto(current, work);
    }
  }
  return order.map((key) => map[key]!).toList();
}

List<String> workTitleCandidates(Work work) =>
    uniqueStrings([work.title, work.titleZh, work.titleOrig, ...work.aliases])
        .where((title) => normalizeTitle(title).isNotEmpty)
        .toList();

int workMatchScore(Work query, Work candidate) {
  final queryTitles = workTitleCandidates(query).map(normalizeTitle).toList();
  final candidateTitles = workTitleCandidates(candidate)
      .map(normalizeTitle)
      .toList();
  var score = 0;
  for (final left in queryTitles) {
    for (final right in candidateTitles) {
      if (left.isEmpty || right.isEmpty) continue;
      if (left == right) {
        if (score < 100) score = 100;
        continue;
      }
      final shorter = left.length < right.length ? left : right;
      if (shorter.length >= 3 &&
          (left.contains(right) || right.contains(left))) {
        if (score < 60) score = 60;
      }
    }
  }
  if (score == 0) return 0;
  if (query.year != null && candidate.year == query.year) score += 5;
  if (query.id.isNotEmpty && query.id == candidate.id) score += 3;
  return score;
}

Work? bestWorkMatch(
  Work query,
  Iterable<Work> candidates, {
  String preferSource = '',
}) {
  Work? best;
  var bestScore = 0;
  for (final candidate in candidates) {
    var score = workMatchScore(query, candidate);
    if (score == 0) continue;
    if (preferSource.isNotEmpty && candidate.source == preferSource)
      score += 10;
    if (score > bestScore) {
      best = candidate;
      bestScore = score;
    }
  }
  return bestScore >= 50 ? best : null;
}

class HistoryItem {
  HistoryItem({required this.query, required this.mode, required this.at});

  final String query;
  final String mode;
  final DateTime at;

  factory HistoryItem.fromJson(dynamic raw) {
    if (raw is! Map) {
      return HistoryItem(
        query: '',
        mode: 'works',
        at: DateTime.fromMillisecondsSinceEpoch(0),
      );
    }
    return HistoryItem(
      query: (raw['query'] ?? '').toString(),
      mode: (raw['mode'] ?? 'works').toString(),
      at:
          DateTime.tryParse((raw['at'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Map<String, dynamic> toJson() => {
    'query': query,
    'mode': mode,
    'at': at.toIso8601String(),
  };
}

String encodeJson(dynamic value) => jsonEncode(value);
