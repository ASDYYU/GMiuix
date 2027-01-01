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

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:search/api.dart';
import 'package:search/models.dart';
import 'package:search/native.dart';
import 'package:search/resource.dart';
import 'package:search/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('NextMoe 作品解析标题、评分、会社和成人标记', () {
    final work = Work.nextmoe({
      'id': 'w1',
      'display_name': 'Test Original',
      'latin': 'Test Latin',
      'localized': {'zh-Hans': '测试作品'},
      'release_date': '2024-05-01',
      'content_limit': 'sfw',
      'cover': {'url': 'https://example.com/cover.jpg'},
      'tags': [
        {'tag_kind': 'genre', 'display_name': '冒险'},
        {'tag_kind': 'meta', 'display_name': '不要'},
      ],
      'companies': [
        {'attribution_role': 'developer', 'display_name': '测试会社'},
      ],
      'ratings': [
        {'source': 'nextmoe', 'score': 86},
      ],
    });
    expect(work.title, '测试作品');
    expect(work.titleOrig, 'Test Original');
    expect(work.rating, 8.6);
    expect(work.ratingText, '★ 8.6');
    expect(work.company, '测试会社');
    expect(work.tags, ['冒险']);
    expect(work.isAdultWork, false);
    expect(work.sources.single.source, 'nextmoe');
    expect(work.year, '2024');
  });

  test('合并重复作品并保留来源', () {
    final first = Work.nextmoe({
      'id': 'a',
      'display_name': '同名作品',
      'release_date': '2024',
      'ratings': [
        {'source': 'nextmoe', 'score': 70},
      ],
    });
    final second = Work.nextmoe({
      'id': 'b',
      'display_name': '同名作品',
      'release_date': '2024',
      'cover': {'url': 'https://example.com/b.jpg'},
      'tags': [
        {'tag_kind': 'genre', 'display_name': '恋爱'},
      ],
    });
    final merged = mergeWorks([first, second]);
    expect(merged.length, 1);
    expect(merged.single.rating, 7.0);
    expect(merged.single.imageUrl, 'https://example.com/b.jpg');
    expect(merged.single.tags, ['恋爱']);
    expect(merged.single.sources.length, 2);
  });

  test('标题标点不参与去重', () {
    expect(normalizeTitle('千恋＊万花'), normalizeTitle('千恋万花'));
    expect(normalizeTitle('Senren * Banka'), normalizeTitle('Senren Banka'));
  });

  test('月幕详情解析简介、类型、会社和日期', () {
    final work = Work.ymgal({
      'id': 22374,
      'name': '千恋＊万花',
      'chineseName': '千恋万花',
      'introduction': '深山里的温泉小镇',
      'typeDesc': '恋爱冒险ADV',
      'orgName': 'ゆずソフト',
      'releaseDate': '2016-07-29',
      'mainImg': 'https://example.com/a.jpg',
      'restricted': true,
      'extensionName': [
        {'name': 'Senren * Banka'},
      ],
    });
    expect(work.summary, '深山里的温泉小镇');
    expect(work.tags, ['恋爱冒险ADV']);
    expect(work.company, 'ゆずソフト');
    expect(work.releaseDate, '2016-07-29');
    expect(work.aliases.contains('Senren * Banka'), true);
    expect(work.isAdultWork, true);
  });

  test('真红页面映射为直链，网盘标签只分百度和其它', () {
    expect(
      shinnkuDirectUrl('https://www.shinnku.com/files/foo/bar.7z'),
      'https://zd.shinnku.top/file/foo/bar.7z',
    );
    expect(netdiskKind('pan.baidu.com'), 'baidu');
    expect(netdiskKind('pan.quark.cn'), 'other');
    expect(netdiskKind('example.com'), '');
    expect(
      resourceMeta(name: '资源', url: 'https://pan.baidu.com/s/abc').kindLabel,
      '百度',
    );
    expect(
      resourceMeta(name: '资源', url: 'https://pan.quark.cn/s/abc').kindLabel,
      '其他',
    );
    expect(
      resourceMeta(name: '资源', url: 'magnet:?xt=urn:btih:abc').kindLabel,
      '磁力',
    );
    expect(
      resourceMeta(name: '游戏.7z', url: 'https://example.com/a.7z').kindLabel,
      '直链',
    );
  });

  test('下载文件名会去掉非法字符并保留扩展名', () {
    final name = downloadName(
      name: '测试/游戏:名称',
      url: 'https://example.com/download',
    );
    expect(name, '测试_游戏_名称');
    final withExt = downloadName(
      name: '测试游戏.7z',
      url: 'https://example.com/download',
    );
    expect(withExt, '测试游戏.7z');
    expect(
      downloadName(name: 'x', url: 'https://example.com/files/game.7z'),
      'game.7z',
    );
  });

  test('HTML 纯文本会去掉标签和实体', () {
    expect(htmlToPlainText('<div>你好&nbsp;<b>世界</b></div>'), '你好 世界');
  });

  test('直链预检拒绝网页、脚本、数据及空类型', () {
    expect(preflightContentTypeProblem('text/html; charset=utf-8'), isNotNull);
    expect(preflightContentTypeProblem('application/xhtml+xml'), isNotNull);
    expect(preflightContentTypeProblem('application/json'), isNotNull);
    expect(preflightContentTypeProblem('application/javascript'), isNotNull);
    expect(preflightContentTypeProblem('application/xml'), isNotNull);
    expect(preflightContentTypeProblem('text/plain'), isNotNull);
    expect(preflightContentTypeProblem(''), isNotNull);
    expect(preflightContentTypeProblem('application/octet-stream'), isNull);
    expect(preflightContentTypeProblem('application/zip'), isNull);
  });

  test('直链预检能从开头字节认出 HTML', () {
    expect(looksLikeHtmlBytes('  <!DOCTYPE html>'.codeUnits), isTrue);
    expect(looksLikeHtmlBytes('<html><body>'.codeUnits), isTrue);
    expect(looksLikeHtmlBytes([0xEF, 0xBB, 0xBF, 0x20, 0x3C, 0x68]), isTrue);
    expect(looksLikeHtmlBytes([0x50, 0x4B, 0x03, 0x04]), isFalse);
    expect(looksLikeHtmlBytes([0x52, 0x61, 0x72, 0x21]), isFalse);
    expect(looksLikeHtmlBytes('   '.codeUnits), isFalse);
    expect(looksLikeHtmlBytes(const []), isFalse);
  });

  test('NextMoe 解析别名、分类、收录时间与制作人员', () {
    final work = Work.nextmoe({
      'id': '218042',
      'display_name': '家で妹と二人きりのお留守番',
      'localized': {'zh-Hans': '和妹妹两个人看家'},
      'release_date': '2023-08-11',
      'medium': 'galgame',
      'created_at': '2024-05-01T00:00:00Z',
      'updated_at': '2024-06-02T03:04:05Z',
      'titles': [
        {'title': '和妹妹两个人看家 第一部', 'language': 'zh-Hans'},
        {'title': '每天和家里蹲妹妹一起的生活', 'language': 'zh-Hans'},
      ],
      'credits': [
        {
          'role_key': 'scenario',
          'role_name': '脚本',
          'credits': [
            {'display_name': '作者甲'},
            {
              'localized': {'zh-Hans': '作者乙'},
            },
          ],
        },
        {
          'role_key': 'illustration',
          'role_name': '插画',
          'credits': [
            {'display_name': '画师'},
          ],
        },
      ],
    });
    expect(work.aliases, contains('和妹妹两个人看家 第一部'));
    expect(work.aliases, contains('每天和家里蹲妹妹一起的生活'));
    expect(work.medium, 'galgame');
    expect(work.mediumLabel, 'Galgame');
    expect(work.createdAt, '2024-05-01T00:00:00Z');
    expect(work.updatedAt, '2024-06-02T03:04:05Z');
    expect(work.author, '脚本：作者甲、作者乙 / 插画：画师');
    expect(formatCnDateTime('2024-05-01T12:34:00'), '2024年5月1日 12:34');
  });

  test('月幕与下一萌同名作品合并时用下一萌封面并补齐资料', () {
    final ymgal = Work.ymgal({
      'id': 1,
      'name': '同名作品',
      'releaseDate': '2024-05-01',
      'mainImg': 'https://example.com/ymgal.jpg',
    });
    final nextmoe = Work.nextmoe({
      'id': 'n1',
      'display_name': '同名作品',
      'release_date': '2024-05-01',
      'medium': 'galgame',
      'cover': {'url': 'https://example.com/nextmoe.jpg'},
      'companies': [
        {'attribution_role': 'developer', 'display_name': '测试会社'},
      ],
      'credits': [
        {
          'role_key': 'scenario',
          'role_name': '脚本',
          'credits': [
            {'display_name': '作者甲'},
          ],
        },
      ],
    });
    final merged = mergeWorks([ymgal, nextmoe]);
    expect(merged.length, 1);
    expect(merged.single.imageUrl, 'https://example.com/nextmoe.jpg');
    expect(merged.single.source, 'nextmoe');
    expect(merged.single.company, '测试会社');
    expect(merged.single.medium, 'galgame');
    expect(merged.single.author, '脚本：作者甲');
    expect(merged.single.sources.length, 2);
  });

  test('旧版 R18 开关迁移为内容分级，并持久化封面比例', () async {
    SharedPreferences.setMockInitialValues({'showAdult': false});
    final prefs = await SharedPreferences.getInstance();
    final store = Store(prefs);
    expect(store.contentRating, 'sfw');
    expect(store.coverRatio, '2:3');
    final sfwWork = Work(title: '普通作品');
    final adultWork = Work(title: '成人作品', restricted: true);
    expect(store.filterWorks([sfwWork, adultWork]).length, 1);

    store.setContentRating('nsfw');
    expect(prefs.getString('contentRating'), 'nsfw');
    expect(prefs.getBool('showAdult'), true);
    expect(store.filterWorks([sfwWork, adultWork]).single.title, '成人作品');

    store.setContentRating('all');
    expect(store.filterWorks([sfwWork, adultWork]).length, 2);

    store.setCoverRatio('16:9');
    expect(store.coverRatio, '16:9');
    expect(prefs.getString('coverRatio'), '16:9');
    expect(store.coverAspect, closeTo(16 / 9, 0.0001));
    store.setCoverRatio('2:3');
    expect(store.coverAspect, closeTo(2 / 3, 0.0001));
  });

  test('未设置过内容分级时默认显示全部作品', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = Store(prefs);
    expect(store.contentRating, 'all');
    expect(store.contentRatingLabel, '全部');
    expect(store.shows(Work(title: '成人作品', restricted: true)), isTrue);
  });

  test('NextMoe 列表带上分级、别名标题与标签会社参数', () async {
    final requests = <Uri>[];
    final api = GmiuixApi(
      client: MockClient((request) async {
        requests.add(request.url);
        return http.Response.bytes(
          utf8.encode(jsonEncode({'items': []})),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    await api.nextmoeList(keyword: '和妹妹', tagId: 't1', companyId: 'c1');
    await api.nextmoeList(includeNsfw: false);
    final list = requests[0];
    expect(list.queryParameters['q'], '和妹妹');
    expect(list.queryParameters['nsfw'], 'true');
    expect(list.queryParameters['tag_id'], 't1');
    expect(list.queryParameters['company_id'], 'c1');
    expect(list.queryParameters['include'], contains('titles'));
    expect(requests[1].queryParameters['nsfw'], 'false');
    expect(requests[1].queryParameters.containsKey('q'), isFalse);
  });

  test('NextMoe 详情固定带 nsfw 与制作人员', () async {
    Uri? captured;
    final api = GmiuixApi(
      client: MockClient((request) async {
        captured = request.url;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'id': '218042',
              'display_name': '家で妹と二人きりのお留守番',
              'localized': {'zh-Hans': '和妹妹两个人看家'},
              'titles': [
                {'title': '和妹妹两个人看家 第一部'},
              ],
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final work = await api.nextmoeDetail('218042');
    expect(work, isNotNull);
    expect(work!.title, '和妹妹两个人看家');
    expect(work.aliases, contains('和妹妹两个人看家 第一部'));
    expect(captured!.queryParameters['nsfw'], 'true');
    expect(captured!.queryParameters['include'], contains('credits'));
    expect(captured!.queryParameters['include'], contains('titles'));
  });
}
