// =============================================================================
// 手机端品牌头（B66）· AppBar 标题位：正方形图标 + 主标题 + 副标题
// =============================================================================
// 从 `mobile_home.dart` 拆出：B60 的拆分契约要求壳文件 ≤ 400 行，品牌头把壳撑到
// 483 行 ⇒ 按既有「一职责一文件」的做法单独落一份，壳文件回到上限以内。
//
// 口径与桌面端逐字一致（见 `nav_rail.dart` 的 `_Brand`）：
//   * 中文态 —— 主标题「知行日志」，副标题 `FluxLog`；
//   * 英文态 —— 主标题 `t.appName`（`fluxlog`），不显示副标题。
// 图标用顶栏 / 左导航同一份 128×128 方块资产（亮暗各一份，按主题选）。
// =============================================================================

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_scope.dart';
import '../theme/app_fonts.dart';

/// 手机端品牌头（`AppBar` 的标题位）：正方形图标 + 主标题 + 副标题。
///
/// 与桌面端的口径逐字一致（`nav_rail.dart` 的品牌块）：
/// * 中文态 —— 主标题「知行日志」，副标题「FluxLog」；
/// * 英文态 —— 主标题 `t.appName`（`fluxlog`），不显示副标题。
///
/// 图标是桌面顶栏 / 左导航同一份 128×128 方块资产（亮暗各一份，按主题选）。
/// 外面套 `FittedBox(scaleDown)`：200% 字号下两行文字会自然超过 56 的工具栏高度，
/// 这里整块等比缩小而不是 `RenderFlex overflowed`；正常字号下不缩放（逐像素不变）。
class MobileBrandHead extends StatelessWidget {
  const MobileBrandHead({super.key});

  /// 图标边长（正方形）。
  static const double _iconSize = 28;

  /// 图标与文字列之间的水平间距。
  static const double _iconGap = 10;

  /// 浅色主题的方块资产（米底深褐标）。
  static const String _tileLightAsset = 'assets/brand_tile.png';

  /// 暗色主题的方块资产（深褐底奶白标）。
  static const String _tileDarkAsset = 'assets/brand_tile_dark.png';

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    final bool zh = t.language == AppLanguage.zh;
    final String asset = theme.brightness == Brightness.dark
        ? _tileDarkAsset
        : _tileLightAsset;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Image.asset(
            asset,
            width: _iconSize,
            height: _iconSize,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
          ),
          const SizedBox(width: _iconGap),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                zh ? '知行日志' : t.appName,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: AppFonts.display,
                  fontFamilyFallback: AppFonts.displayFallback,
                  fontSize: 18,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.38,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              if (zh) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  'FluxLog',
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: AppFonts.mono,
                    fontFamilyFallback: AppFonts.monoFallback,
                    fontSize: 11,
                    height: 1.3,
                    letterSpacing: 0.77,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}