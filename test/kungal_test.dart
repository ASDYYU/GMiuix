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
import 'package:search/kungal.dart';
import 'package:search/models.dart';

Map<String, dynamic> _kungalWork() => {
  'id': 10,
  'display_name': '星空鉄道とシロの旅',
  'latin': 'Hoshitetsu',
  'localized': {
    'zh-Hans': {'value': '星空列车与白的旅行'},
    'en': {'value': 'The Starry Sky Train'},
  },
  'cover': {'url': 'https://example.com/cover.webp'},
  'banner': {'url': 'https://example.com/banner.webp'},
  'is_nsfw': false,
  'content_rating': 'all_ages',
  'release_date': '2020-12-30',
  'maker': {'display_name': 'Shiratamaco'},
  'rating_score': 8.5,
  'rating_count': 35,
  'view_count': 45396,
  'like_count': 45,
  'favorite_count': 235,
  'resource_types': ['game', 'patch', 'collection', 'ost', 'cg'],
  'resource_platforms': ['win', 'and', 'sw2'],
  'resource_languages': ['zh-cn'],
  'aliases': ['星シロ', 'Hoshishiro'],
  'tags': [
    {'display_name': '全年龄', 'tag_kind': 'meta', 'catalog_work_count': 2886},
    {'display_name': '猫耳', 'tag_kind': 'content', 'catalog_work_count': 481},
    {'display_name': '催泪', 'tag_kind': 'content', 'catalog_work_count': 102},
  ],
  'external_ratings': [
    {'site': 'vndb', 'rating_value': 8.02, 'vote_count': 529},
    {
      'site': 'bangumi',
      'rating_value': 7.4,
      'vote_count': 3680,
      'source_rank': 1593,
    },
    {'site': 'dlsite', 'rating_value': 4.88, 'vote_count': 294},
    {'site': 'erogamescape', 'rating_value': 82, 'vote_count': 325},
    {'site': 'nextmoe', 'rating_value': 8.54, 'vote_count': 35},
  ],
  'playtimes': [
    {'site': 'vndb', 'minutes': 536, 'vote_count': 102},
    {'site': 'erogamescape', 'minutes': 600, 'vote_count': 0},
    {'site': 'nextmoe', 'minutes': 534, 'vote_count': 14},
  ],
  'links': [
    {'site': 'vndb', 'url': 'https://vndb.org/v28297'},
    {'site': 'steam', 'url': 'https://store.steampowered.com/app/1567800'},
    {'site': 'official_site', 'url': 'https://dramaticcreate.com/shiro'},
  ],
  'dlsite': {
    'purchase_url': 'https://www.dlsite.com/maniax/work/=/product_id/RJ1.html',
  },
  'intros': [
    {'locale': 'en', 'value': 'English intro'},
    {'locale': 'zh-Hans', 'value': '# 故事\n\n这场旅程\\\n会在她的心中留下些什么呢'},
  ],
  'credits': [
    {
      'role_key': 'scenario',
      'display_name': '脚本',
      'people': [
        {'display_name': 'さかき傘'},
        {'display_name': '第二脚本'},
        {'display_name': '第三脚本'},
      ],
    },
  ],
};

void main() {
  test('鲲站详情解析多站评分、游玩时长、标签计数和资源徽章', () {
    final work = Work.kungal(_kungalWork());
    expect(work.title, '星空列车与白的旅行');
    expect(work.titleOrig, '星空鉄道とシロの旅');
    expect(work.aliases, contains('星シロ'));
    expect(work.company, 'Shiratamaco');
    expect(work.rating, 8.5);
    expect(work.ratingCount, 35);
    expect(work.viewCount, 45396);
    expect(work.likeCount, 45);
    expect(work.favoriteCount, 235);
    expect(work.resourceTypes, ['game', 'patch', 'collection', 'ost', 'cg']);
    expect(work.resourcePlatforms, ['win', 'and', 'sw2']);
    expect(work.resourceLanguages, ['zh-cn']);
    expect(work.tagStats.map((tag) => tag.name), ['全年龄', '猫耳', '催泪']);
    expect(work.tagStats[1].count, 481);
    expect(work.externalRatings.length, 5);
    expect(work.externalRatings[0].site, 'vndb');
    expect(work.externalRatings[0].value, 8.02);
    expect(work.externalRatings[0].voteCount, 529);
    expect(work.externalRatings[1].rank, 1593);
    expect(work.playtimes.length, 3);
    expect(work.playtimes[0].minutes, 536);
    expect(work.playtimes[0].voteCount, 102);
    expect(work.links.any((link) => link.site == 'steam'), true);
    expect(work.links.any((link) => link.url.contains('dlsite.com')), true);
    expect(work.summary, contains('# 故事'));
    expect(kungalPlainText(work.summary), '故事\n\n这场旅程\n会在她的心中留下些什么呢');
    expect(work.author, '脚本：さかき傘、第二脚本');
    expect(work.sources.single.source, 'kungal');
    expect(work.kungalId, '10');
  });

  test('多站评分格式化', () {
    expect(ratingSiteLabel('erogamescape'), '批评空间');
    expect(
      ratingValueText(const ExternalRating(site: 'vndb', value: 8.02)),
      '8.02/10',
    );
    expect(
      ratingValueText(const ExternalRating(site: 'dlsite', value: 4.88)),
      '4.88/5',
    );
    expect(
      ratingValueText(const ExternalRating(site: 'erogamescape', value: 82)),
      '82/100',
    );
    expect(formatPlaytime(534), '8小时54分钟');
    expect(formatPlaytime(600), '10小时');
  });

  test('NextMoe 与鲲站合并后保留多站评分并按站去重', () {
    final nextmoe = Work.nextmoe({
      'id': '10',
      'display_name': '星空鉄道とシロの旅',
      'localized': {
        'zh-Hans': {'value': '星空列车与白的旅行'},
      },
      'release_date': '2020-12-30',
      'ratings': [
        {'source': 'nextmoe', 'score': 8.54, 'vote_count': 35},
        {'source': 'vndb', 'score': 8.02, 'vote_count': 529},
      ],
      'tags': [
        {'tag_kind': 'content', 'display_name': '猫耳', 'work_count': 481},
        {'tag_kind': 'content', 'display_name': '催泪', 'work_count': 102},
      ],
    });
    final kungal = Work.kungal(_kungalWork());
    mergeInto(nextmoe, kungal);
    expect(nextmoe.rating, 8.5);
    expect(nextmoe.ratingCount, 35);
    final sites = nextmoe.externalRatings.map((entry) => entry.site).toList();
    expect(sites.toSet().length, sites.length);
    expect(
      sites,
      containsAll(['nextmoe', 'vndb', 'bangumi', 'dlsite', 'erogamescape']),
    );
    expect(nextmoe.playtimes.length, 3);
    expect(nextmoe.resourceTypes.length, 5);
    expect(nextmoe.kungalId, '10');
    expect(nextmoe.sources.length, 2);
    expect(nextmoe.links.length, 4);
    final restored = Work.fromJson(
      jsonDecode(jsonEncode(nextmoe.toJson())) as Map,
    );
    expect(restored.rating, 8.5);
    expect(restored.ratingCount, 35);
    expect(restored.externalRatings.length, 5);
    expect(restored.playtimes.length, 3);
    expect(restored.tagStats.length, 3);
    expect(restored.resourcePlatforms, ['win', 'and', 'sw2']);
    expect(restored.links.length, 4);
    expect(restored.kungalId, '10');
  });

  test('资源解析支持论坛、SakuGAL、Moyu 和下载地址', () {
    final forum = KungalResource.fromForum({
      'id': '6028',
      'title': '',
      'resource_type': 'game',
      'resource_platforms': ['and'],
      'resource_languages': ['zh-cn'],
      'size': '1.6 GB',
      'provider_names': ['夸克网盘'],
      'download_count': 2356,
      'content': {
        'object': 'document',
        'children': [
          {
            'object': 'paragraph',
            'children': [
              {'object': 'text', 'value': '采用了lz4'},
            ],
          },
        ],
      },
      'author': {'name': 'linzl24'},
      'state': 'valid',
    });
    expect(forum.title, '游戏本体 · 夸克网盘');
    expect(forum.typeLabel, '游戏本体');
    expect(forum.sizeLabel, '1.6 GB');
    expect(forum.content, '采用了lz4');
    expect(forum.author, 'linzl24');
    expect(forum.webUrl, 'https://www.kungal.com/galgame/resource/6028');
    expect(forum.isPatch, false);
    expect(forum.platforms, ['and']);
    expect(forum.runtimeLabels, ['安卓']);

    final letmoe = KungalResource.fromLetmoe({
      'id': '9215',
      'letmoe_type': 'game',
      'title': '星空列车与白的旅行 游戏本体',
      'platforms': ['win', 'and'],
      'languages': ['zh-cn'],
      'size': '3.18 GB',
      'providers': ['baidu', 'quark'],
      'download_count': 147,
      'web_url': 'https://www.letmoe.com/resource/9215',
      'note_markdown': '备注',
    });
    expect(letmoe.sourceLabel, 'SakuGAL');
    expect(letmoe.sizeLabel, '3.18 GB');
    expect(letmoe.providers, ['baidu', 'quark']);
    expect(letmoe.runtimeLabels, ['Win', '安卓']);

    final moyu = KungalResource.fromMoyu({
      'id': '388',
      'name': null,
      'typeKey': 'save',
      'types': ['save'],
      'platforms': ['windows'],
      'size': '0.001 MB',
      'storage': 's3',
      'download_count': 767,
      'note_markdown': '存档说明',
      'web_url': 'https://www.moyu.moe/resource/388',
    });
    expect(moyu.title, '存档');
    expect(moyu.sizeLabel, '0.001 MB');
    expect(moyu.isPatch, true);
    expect(moyu.providers, ['s3']);
    expect(moyu.webUrl, 'https://www.moyu.moe/resource/388');
    expect(moyu.content, '存档说明');
    expect(moyu.runtimeLabels, ['Win']);

    final forumDownload = KungalDownload.fromForum(
      {
        'download_urls': [
          'https://pan.quark.cn/s/a',
          'https://pan.quark.cn/s/b',
        ],
        'expired_download_urls': ['https://pan.quark.cn/s/b'],
        'extraction_code': 'wCsy, VNJG',
        'archive_password': 'secret',
      },
      providers: ['夸克网盘', '夸克网盘'],
    );
    expect(forumDownload.links.length, 2);
    expect(forumDownload.links[0].displayProvider, '夸克网盘');
    expect(forumDownload.links[1].expired, true);
    expect(forumDownload.extractionCode, 'wCsy, VNJG');
    expect(forumDownload.archivePassword, 'secret');

    final letmoeDownload = KungalDownload.fromLetmoe({
      'mirrors': [
        {
          'provider': 'quark',
          'url': 'https://pan.quark.cn/s/c',
          'is_primary': true,
          'extraction_code': '',
          'archive_password': '',
        },
        {
          'provider': 'baidu',
          'url': 'https://pan.baidu.com/s/d',
          'extraction_code': '9dw6',
          'is_primary': false,
        },
      ],
      'composites': [],
    });
    expect(letmoeDownload.links.length, 2);
    expect(letmoeDownload.links[0].isPrimary, true);
    expect(letmoeDownload.links[1].extractionCode, '9dw6');
    final moyuDownload = KungalDownload.fromMoyu(
      'https://www.moyu.moe/resource/388',
    );
    expect(moyuDownload.links.single.url, 'https://www.moyu.moe/resource/388');
  });

  test('运行时名称与 Moyu 直链提取', () {
    expect(kungalRuntimeLabel('native-win'), 'Win');
    expect(kungalRuntimeLabel('native-and'), '安卓');
    expect(kungalRuntimeLabel('kirikiroid2'), 'KRKR');
    expect(kungalRuntimeLabel('gamehub'), 'GameHub');
    final letmoe = KungalResource.fromLetmoe({
      'id': '9215',
      'letmoe_type': 'game',
      'platforms': ['win', 'and'],
      'runtimes': ['native-win', 'native-and', 'kirikiroid2'],
    });
    expect(letmoe.runtimeLabels, ['Win', '安卓', 'KRKR']);
    expect(letmoe.metaTypeLabels, ['Win', '安卓', 'KRKR']);
    final sw2 = KungalResource.fromForum({
      'id': '1',
      'resource_type': 'game',
      'resource_platforms': ['sw2'],
      'resource_runtimes': ['other'],
    });
    expect(sw2.metaTypeLabels, ['Switch 2', '其他']);
    const raw = '<a href="https://dl.imoe.uk/moyu/abc.zip">下载</a>';
    expect(
      kungalExtractMoyuDownloadUrl(raw),
      'https://dl.imoe.uk/moyu/abc.zip',
    );
    const escaped =
        r'https:\u002F\u002Foss.moyu.moe\u002Fpatch\u002F360\u002Fabc\u002Fzihe.zip';
    expect(
      kungalExtractMoyuDownloadUrl(escaped),
      'https://oss.moyu.moe/patch/360/abc/zihe.zip',
    );
    const external =
        '<a href="https://seiya-saiga.com/game/x.html">来源</a><a href="https://sagaoz.net/savedata/x.htm">存档</a>';
    expect(kungalExtractMoyuDownloadUrl(external), '');
    final withDirect = KungalDownload.fromMoyu(
      'https://www.moyu.moe/resource/388',
      directUrl: 'https://dl.imoe.uk/moyu/abc.zip',
    );
    expect(withDirect.links.length, 2);
    expect(withDirect.links.first.displayProvider, '直链下载');
    expect(withDirect.links.first.isPrimary, true);
    expect(withDirect.links.first.url, 'https://dl.imoe.uk/moyu/abc.zip');
    expect(withDirect.links.last.url, 'https://www.moyu.moe/resource/388');
    expect(withDirect.message, '');
  });

  test('评论与题库解析', () {
    final rating = WorkRating.fromJson({
      'id': '1004846',
      'author': {'name': 'Arama'},
      'overall': 9,
      'recommend': 'strong_yes',
      'play_status': 'done_all',
      'game_types': ['plot', 'moe'],
      'spoiler_level': 'none',
      'short_summary_text': '  这是一个「相互赠予」的故事\n\n然后....',
      'aspect_scores': {
        'art': 10,
        'story': 9,
        'music': 10,
        'character': 9,
        'route': 1,
        'system': 9,
        'voice': 10,
        'replay_value': 9,
      },
      'view_count': 55,
      'like_count': 2,
      'comment_count': 1,
      'created_at': '2026-12-16T14:40:41Z',
    });
    expect(rating.author, 'Arama');
    expect(rating.overall, 9);
    expect(rating.recommendLabel, '强烈推荐');
    expect(rating.playStatusLabel, '全线通关');
    expect(rating.text, contains('相互赠予'));
    expect(rating.aspectScores['art'], 10);
    expect(rating.aspectScores['route'], 1);
    expect(rating.viewCount, 55);

    final quiz = KungalQuiz.fromJson({
      'id': '77',
      'prompt': {
        'object': 'document',
        'children': [
          {
            'object': 'paragraph',
            'children': [
              {'object': 'text', 'value': '主角叫什么名字？'},
            ],
          },
        ],
      },
      'quiz_type': 'single_choice',
      'quiz_category': '剧情',
      'difficulty': 3,
      'author': {'name': '出题人'},
      'answer_count': 12,
      'correct_count': 5,
    });
    expect(quiz.prompt, '主角叫什么名字？');
    expect(quiz.answerCount, 12);
    expect(quiz.webUrl, 'https://www.kungal.com/galgame-quiz/77');
  });

  test('标题别名相似匹配', () {
    final query = Work(title: '星空列车与白的旅行 汉化补丁');
    final candidate = Work(title: '星空列车与白的旅行', releaseDate: '2020-12-30');
    expect(workMatchScore(query, candidate), greaterThanOrEqualTo(60));
    expect(bestWorkMatch(query, [candidate])?.title, '星空列车与白的旅行');
    final other = Work(title: '完全无关的作品');
    expect(bestWorkMatch(query, [other]), isNull);
  });
}
