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

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'resource.dart' show ResourceSearchState;

class Store extends ChangeNotifier {
  Store(this._prefs) {
    _load();
  }

  static late Store instance;

  final SharedPreferences _prefs;

  String theme = 'system';
  String coverRatio = '2:3';
  String contentRating = 'all';
  String line = 'auto';
  List<Work> favorites = [];
  List<HistoryItem> history = [];

  List<Work>? homeWorks;
  DateTime? homeAt;
  final Map<String, List<Work>> _worksCache = {};
  final Map<String, ResourceSearchState> _resourceCache = {};

  void _load() {
    theme = _prefs.getString('theme') ?? 'system';
    final savedRating = _prefs.getString('contentRating');
    final legacyAdult = _prefs.getBool('showAdult');
    contentRating =
        savedRating ??
        (legacyAdult == null ? 'all' : (legacyAdult ? 'all' : 'sfw'));
    if (!const ['sfw', 'nsfw', 'all'].contains(contentRating)) {
      contentRating = 'all';
    }
    coverRatio = _prefs.getString('coverRatio') ?? '2:3';
    if (!const ['16:9', '2:3'].contains(coverRatio)) coverRatio = '2:3';
    line = _prefs.getString('line') ?? 'auto';
    favorites = _decodeList(_prefs.getString('favorites'))
        .map(Work.fromJson)
        .where((work) => work.bestTitle.isNotEmpty)
        .toList();
    history = _decodeList(_prefs.getString('history'))
        .map(HistoryItem.fromJson)
        .where((item) => item.query.isNotEmpty)
        .toList();
  }

  List<dynamic> _decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      return decoded is List ? decoded : const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveFavorites() async {
    await _prefs.setString(
      'favorites',
      jsonEncode(favorites.map((work) => work.toJson()).toList()),
    );
  }

  Future<void> _saveHistory() async {
    await _prefs.setString(
      'history',
      jsonEncode(history.map((item) => item.toJson()).toList()),
    );
  }

  void setTheme(String value) {
    theme = value;
    _prefs.setString('theme', value);
    notifyListeners();
  }

  bool get showAdult => contentRating != 'sfw';

  double get coverAspect => coverRatio == '16:9' ? 16 / 9 : 2 / 3;

  String get contentRatingLabel {
    if (contentRating == 'sfw') return '仅 SFW';
    if (contentRating == 'nsfw') return '仅 NSFW';
    return '全部';
  }

  bool shows(Work work) {
    if (contentRating == 'sfw') return !work.isAdultWork;
    if (contentRating == 'nsfw') return work.isAdultWork;
    return true;
  }

  List<Work> filterWorks(Iterable<Work> works) {
    return works.where(shows).toList();
  }

  void setShowAdult(bool value) {
    setContentRating(value ? 'all' : 'sfw');
  }

  void setContentRating(String value) {
    if (value == contentRating) return;
    contentRating = const ['sfw', 'nsfw', 'all'].contains(value)
        ? value
        : 'all';
    _prefs.setString('contentRating', contentRating);
    _prefs.setBool('showAdult', contentRating != 'sfw');
    _worksCache.clear();
    homeWorks = null;
    homeAt = null;
    notifyListeners();
  }

  void setCoverRatio(String value) {
    if (value == coverRatio) return;
    coverRatio = value == '16:9' ? '16:9' : '2:3';
    _prefs.setString('coverRatio', coverRatio);
    notifyListeners();
  }

  void setLine(String value) {
    line = value;
    _prefs.setString('line', value);
    notifyListeners();
  }

  bool isFavorite(Work work) {
    final key = workKey(work);
    return favorites.any((item) => workKey(item) == key);
  }

  Future<void> toggleFavorite(Work work) async {
    final key = workKey(work);
    final index = favorites.indexWhere((item) => workKey(item) == key);
    if (index >= 0) {
      favorites.removeAt(index);
    } else {
      favorites.insert(0, work);
    }
    await _saveFavorites();
    notifyListeners();
  }

  Future<void> replaceFavorite(String oldKey, Work work) async {
    final index = favorites.indexWhere((item) => workKey(item) == oldKey);
    if (index < 0) return;
    favorites[index] = work;
    await _saveFavorites();
    notifyListeners();
  }

  Future<void> addHistory(String query, String mode) async {
    final text = query.trim();
    if (text.isEmpty) return;
    history.removeWhere((item) => item.query == text && item.mode == mode);
    history.insert(0, HistoryItem(query: text, mode: mode, at: DateTime.now()));
    if (history.length > 40) history = history.sublist(0, 40);
    await _saveHistory();
    notifyListeners();
  }

  Future<void> clearHistory() async {
    history = [];
    await _saveHistory();
    notifyListeners();
  }

  List<Work> cachedWorks(String query) {
    return _worksCache[query] ?? const [];
  }

  void cacheWorks(String query, List<Work> works) {
    _worksCache[query] = List<Work>.from(works);
  }

  ResourceSearchState? cachedResources(String query) => _resourceCache[query];

  void cacheResources(String query, ResourceSearchState state) {
    _resourceCache[query] = state;
  }

  void filterAdult() {}
}
