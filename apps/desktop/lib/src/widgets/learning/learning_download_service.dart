import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../app_paths.dart';

/// 下载根目录在应用数据目录下的**目录名**。
///
/// 应用数据目录本身**不另造常量**：沿用 [resolveDataDirectory]（与
/// `main.dart` 打开 `fluxlog.db` 同一套解析：安装目录 `userdata` →
/// `%PROGRAMDATA%\fluxlog` → `%LOCALAPPDATA%` 兜底）。
const String kLearningDownloadsDirName = 'downloads';

/// 下载根目录 = 应用数据目录 / `downloads`。
///
/// 懒加载：只有真的点了「下载」才会解析目录、才会建目录。
/// 测试可整体 override 成项目内的临时目录（避免写进 Flutter SDK 缓存目录）。
final learningDownloadRootProvider = FutureProvider<Directory>((ref) async {
  final DataDirResolution resolution = await resolveDataDirectory(
    explicitDir: dataDirOverrideFromArgs(const <String>[]),
    dbFileName: kDbFileName,
  );
  final Directory root = Directory(
    p.join(resolution.dir.path, kLearningDownloadsDirName),
  );
  await root.create(recursive: true);
  return root;
});

/// 下载用的 `HttpClient`（测试可注入）。
///
/// 做成 provider 的理由：`flutter_test` 会把**全局** `HttpClient` 换成「一律
/// 返回 400」的假货（`TestWidgetsFlutterBinding.setupHttpOverrides`），
/// 真下载用例必须注入一个真客户端才谈得上「落盘」。
/// 生产路径走默认实现（进程内一个客户端，连接可复用）。
final learningHttpClientProvider = Provider<HttpClient>((ref) {
  final HttpClient client = HttpClient();
  ref.onDispose(() => client.close(force: true));
  return client;
});

/// 打开本地文件的动作（测试可注入，避免真的拉起资源管理器）。
typedef LearningFileOpener = Future<void> Function(String path);

/// 用系统默认程序打开本地文件。
///
/// Windows 走 `explorer`（不经过 shell ⇒ 不受路径里的空格 / 引号影响）。
Future<void> openLearningFile(String path) async {
  await Process.start('explorer', <String>[path]);
}

/// 「打开已下载文件」的入口。
final learningFileOpenerProvider = Provider<LearningFileOpener>((ref) {
  return openLearningFile;
});

/// 下载失败（无源 / 网络 / 404 / 磁盘）。
///
/// 失败**不得**写库：调用方拿不到本地路径 ⇒ 不调 `markDownloaded`。
class LearningDownloadException implements Exception {
  /// 创建一次下载失败。
  const LearningDownloadException(this.reason);

  /// 失败原因（仅用于日志与排查，不进界面文案）。
  final String reason;

  @override
  String toString() => 'LearningDownloadException: $reason';
}

/// 从地址里取文件名（取最后一段非空路径段）。
///
/// 库里存的是**未预编码**的原始地址（中文路径保持原样），[Uri.parse] 负责
/// 编码，`pathSegments` 再解回来 ⇒ 拿到的是原始中文文件名。
String learningFileNameFromUri(Uri uri, String fallbackId) {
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
/// Windows 非法字符（`< > : " / \ | ? *`）与控制字符一律换成 `_`；
/// 结尾的点与空格去掉（Windows 不允许）；全空时回落到 `未分类`。
String sanitizeLearningPathSegment(String raw, {String fallback = '未分类'}) {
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

/// 把资料下载到本地并落库；成功返回本机绝对路径。
///
/// 口径（B34 计划 §7.4）：
/// * 目标 = `<下载根>/<分类名>/<文件名>`；
/// * URL 必须先 `Uri.parse`（禁止字符串拼 URL）；
/// * 先写 `.part` 临时文件、成功后 `rename`（半截文件不算已下载）；
/// * 失败 ⇒ 抛 [LearningDownloadException] 且**不写库**；
/// * 成功 ⇒ 调 [LearningRepository.markDownloaded] 记录本地路径。
Future<String> downloadLearningMaterial({
  required LearningMaterialData material,
  required String? categoryName,
  required Directory root,
  required LearningRepository repository,
  HttpClient? client,
}) async {
  final String? rawUrl = material.sourceUrl;
  if (rawUrl == null || rawUrl.trim().isEmpty) {
    throw const LearningDownloadException('no source url');
  }

  final Uri uri;
  try {
    uri = Uri.parse(rawUrl);
  } on Object catch (e) {
    throw LearningDownloadException('bad url: $e');
  }

  final Directory targetDir = Directory(
    p.join(
      root.path,
      sanitizeLearningPathSegment(categoryName ?? '未分类', fallback: '未分类'),
    ),
  );
  await targetDir.create(recursive: true);

  final String fileName = sanitizeLearningPathSegment(
    learningFileNameFromUri(uri, material.id),
    fallback: '${material.id}.md',
  );
  final File target = File(p.join(targetDir.path, fileName));
  final File part = File('${target.path}.part');

  final HttpClient httpClient = client ?? HttpClient();
  final bool ownsClient = client == null;
  try {
    final HttpClientRequest request = await httpClient.getUrl(uri);
    final HttpClientResponse response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw LearningDownloadException('http ${response.statusCode}');
    }
    await response.pipe(part.openWrite());
    if (await target.exists()) {
      await target.delete();
    }
    await part.rename(target.path);
  } on LearningDownloadException {
    await _deleteQuietly(part);
    rethrow;
  } on Object catch (e) {
    await _deleteQuietly(part);
    throw LearningDownloadException('$e');
  } finally {
    if (ownsClient) {
      httpClient.close(force: true);
    }
  }

  await repository.markDownloaded(material.id, localPath: target.path);
  return target.path;
}

/// 删掉本地文件（删除下载时用）；文件不在就当成功。
Future<void> deleteLearningFile(String path) async {
  final File file = File(path);
  if (await file.exists()) {
    await file.delete();
  }
}

/// 删临时文件（失败清理）；不存在就当成功。
Future<void> _deleteQuietly(File file) async {
  try {
    if (await file.exists()) {
      await file.delete();
    }
  } on Object {
    // 清理失败不掩盖真正的失败原因。
  }
}
