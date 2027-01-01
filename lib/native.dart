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
import 'dart:io';

import 'package:flutter/services.dart';

import 'resource.dart' show gmiuixUserAgent;

class NativeBridge {
  static const MethodChannel _channel = MethodChannel(
    'com.gmiuix.search/native',
  );

  static Future<Map<String, dynamic>> download(
    String url,
    String filename,
  ) async {
    final result = await _channel.invokeMapMethod<String, dynamic>('download', {
      'url': url,
      'filename': filename,
    });
    return result ?? <String, dynamic>{'ok': false, 'message': '下载服务没有返回结果'};
  }

  static Future<bool> openExternal(String url) async {
    final result = await _channel.invokeMethod<bool>('openExternal', url);
    return result ?? false;
  }

  static Future<bool> openDownloads() async {
    final result = await _channel.invokeMethod<bool>('openDownloads');
    return result ?? false;
  }
}

class PreflightResult {
  PreflightResult({required this.ok, this.url = '', this.message = ''});

  final bool ok;
  final String url;
  final String message;
}

bool _isPrivateAddress(InternetAddress address) {
  final bytes = address.rawAddress;
  if (address.type == InternetAddressType.IPv4 && bytes.length == 4) {
    final a = bytes[0];
    final b = bytes[1];
    if (a == 0 || a == 10 || a == 127) return true;
    if (a == 169 && b == 254) return true;
    if (a == 172 && b >= 16 && b <= 31) return true;
    if (a == 192 && b == 168) return true;
    if (a == 100 && b >= 64 && b <= 127) return true;
    if (a == 198 && (b == 18 || b == 19)) return true;
    if (a >= 224) return true;
    if (a == 192 && b == 0) return true;
    if (a == 198 && b == 51) return true;
    if (a == 203 && b == 0 && bytes[2] == 113) return true;
    return false;
  }
  if (address.type == InternetAddressType.IPv6 && bytes.length == 16) {
    var loopback = true;
    for (final byte in bytes) {
      if (byte != 0) loopback = false;
    }
    if (loopback) return true;
    if ((bytes[0] & 0xfe) == 0xfc) return true;
    if (bytes[0] == 0xfe && (bytes[1] & 0xc0) == 0x80) return true;
    var mapped = true;
    for (var i = 0; i < 10; i++) {
      if (bytes[i] != 0) mapped = false;
    }
    if (mapped && bytes[10] == 0xff && bytes[11] == 0xff) {
      return _isPrivateAddress(
        InternetAddress.fromRawAddress(bytes.sublist(12)),
      );
    }
  }
  return false;
}

String? preflightContentTypeProblem(String contentType) {
  final lower = contentType.toLowerCase();
  if (lower.isEmpty) return '服务器没有返回文件类型';
  if (lower.startsWith('text/')) return '返回的是网页而不是文件';
  if (lower.contains('html') ||
      lower.contains('json') ||
      lower.contains('javascript') ||
      lower.contains('xml')) {
    return '返回的是网页而不是文件';
  }
  return null;
}

bool looksLikeHtmlBytes(List<int> bytes) {
  var index = 0;
  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    index = 3;
  }
  while (index < bytes.length &&
      (bytes[index] == 0x20 ||
          bytes[index] == 0x09 ||
          bytes[index] == 0x0A ||
          bytes[index] == 0x0D)) {
    index++;
  }
  return index < bytes.length && bytes[index] == 0x3C;
}

Future<PreflightResult> preflightDownload(String rawUrl) async {
  Uri current;
  try {
    current = Uri.parse(rawUrl);
  } catch (_) {
    return PreflightResult(ok: false, message: '链接格式不正确');
  }
  if (current.scheme.toLowerCase() != 'https') {
    return PreflightResult(ok: false, message: '只允许 https 直链下载');
  }
  if (current.host.isEmpty || current.userInfo.isNotEmpty) {
    return PreflightResult(ok: false, message: '链接格式不允许');
  }

  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 20)
    ..idleTimeout = const Duration(seconds: 20)
    ..userAgent = gmiuixUserAgent;
  try {
    Future<bool> validateHost(Uri uri) async {
      if (uri.scheme.toLowerCase() != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty) {
        return false;
      }
      try {
        final addresses = await InternetAddress.lookup(uri.host);
        if (addresses.isEmpty) return false;
        return addresses.every((address) => !_isPrivateAddress(address));
      } catch (_) {
        return false;
      }
    }

    Future<PreflightResult> follow(Uri start, String method) async {
      Uri currentUri = start;
      for (var redirects = 0; redirects <= 5; redirects++) {
        if (!await validateHost(currentUri)) {
          return PreflightResult(ok: false, message: '目标地址不在公网或格式不允许');
        }
        final request = await client.openUrl(method, currentUri);
        request.followRedirects = false;
        request.headers.set('Accept', '*/*');
        if (method == 'GET') {
          request.headers.set('Range', 'bytes=0-511');
        }
        final response = await request.close();
        final status = response.statusCode;
        if (status == 301 ||
            status == 302 ||
            status == 303 ||
            status == 307 ||
            status == 308) {
          final location = response.headers.value('location');
          await response.drain<void>();
          if (location == null || location.isEmpty) {
            return PreflightResult(ok: false, message: '跳转地址为空');
          }
          final next = currentUri.resolve(location);
          if (next.scheme.toLowerCase() != 'https') {
            return PreflightResult(ok: false, message: '只允许跳转到 https');
          }
          currentUri = next;
          continue;
        }
        if (status == 200 || status == 204 || status == 206) {
          final contentType = response.headers.value('content-type') ?? '';
          final bad = preflightContentTypeProblem(contentType);
          if (bad != null) {
            final subscription = response.listen((_) {});
            await subscription.cancel();
            return PreflightResult(ok: false, message: bad);
          }
          if (method == 'GET') {
            final bytes = <int>[];
            await for (final chunk in response) {
              bytes.addAll(chunk);
              if (bytes.length >= 512) break;
            }
            if (bytes.isEmpty) {
              return PreflightResult(ok: false, message: '服务器没有返回文件内容');
            }
            if (looksLikeHtmlBytes(bytes)) {
              return PreflightResult(ok: false, message: '返回的是网页而不是文件');
            }
          } else {
            await response.drain<void>();
          }
          return PreflightResult(ok: true, url: currentUri.toString());
        }
        final subscription = response.listen((_) {});
        await subscription.cancel();
        return PreflightResult(
          ok: false,
          message: '直链返回 HTTP ' + status.toString(),
        );
      }
      return PreflightResult(ok: false, message: '跳转次数过多');
    }

    PreflightResult? result;
    try {
      result = await follow(current, 'HEAD');
    } catch (_) {
      result = null;
    }
    if (result != null && result.ok) {
      try {
        result = await follow(current, 'GET');
      } catch (error) {
        return PreflightResult(
          ok: false,
          message: '检查直链失败：' + error.toString(),
        );
      }
      return result;
    }
    try {
      result = await follow(current, 'GET');
      if (result.ok) return result;
    } catch (error) {
      if (result == null || result.message.isEmpty) {
        return PreflightResult(
          ok: false,
          message: '检查直链失败：' + error.toString(),
        );
      }
    }
    return result;
  } catch (error) {
    return PreflightResult(ok: false, message: '检查直链失败：' + error.toString());
  } finally {
    client.close(force: true);
  }
}
