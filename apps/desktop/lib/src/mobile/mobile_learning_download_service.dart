// =============================================================================
// 移动端 · 学习资料下载落盘（B63 W4 · A4）
// =============================================================================
// 为什么自己写：桌面那份 `lib\src\widgets\learning\learning_download_service.dart`
// 的 import 链里含 `app_paths.dart`（桌面安装目录 / %PROGRAMDATA% 解析）⇒ 移动端
// 不能 import。这里 HTTP 与写盘都自己实现，行为口径与桌面一致：
//   * 目标 = <下载根>/<分类名>/<文件名>；
//   * URL 先 `Uri.parse`（禁止字符串拼 URL）；
//   * 先写 `.part`、成功后 `rename`（半截文件不算已下载）；
//   * 失败 ⇒ 抛 [MobileLearningDownloadException] 且**不写库**，`.part` 被清掉；
//   * 成功 ⇒ `markDownloaded` 记本地路径（库侧只记路径，不碰文件）；
//   * 删除 ⇒ **先删文件再 `clearDownload`**（库侧不清文件）。
//
// 落盘目录：Android 应用私有目录（`getApplicationSupportDirectory()`）下的
// `learning_downloads/`；取不到目录时退回系统临时目录（桌面 / 测试环境）。
// 测试可整体 override [mobileLearningDownloadRootProvider] 与
// [mobileLearningHttpClientProvider]。
//
// 纪律：不 import 桌面插件（`window_manager` / `tray_manager` / `desktop_shell.dart`）、
// 不 import `lib\src\widgets\learning\**`、不写死高度、不打 `print(`。
// =============================================================================

import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/learning_store.dart';

/// 下载根目录在应用私有目录下的**目录名**。
const String kMobileLearningDownloadsDirName = 'learning_downloads';

/// 下载根目录（懒加载：真的点了「下载」才建目录）。
///
/// 测试可整体 override 成临时目录（避免写进 Flutter SDK 缓存目录）。
final mobileLearningDownloadRootProvider = FutureProvider<Directory>((ref) async {
  Directory base;
  try {
    base = await getApplicationSupportDirectory();
  } on Object {
    // 桌面 / 单元测试环境没有 path_provider 的平台实现 ⇒ 退回临时目录。
    base = Directory.systemTemp;
  }
  final Directory root = Directory(
    p.join(base.path, kMobileLearningDownloadsDirName),
  );
  await root.create(recursive: true);
  return root;
});

/// 下载用的 `HttpClient`（测试可注入）。
///
/// 做成 provider 的理由与桌面一致：`flutter_test` 会把**全局** `HttpClient` 换成
/// 「一律返回 400」的假货（`setupHttpOverrides`），真落盘用例必须注入真客户端。
final mobileLearningHttpClientProvider = Provider<HttpClient>((ref) {
  final HttpClient client = HttpClient();
  ref.onDispose(() => client.close(force: true));
  return client;
});

/// 下载失败（无源 / 网络 / 非 200 / 磁盘）。
///
/// 失败**不得**写库：调用方拿不到本地路径 ⇒ 不调 `markDownloaded`。
class MobileLearningDownloadException implements Exception {
  /// 创建一次下载失败。
  const MobileLearningDownloadException(this.reason);

  /// 失败原因（仅用于排查，不进界面文案）。
  final String reason;

  @override
  String toString() => 'MobileLearningDownloadException: $reason';
}

/// 取资料的可下载地址。
///
/// 口径：**优先 `source_url`**（桌面下载链路读的那一列）；`source_url` 为空时，
/// 若 `source` 里是 http(s) 链接也认 —— 移动端自建的资料把「来源 URL」写进
/// `source`（`LearningRepository.upsertMaterial` 没有 `sourceUrl` 参数，
/// 见 `docs\b63-w4-report.md` §6）。
Uri? mobileLearningSourceUri(LearningMaterialData material) {
  for (final String? raw in <String?>[material.sourceUrl, material.source]) {
    final String trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) {
      continue;
    }
    final Uri? parsed = Uri.tryParse(trimmed);
    if (parsed == null) {
      continue;
    }
    if (parsed.scheme != 'http' && parsed.scheme != 'https') {
      continue;
    }
    if (!parsed.hasAuthority) {
      continue;
    }
    return parsed;
  }
  return null;
}

/// 从地址里取文件名（取最后一段非空路径段）。
String mobileLearningFileNameFromUri(Uri uri, String fallbackId) {
  final List<String> segments = uri.pathSegments;
  for (int i = segments.length - 1; i >= 0; i--) {
    final String segment = segments[i].trim();
    if (segment.isNotEmpty) {
      return segment;
    }
  }
  return '$fallbackId.md';
}

/// 把任意字符串洗成安全的**路径片段**（目录名 / 文件名通用）。
///
/// Windows / Android 都非法或难看的字符（`< > : " / \ | ? *`）与控制字符一律
/// 换成 `_`；结尾的点与空格去掉；全空时回落到 [fallback]。
String sanitizeMobileLearningPathSegment(String raw, {String fallback = 'material'}) {
  final StringBuffer out = StringBuffer();
  for (final int unit in raw.runes) {
    if (unit < 0x20) {
      out.write('_');
      continue;
    }
    final String ch = String.fromCharCode(unit);
    if ('<>:"|?*\\/'.contains(ch)) {
      out.write('_');
      continue;
    }
    out.write(ch);
  }
  final String trimmed = out.toString().trim().replaceAll(
    RegExp(r'[. ]+$'),
    '',
  );
  return trimmed.isEmpty ? fallback : trimmed;
}

/// 取正文字节的通道（测试可注入）。
///
/// 做成注入点只有一个理由：`flutter_test` 把**全局** `HttpClient` 换成「一律
/// 返回 400」的假货（`setupHttpOverrides`），真落盘用例需要一个能拿到字节的
/// 通道。生产路径传 null ⇒ 走 [HttpClient]。
typedef MobileLearningFetch = Future<List<int>> Function(Uri uri);

/// 取正文字节的通道（默认 null ⇒ 走 HTTP 客户端）。
final mobileLearningFetchProvider = Provider<MobileLearningFetch?>((ref) => null);

/// 移动端学习资料下载服务。
///
/// 只做两件事：**把文件写到盘上** ＋ **把「已经在本地了」记进库**。
/// 删除时顺序是「先删文件、再清库记录」。
class MobileLearningDownloadService {
  /// 创建服务。
  const MobileLearningDownloadService({
    required this.root,
    required this.repository,
    required this.client,
    this.fetch,
  });

  /// 下载根目录。
  final Directory root;

  /// 学习仓储（只用于 `markDownloaded` / `clearDownload`）。
  final LearningRepository repository;

  /// HTTP 客户端。
  final HttpClient client;

  /// 取正文字节的注入通道（null ⇒ 走 [client]）。
  final MobileLearningFetch? fetch;

  /// 下载资料；成功返回**写完库**的那一行（含真实本地路径）。
  Future<LearningMaterialData> download({
    required LearningMaterialData material,
    String? categoryName,
  }) async {
    final Uri? uri = mobileLearningSourceUri(material);
    if (uri == null) {
      throw const MobileLearningDownloadException('no source url');
    }

    final Directory targetDir = Directory(
      p.join(
        root.path,
        sanitizeMobileLearningPathSegment(
          categoryName ?? 'material',
          fallback: 'material',
        ),
      ),
    );
    await targetDir.create(recursive: true);

    final String fileName = sanitizeMobileLearningPathSegment(
      mobileLearningFileNameFromUri(uri, material.id),
      fallback: '${material.id}.md',
    );
    final File target = File(p.join(targetDir.path, fileName));
    final File part = File('${target.path}.part');

    try {
      final MobileLearningFetch? fetch = this.fetch;
      if (fetch != null) {
        final List<int> bytes = await fetch(uri);
        await part.writeAsBytes(bytes, flush: true);
      } else {
        final HttpClientRequest request = await client.getUrl(uri);
        final HttpClientResponse response = await request.close();
        if (response.statusCode != HttpStatus.ok) {
          throw MobileLearningDownloadException('http ${response.statusCode}');
        }
        await response.pipe(part.openWrite());
      }
      if (await target.exists()) {
        await target.delete();
      }
      await part.rename(target.path);
    } on MobileLearningDownloadException {
      await _deleteQuietly(part);
      rethrow;
    } on Object catch (e) {
      await _deleteQuietly(part);
      throw MobileLearningDownloadException('$e');
    }

    return repository.markDownloaded(material.id, localPath: target.path);
  }

  /// 删掉本地文件并清掉库里的下载记录（**先删文件，再清库**）。
  Future<void> removeDownload({
    required String materialId,
    String? localPath,
  }) async {
    final String path = (localPath ?? '').trim();
    if (path.isNotEmpty) {
      final File file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    }
    await repository.clearDownload(materialId);
  }

  /// 删临时文件（失败清理）；不存在就当成功。
  static Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on Object {
      // 清理失败不掩盖真正的失败原因。
    }
  }
}

/// 下载服务（根目录解析好之后才可用）。
final mobileLearningDownloadServiceProvider =
    FutureProvider<MobileLearningDownloadService>((ref) async {
  final Directory root = await ref.watch(mobileLearningDownloadRootProvider.future);
  return MobileLearningDownloadService(
    root: root,
    repository: ref.watch(learningRepositoryProvider),
    client: ref.watch(mobileLearningHttpClientProvider),
    fetch: ref.watch(mobileLearningFetchProvider),
  );
});
