// ignore_for_file: public_member_api_docs
// =============================================================================
// core_data · 学习「收藏 / 已下载」在**磁盘库**上的门禁（schema v6）
// =============================================================================
// 为什么单独一个文件：`learning_repository_test.dart` 的 setUp 会一直开着一个
// **内存库**，同一个 isolate 里再开磁盘库会触发 drift 的
// 「database class instantiated multiple times」告警（两个库用的是不同的
// executor，其实没有并发风险，但告警会盖住真实输出）。拆成独立文件后，
// 本 isolate 全程只存在一个库实例，输出干净。
//
// 验的是磁盘库这条路径的**真实行为**：
//   1. 磁盘库开库即种入学习种子（`lmat-seed-100words`）⇒ 它是一条**真实存在**
//      但未收藏、未下载的行，正好当负样本；
//   2. 置收藏 / 记下载 → 两个列表命中；取消 / 清记录 → 不再命中；
//   3. 负样本真的被排除（好样本必须先命中，0 命中不算生效证据）。
// =============================================================================

import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:test/test.dart';

const String _device = 'dev-test';

void main() {
  late FluxLogDatabase db;
  late FluxLogRepositories repos;
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('fluxlog_b34_learning');
    final File file =
        File('${dir.path}${Platform.pathSeparator}fluxlog.db');
    db = openFluxLogDatabase(file);
    repos = FluxLogRepositories(db, deviceId: _device);
  });

  tearDown(() async {
    await db.close();
    if (dir.existsSync()) {
      dir.deleteSync(recursive: true);
    }
  });

  test('磁盘库：置收藏 / 记下载都命中，取消 / 清记录后不再命中', () async {
    // 磁盘库开库即种入学习种子（1 份资料 `lmat-seed-100words`）——
    // 它是**真实存在但未收藏、未下载**的行，正好当负样本。
    expect(
      await repos.learning.findMaterial(learningSeedMaterial100WordsId),
      isNotNull,
      reason: '负样本必须是一条真实存在的行，否则「不在结果里」是废话',
    );
    expect(
      await repos.learning.listFavorites(),
      isEmpty,
      reason: '种子资料未收藏 ⇒ 收藏列表必须为空（0 命中不能当生效证据，'
          '下面会用好样本把它变成 1 命中）',
    );
    expect(await repos.learning.listDownloaded(), isEmpty);

    final String categoryId =
        await repos.learning.upsertCategory(name: '磁盘分类');
    final String target = await repos.learning.upsertMaterial(
      categoryId: categoryId,
      title: '磁盘资料',
    );

    await repos.learning.setFavorite(target, value: true);
    await repos.learning.markDownloaded(
      target,
      localPath: r'C:\fluxlog\downloads\disk.md',
    );

    List<LearningMaterialData> favorites = await repos.learning.listFavorites();
    expect(favorites, hasLength(1), reason: '判据有牙：好样本必须真的命中');
    expect(favorites.single.id, target);
    expect(
      favorites.map((r) => r.id),
      isNot(contains(learningSeedMaterial100WordsId)),
      reason: '种子资料未收藏，不得出现在收藏列表里',
    );

    List<LearningMaterialData> downloaded =
        await repos.learning.listDownloaded();
    expect(downloaded, hasLength(1), reason: '判据有牙：好样本必须真的命中');
    expect(downloaded.single.id, target);
    expect(
      downloaded.map((r) => r.id),
      isNot(contains(learningSeedMaterial100WordsId)),
      reason: '种子资料未下载，不得出现在已下载列表里',
    );
    expect(downloaded.single.downloadedPath, r'C:\fluxlog\downloads\disk.md');

    // 取消收藏 ⇒ 收藏列表不再命中（已下载列表不受影响）。
    await repos.learning.setFavorite(target, value: false);
    expect(await repos.learning.listFavorites(), isEmpty);
    expect(await repos.learning.listDownloaded(), hasLength(1));

    // 清下载记录 ⇒ 已下载列表不再命中，路径与时刻都置空。
    await repos.learning.clearDownload(target);
    expect(await repos.learning.listDownloaded(), isEmpty);
    final LearningMaterialData row =
        (await repos.learning.findMaterial(target))!;
    expect(row.downloadedPath, isNull);
    expect(row.downloadedAt, isNull);
  });

  test('磁盘库：重复开库后收藏与下载记录仍在（迁移不丢用户数据）', () async {
    final String categoryId =
        await repos.learning.upsertCategory(name: '磁盘分类');
    final String target = await repos.learning.upsertMaterial(
      categoryId: categoryId,
      title: '跨开库资料',
    );
    await repos.learning.setFavorite(target, value: true);
    await repos.learning.markDownloaded(
      target,
      localPath: r'C:\fluxlog\downloads\persist.md',
    );

    final File file =
        File('${dir.path}${Platform.pathSeparator}fluxlog.db');
    await db.close();
    db = openFluxLogDatabase(file);
    repos = FluxLogRepositories(db, deviceId: _device);

    final List<LearningMaterialData> favorites =
        await repos.learning.listFavorites();
    expect(favorites.map((r) => r.id), contains(target));
    final List<LearningMaterialData> downloaded =
        await repos.learning.listDownloaded();
    expect(downloaded.map((r) => r.id), contains(target));
    expect(downloaded.single.downloadedPath, r'C:\fluxlog\downloads\persist.md');
  });
}
