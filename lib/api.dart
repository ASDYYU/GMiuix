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
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';
import 'kungal.dart';
import 'resource.dart'
    show
        ResourceGroup,
        ResourceItem,
        ResourceSearchState,
        gmiuixUserAgent,
        htmlToPlainText;

class ApiException implements Exception {
  ApiException(this.message, {this.source = '', this.status = 0});

  final String message;
  final String source;
  final int status;

  @override
  String toString() => message;
}

class _SearchGalParser {
  int total = 0;
  int completed = 0;
  bool done = false;
  final List<ResourceGroup> groups = [];

  void _takeGroup(dynamic raw) {
    if (raw is! Map) return;
    final name = (raw['name'] ?? '').toString();
    if (name.isEmpty) return;
    final tags = ((raw['tags'] as List?) ?? const [])
        .map((item) => item.toString())
        .toList();
    final items = <ResourceItem>[];
    for (final item in (raw['items'] as List?) ?? const []) {
      if (item is! Map) continue;
      final itemName = (item['name'] ?? '').toString();
      final url = (item['url'] ?? '').toString();
      if (itemName.isEmpty || url.isEmpty) continue;
      items.add(ResourceItem(name: itemName, url: url));
    }
    final group = ResourceGroup(
      name: name,
      color: (raw['color'] ?? '').toString(),
      tags: tags,
      items: items,
      error: (raw['error'] ?? '').toString(),
    );
    final index = groups.indexWhere((item) => item.name == group.name);
    if (index >= 0) {
      groups[index] = group;
    } else {
      groups.add(group);
    }
  }

  void feed(String line) {
    var text = line.trim();
    if (text.startsWith('data:')) text = text.substring(5).trim();
    if (text.isEmpty || text.startsWith(':') || text == '[DONE]') return;
    dynamic decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      return;
    }
    if (decoded is! Map) return;
    if (decoded['total'] != null) {
      total = int.tryParse(decoded['total'].toString()) ?? total;
    }
    final progress = decoded['progress'];
    if (progress is Map) {
      if (progress['total'] != null) {
        total = int.tryParse(progress['total'].toString()) ?? total;
      }
      if (progress['completed'] != null) {
        completed = int.tryParse(progress['completed'].toString()) ?? completed;
      }
    }
    final result = decoded['result'];
    if (result is Map) {
      if (result['name'] != null) {
        _takeGroup(result);
      } else {
        for (final value in result.values) {
          _takeGroup(value);
        }
      }
    }
    if (decoded['done'] == true) done = true;
  }

  ResourceSearchState state({
    required String query,
    required bool loading,
    bool finished = false,
    String error = '',
  }) {
    return ResourceSearchState(
      query: query,
      loading: loading,
      total: total,
      completed: completed,
      done: finished || done,
      error: error,
      groups: groups
          .map(
            (item) => item.copyWith(
              items: List<ResourceItem>.from(item.items),
              error: item.error,
            ),
          )
          .toList(),
    );
  }
}

class GmiuixApi {
  GmiuixApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  String? _ymgalToken;
  DateTime? _ymgalExpire;

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    'User-Agent': gmiuixUserAgent,
  };

  Future<dynamic> _json(Uri uri, {Map<String, String>? headers}) async {
    final response = await _client
        .get(uri, headers: {..._headers, ...?headers})
        .timeout(const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        'HTTP ' + response.statusCode.toString(),
        status: response.statusCode,
      );
    }
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw ApiException('返回内容不是 JSON', status: response.statusCode);
    }
  }

  Future<String> _text(Uri uri, {Map<String, String>? headers}) async {
    final response = await _client
        .get(uri, headers: {..._headers, ...?headers})
        .timeout(const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        'HTTP ' + response.statusCode.toString(),
        status: response.statusCode,
      );
    }
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  Future<List<Work>> nextmoeList({
    String keyword = '',
    int limit = 30,
    String tagId = '',
    String companyId = '',
    bool includeNsfw = true,
  }) async {
    final params = <String, String>{
      'limit': limit.toString(),
      'include': 'covers,companies,tags,ratings,titles',
      'nsfw': includeNsfw ? 'true' : 'false',
    };
    if (keyword.trim().isNotEmpty) params['q'] = keyword.trim();
    if (tagId.isNotEmpty) params['tag_id'] = tagId;
    if (companyId.isNotEmpty) params['company_id'] = companyId;
    final uri = Uri.https('api.nextmoe.dev', '/v2/catalog/works', params);
    final payload = await _json(uri);
    final items = payload is Map && payload['items'] is List
        ? payload['items'] as List
        : const [];
    return items
        .whereType<Map>()
        .map((item) => Work.nextmoe(Map<String, dynamic>.from(item)))
        .where((work) => work.id.isNotEmpty && work.bestTitle.isNotEmpty)
        .toList();
  }

  Future<Work?> nextmoeDetail(String id) async {
    final uri = Uri.https(
      'api.nextmoe.dev',
      '/v2/catalog/works/' + Uri.encodeComponent(id),
      {
        'include': 'covers,companies,tags,releases,ratings,titles,credits',
        'nsfw': 'true',
      },
    );
    final payload = await _json(uri);
    Map? data;
    if (payload is Map) {
      if (payload['id'] != null) {
        data = payload;
      } else if (payload['item'] is Map) {
        data = payload['item'] as Map;
      } else if (payload['data'] is Map) {
        data = payload['data'] as Map;
      }
    }
    if (data == null) return null;
    return Work.nextmoe(Map<String, dynamic>.from(data));
  }

  Future<String> _getYmgalToken({bool force = false}) async {
    if (!force &&
        _ymgalToken != null &&
        _ymgalExpire != null &&
        DateTime.now().isBefore(_ymgalExpire!)) {
      return _ymgalToken!;
    }
    final response = await _client
        .post(
          Uri.parse('https://www.ymgal.games/oauth/token'),
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded',
            'Accept': 'application/json',
            'User-Agent': gmiuixUserAgent,
          },
          body: 'grant_type=client_credentials&client_id=ymgal&client_secret=luna0327',
        )
        .timeout(const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        '月幕令牌请求 HTTP ' + response.statusCode.toString(),
        source: 'ymgal',
        status: response.statusCode,
      );
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map || decoded['access_token'] == null) {
      throw ApiException('月幕令牌为空', source: 'ymgal');
    }
    _ymgalToken = decoded['access_token'].toString();
    final seconds =
        int.tryParse((decoded['expires_in'] ?? 300).toString()) ?? 300;
    _ymgalExpire = DateTime.now().add(
      Duration(seconds: seconds > 60 ? seconds - 60 : 30),
    );
    return _ymgalToken!;
  }

  Future<dynamic> _ymgalRequest(
    Map<String, String> params, {
    String path = '/open/archive/search-game',
  }) async {
    Future<dynamic> once(String token) async {
      final uri = Uri.https('www.ymgal.games', path, params);
      final response = await _client
          .get(
            uri,
            headers: {
              'Authorization': 'Bearer ' + token,
              'version': '1',
              'Accept': 'application/json;charset=utf-8',
              'User-Agent': gmiuixUserAgent,
            },
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          '月幕 HTTP ' + response.statusCode.toString(),
          source: 'ymgal',
          status: response.statusCode,
        );
      }
      try {
        return jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        throw ApiException('月幕返回内容不是 JSON', source: 'ymgal');
      }
    }

    var token = await _getYmgalToken();
    dynamic data;
    try {
      data = await once(token);
      if (data is Map && data['success'] == true) return data;
    } catch (_) {
      rethrow;
    }
    _ymgalToken = '';
    token = await _getYmgalToken(force: true);
    data = await once(token);
    if (data is Map && data['success'] == true) return data;
    throw ApiException(
      data is Map ? (data['msg'] ?? '月幕接口返回失败').toString() : '月幕接口返回失败',
      source: 'ymgal',
    );
  }

  Future<List<Work>> ymgalSearch(String keyword) async {
    final data = await _ymgalRequest({
      'mode': 'list',
      'keyword': keyword.trim(),
      'pageNum': '1',
      'pageSize': '20',
    });
    final rows = data is Map
        ? (((data['data'] is Map ? data['data']['result'] : null) as List?) ??
              const [])
        : const [];
    return rows
        .whereType<Map>()
        .map((item) => Work.ymgal(Map<String, dynamic>.from(item)))
        .where((work) => work.id.isNotEmpty && work.bestTitle.isNotEmpty)
        .toList();
  }

  Future<Work?> ymgalDetail(String gid) async {
    final data = await _ymgalRequest({'gid': gid}, path: '/open/archive');
    Map? game;
    if (data is Map && data['data'] is Map) {
      final inner = data['data'] as Map;
      if (inner['game'] is Map) {
        game = inner['game'] as Map;
      } else if (inner['name'] != null || inner['id'] != null) {
        game = inner;
      }
    }
    if (game == null) return null;
    return Work.ymgal(Map<String, dynamic>.from(game));
  }

  Uri _kungalUri(String path, [Map<String, String>? query]) =>
      Uri.https('www.kungal.com', '/api/v1$path', query);

  List<Map<String, dynamic>> _itemsOf(dynamic payload) {
    if (payload is Map) {
      final items = payload['items'];
      if (items is List) {
        return items
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
    }
    return const [];
  }

  Future<List<Map<String, dynamic>>> _kungalPaged(
    String path,
    Map<String, String> query, {
    int limit = 100,
    int maxPages = 20,
  }) async {
    final all = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (var page = 1; page <= maxPages; page++) {
      dynamic payload;
      try {
        payload = await _json(
          _kungalUri(path, {
            ...query,
            'limit': limit.toString(),
            'page': page.toString(),
          }),
        );
      } catch (_) {
        if (page == 1) rethrow;
        break;
      }
      final items = _itemsOf(payload);
      if (items.isEmpty) break;
      for (final item in items) {
        final id = (item['id'] ?? '').toString();
        final key = id.isNotEmpty ? id : jsonEncode(item);
        if (seen.add(key)) all.add(item);
      }
      final total = payload is Map && payload['total'] is num
          ? (payload['total'] as num).toInt()
          : null;
      if (total != null && all.length >= total) break;
      if (items.length < limit) break;
    }
    return all;
  }

  Future<dynamic> _kungalPost(Uri uri) async {
    final response = await _client
        .post(uri, headers: {..._headers})
        .timeout(const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        '鲲站 HTTP ' + response.statusCode.toString(),
        source: 'kungal',
        status: response.statusCode,
      );
    }
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw ApiException('鲲站返回内容不是 JSON', source: 'kungal');
    }
  }

  Future<List<Work>> kungalSearch(
    String keyword, {
    int limit = 10,
    bool includeNsfw = true,
  }) async {
    final query = keyword.trim();
    if (query.isEmpty) return const [];
    final payload = await _json(
      _kungalUri('/search/works', {
        'q': query,
        'limit': limit.toString(),
        'include_nsfw': includeNsfw ? 'true' : 'false',
      }),
    );
    return _itemsOf(payload)
        .map(Work.kungal)
        .where((work) => work.id.isNotEmpty && work.bestTitle.isNotEmpty)
        .toList();
  }

  Future<Work?> kungalDetail(String id, {bool includeNsfw = true}) async {
    final payload = await _json(
      _kungalUri('/works/$id', {
        'include_nsfw': includeNsfw ? 'true' : 'false',
      }),
    );
    Map? data;
    if (payload is Map) {
      if (payload['id'] != null) {
        data = payload;
      } else if (payload['item'] is Map) {
        data = payload['item'] as Map;
      } else if (payload['data'] is Map) {
        data = payload['data'] as Map;
      }
    }
    if (data == null) return null;
    return Work.kungal(Map<String, dynamic>.from(data));
  }

  String _simplifiedTitle(String value) {
    var text = value
        .replaceAll(RegExp(r'【[^】]*】'), ' ')
        .replaceAll(RegExp(r'\[[^\]]*\]'), ' ')
        .trim();
    final parts = text
        .split(RegExp(r'[\s|｜/—\-]+'))
        .map((part) => part.trim())
        .where((part) => part.length >= 2)
        .toList();
    if (parts.isEmpty) return text;
    parts.sort((a, b) => b.length.compareTo(a.length));
    return parts.first;
  }

  Future<Work?> kungalForWork(Work work, {bool includeNsfw = true}) async {
    final ids = <String>[];
    void addId(String value) {
      final id = value.trim();
      if (id.isNotEmpty && !ids.contains(id)) ids.add(id);
    }

    addId(work.kungalId);
    for (final source in work.sources) {
      if (source.source == 'kungal') addId(source.id);
      if (source.source == 'nextmoe') addId(source.id);
    }
    for (final id in ids) {
      try {
        final detail = await kungalDetail(id, includeNsfw: includeNsfw);
        if (detail != null && workMatchScore(work, detail) > 0) {
          return detail;
        }
      } catch (_) {
        // The id may not exist on this source; fall back to a title search.
      }
    }
    final queries = <String>[];
    void addQuery(String value) {
      final query = value.trim();
      if (query.isNotEmpty && !queries.contains(query)) queries.add(query);
    }

    for (final title in workTitleCandidates(work)) {
      addQuery(title);
    }
    for (final title in workTitleCandidates(work)) {
      addQuery(_simplifiedTitle(title));
    }
    for (final query in queries.take(4)) {
      try {
        final candidates = await kungalSearch(
          query,
          limit: 10,
          includeNsfw: includeNsfw,
        );
        final match = bestWorkMatch(work, candidates, preferSource: 'kungal');
        if (match == null) continue;
        final detail = await kungalDetail(match.id, includeNsfw: includeNsfw);
        if (detail != null) return detail;
      } catch (_) {
        // Keep trying other titles; the caller still has NextMoe/yMgal data.
      }
    }
    return null;
  }

  Future<List<KungalResource>> kungalResources(String workId) async {
    final futures = <Future<dynamic>>[
      _kungalPaged('/works/$workId/resources', {'include_nsfw': 'true'}),
      _json(_kungalUri('/works/$workId/letmoe-resources')),
      _json(_kungalUri('/works/$workId/moyu-patches')),
    ];
    final payloads = <dynamic>[];
    for (final future in futures) {
      try {
        payloads.add(await future);
      } catch (_) {
        payloads.add(null);
      }
    }
    if (payloads.every((payload) => payload == null)) {
      throw ApiException('鲲站资源接口请求失败', source: 'kungal');
    }
    final resources = <KungalResource>[];
    final forumItems = payloads[0] is List
        ? (payloads[0] as List)
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
        : const <Map<String, dynamic>>[];
    for (final item in forumItems) {
      resources.add(KungalResource.fromForum(item));
    }
    for (final item in _itemsOf(payloads[1])) {
      resources.add(KungalResource.fromLetmoe(item));
    }
    for (final wrapper in _itemsOf(payloads[2])) {
      final parentUrl = (wrapper['web_url'] ?? '').toString();
      final children = wrapper['resources'];
      if (children is! List) continue;
      for (final child in children.whereType<Map>()) {
        final flat = Map<String, dynamic>.from(child);
        if ((flat['web_url'] ?? '').toString().isEmpty) {
          flat['web_url'] = parentUrl;
        }
        resources.add(KungalResource.fromMoyu(flat));
      }
    }
    resources.sort((a, b) {
      final byDownloads = b.downloadCount.compareTo(a.downloadCount);
      if (byDownloads != 0) return byDownloads;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return resources;
  }

  Future<List<WorkRating>> kungalRatings(
    String workId, {
    int limit = 100,
    bool includeNsfw = true,
  }) async {
    final items = await _kungalPaged('/ratings', {
      'work_id': workId,
      'include_nsfw': includeNsfw ? 'true' : 'false',
    }, limit: limit);
    return items.map(WorkRating.fromJson).toList();
  }

  Future<List<KungalQuiz>> kungalQuizzes(
    String workId, {
    int limit = 100,
    bool includeNsfw = true,
  }) async {
    final items = await _kungalPaged('/quizzes', {
      'work_id': workId,
      'include_nsfw': includeNsfw ? 'true' : 'false',
    }, limit: limit);
    return items.map(KungalQuiz.fromJson).toList();
  }

  Future<KungalDownload> kungalDownload(KungalResource resource) async {
    if (resource.source == 'moyu') {
      var directUrl = '';
      if (resource.webUrl.isNotEmpty) {
        try {
          final markup = await _text(
            Uri.parse(resource.webUrl),
            headers: const {'Accept': 'text/html,application/xhtml+xml'},
          );
          directUrl = kungalExtractMoyuDownloadUrl(markup);
        } catch (_) {
          directUrl = '';
        }
      }
      return KungalDownload.fromMoyu(resource.webUrl, directUrl: directUrl);
    }
    if (resource.source == 'forum') {
      final payload = await _kungalPost(
        _kungalUri('/galgame-resources/${resource.id}/downloads'),
      );
      return KungalDownload.fromForum(payload, providers: resource.providers);
    }
    if (resource.source == 'letmoe') {
      final payload = await _kungalPost(
        _kungalUri('/letmoe-resources/${resource.id}/downloads'),
      );
      return KungalDownload.fromLetmoe(payload);
    }
    throw ApiException('不支持的资源来源', source: 'kungal');
  }

  Future<List<Work>> searchWorks(
    String keyword, {
    bool includeNsfw = true,
  }) async {
    Future<List<Work>> safe(Future<List<Work>> future) async {
      try {
        return await future;
      } catch (_) {
        return <Work>[];
      }
    }

    final results = await Future.wait<List<Work>>([
      safe(nextmoeList(keyword: keyword, limit: 20, includeNsfw: includeNsfw)),
      safe(ymgalSearch(keyword)),
      safe(kungalSearch(keyword, limit: 20, includeNsfw: includeNsfw)),
    ]);
    final merged = mergeWorks(results.expand((list) => list));
    return merged;
  }

  Future<List<Map<String, dynamic>>> nextmoeTags({
    int limit = 100,
    bool includeNsfw = true,
  }) async {
    final uri = Uri.https('api.nextmoe.dev', '/v2/catalog/tags', {
      'limit': limit.toString(),
      'sort': 'work_count',
      'has_works': 'true',
      'nsfw': includeNsfw ? 'true' : 'false',
    });
    final payload = await _json(uri);
    final items = payload is Map && payload['items'] is List
        ? payload['items'] as List
        : const [];
    return items
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<List<Map<String, dynamic>>> nextmoeCompanies({
    int limit = 100,
    bool includeNsfw = true,
  }) async {
    final uri = Uri.https('api.nextmoe.dev', '/v2/catalog/companies', {
      'limit': limit.toString(),
      'has_works': 'true',
      'nsfw': includeNsfw ? 'true' : 'false',
    });
    final payload = await _json(uri);
    final items = payload is Map && payload['items'] is List
        ? payload['items'] as List
        : const [];
    return items
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<ResourceGroup> searchSakuGal(String query) async {
    final uri = Uri.parse(
      'https://game.sakugal.one/search/' + Uri.encodeComponent(query),
    );
    final response = await _client
        .get(
          uri,
          headers: {
            'Accept': 'text/html,application/xhtml+xml',
            'User-Agent': gmiuixUserAgent,
          },
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException('SakuGAL HTTP ' + response.statusCode.toString());
    }
    final html = utf8.decode(response.bodyBytes);
    final pattern = RegExp(
      r'<a\s+href="(https://game\.sakugal\.one/game/\d+)"[^>]*class="[^"]*card-title[^"]*"[^>]*>([\s\S]*?)</a>',
      caseSensitive: false,
    );
    final items = <ResourceItem>[];
    final seen = <String>{};
    for (final match in pattern.allMatches(html)) {
      if (items.length >= 30) break;
      final url = match.group(1)!;
      if (!seen.add(url)) continue;
      final name = htmlToPlainText(match.group(2) ?? '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (name.isEmpty) continue;
      items.add(ResourceItem(name: name, url: url));
    }
    return ResourceGroup(
      name: 'SakuGAL',
      color: 'pink',
      tags: const ['NoReq', 'SuDrive'],
      items: items,
    );
  }

  Stream<ResourceSearchState> searchResources(
    String query, {
    String line = 'auto',
    bool extras = true,
  }) async* {
    final servers = switch (line) {
      'netlify' => ['https://netlify.api.searchgal.top/gal'],
      '0721' => ['https://gal.0721ciallo.top/gal'],
      _ => [
        'https://netlify.api.searchgal.top/gal',
        'https://gal.0721ciallo.top/gal',
      ],
    };
    Future<ResourceGroup?> loadExtra() async {
      if (!extras) return null;
      try {
        return await searchSakuGal(query);
      } catch (_) {
        return null;
      }
    }

    final extraFuture = loadExtra();

    var attempted = 0;
    var lastError = '';
    var gotItems = false;
    _SearchGalParser? parser;

    for (final server in servers) {
      attempted += 1;
      parser = _SearchGalParser();
      try {
        final request = http.MultipartRequest('POST', Uri.parse(server));
        request.fields['game'] = query;
        request.headers.addAll({
          'Accept': 'text/event-stream, application/json, */*',
          'User-Agent': gmiuixUserAgent,
        });
        final streamed = await _client
            .send(request)
            .timeout(const Duration(seconds: 25));
        if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
          throw ApiException('HTTP ' + streamed.statusCode.toString());
        }
        await for (final rawLine
            in streamed.stream
                .transform(utf8.decoder)
                .transform(const LineSplitter())) {
          parser.feed(rawLine);
          yield parser.state(query: query, loading: true);
        }
        gotItems = parser.groups.any((group) => group.items.isNotEmpty);
        if (parser.done && gotItems) break;
        if (gotItems) break;
        lastError = '聚合接口提前结束';
      } catch (error) {
        lastError = error.toString();
      }
    }

    final extra = await extraFuture.timeout(
      const Duration(seconds: 3),
      onTimeout: () => null,
    );
    final resultParser = parser ?? _SearchGalParser();
    final groups = resultParser.groups
        .map(
          (item) => item.copyWith(
            items: List<ResourceItem>.from(item.items),
            error: item.error,
          ),
        )
        .toList();
    if (extra != null && (extra.items.isNotEmpty || extra.error.isNotEmpty)) {
      final index = groups.indexWhere((item) => item.name == extra.name);
      if (index < 0) {
        groups.add(extra);
      } else if (extra.items.isNotEmpty) {
        groups[index] = groups[index].copyWith(
          items: [
            ...groups[index].items,
            ...extra.items.where(
              (item) => !groups[index].items.any(
                (existing) => existing.url == item.url,
              ),
            ),
          ],
        );
      }
    }
    final hasItems = groups.any((group) => group.items.isNotEmpty);
    yield ResourceSearchState(
      query: query,
      loading: false,
      total: resultParser.total + (extras ? 1 : 0),
      completed: resultParser.completed + (extras ? 1 : 0),
      done: true,
      error: hasItems ? '' : (lastError.isEmpty ? '没有找到资源' : lastError),
      groups: groups,
    );
    if (attempted == 0) {
      throw ApiException('没有可用的聚合线路');
    }
  }

  void close() => _client.close();
}
