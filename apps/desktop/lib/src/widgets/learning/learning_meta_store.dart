import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/learning_store.dart';

/// 右轨「收藏」面板的数据源：已收藏的资料（`favorite = 1`）。
///
/// 只走 [LearningRepository.listFavorites]（一次 SELECT，只读）——**不得**在
/// 界面层拿全量资料再在内存里 filter，那样「没收藏的资料」也会漏进面板。
///
/// 这是 [FutureProvider]（一次性读）而不是流：写入侧（`setFavorite`）写完
/// 由调用方 `ref.invalidate(learningFavoritesProvider)` 触发重读，
/// 口径与既有 `learningMaterialsProvider` 的刷新方式一致。
final learningFavoritesProvider = FutureProvider<List<LearningMaterialData>>((
  ref,
) {
  return ref.watch(learningRepositoryProvider).listFavorites();
});

/// 右轨「已下载」面板的数据源：已下载到本地的资料（`downloaded_path` 非空）。
///
/// 同样只走 [LearningRepository.listDownloaded]（真实命中，不是全量）。
/// 写入侧（`markDownloaded` / `clearDownload`）写完由调用方
/// `ref.invalidate(learningDownloadedProvider)` 触发重读。
final learningDownloadedProvider = FutureProvider<List<LearningMaterialData>>((
  ref,
) {
  return ref.watch(learningRepositoryProvider).listDownloaded();
});
