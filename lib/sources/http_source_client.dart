import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class HttpSourceClient {
  HttpSourceClient({HttpClient? client})
    : _client = client ?? _createDefaultClient();

  static const String defaultUserAgent =
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

  final HttpClient _client;

  static HttpClient _createDefaultClient() => HttpClient()
    ..connectionTimeout = const Duration(seconds: 15)
    ..idleTimeout = const Duration(seconds: 15)
    ..autoUncompress = true;

  Future<String> getText(
    String url, {
    Map<String, String> headers = const {},
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final bytes = await getBytes(url, headers: headers, timeout: timeout);
    return utf8.decode(bytes, allowMalformed: true);
  }

  Future<dynamic> getJson(
    String url, {
    Map<String, String> headers = const {},
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final text = await getText(
      url,
      headers: {'Accept': 'application/json', ...headers},
      timeout: timeout,
    );
    try {
      return jsonDecode(text);
    } catch (_) {
      throw const FormatException('书源返回的数据格式无效，请稍后重试');
    }
  }

  Future<Uint8List> getBytes(
    String url, {
    Map<String, String> headers = const {},
    String? referer,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      throw FormatException('无效的请求地址：$url');
    }
    try {
      final request = await _client.getUrl(uri).timeout(timeout);
      request.headers.set(HttpHeaders.userAgentHeader, defaultUserAgent);
      request.headers.set(
        HttpHeaders.acceptLanguageHeader,
        'zh-CN,zh;q=0.9,en;q=0.8',
      );
      if (referer != null && referer.isNotEmpty) {
        request.headers.set(HttpHeaders.refererHeader, referer);
      }
      headers.forEach((key, value) {
        if (key.trim().isNotEmpty && value.isNotEmpty) {
          request.headers.set(key.trim(), value);
        }
      });
      final response = await request.close().timeout(timeout);
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(timeout)) {
        builder.add(chunk);
      }
      final body = builder.takeBytes();
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return body;
      }
      if (response.statusCode == 401 || response.statusCode == 403) {
        final text = utf8.decode(body, allowMalformed: true);
        if (text.contains('游客没有权限')) {
          throw const FormatException('该书源此分类需要配置账号 Token 后访问');
        }
        throw FormatException('书源拒绝访问 (${response.statusCode})，可能需要登录或更换网络');
      }
      if (response.statusCode == 429) {
        throw const FormatException('请求过于频繁，请稍后重试');
      }
      throw FormatException('书源请求失败 (HTTP ${response.statusCode})');
    } on TimeoutException {
      throw const FormatException('连接书源超时，请检查网络后重试');
    } on SocketException {
      throw const FormatException('无法连接到书源服务器，请检查网络');
    } on HttpException catch (error) {
      throw FormatException('网络请求异常：${error.message}');
    }
  }

  void close({bool force = false}) => _client.close(force: force);
}
