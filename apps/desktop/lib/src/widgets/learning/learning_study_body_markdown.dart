// apps/desktop/lib/src/widgets/learning/learning_study_body_markdown.dart
//
// B36 W1（`docs/b36-plan.md` D-36-d）：Markdown **最小子集**的解析与渲染。
//
// 为什么自研：`apps\desktop\pubspec.yaml` 里没有任何 markdown 渲染依赖，而本批
// 契约（D-36-d）明令**不新增 pub 依赖**。讲义（`100小词走天下·学习文档.md`）只用
// 得到这几样结构：段落 / `- ` 无序 / `1.`·`1）` 有序 / `> ` 引用 / `#`~`###` 标题 /
// 行内加粗·行内代码·链接 / 独占一行的图片。
//
// 纪律：
// * 解析是**纯函数**（[parseLearningMarkdown]），不碰 IO；
// * 渲染是**纯 Widget**（[LearningMarkdownView]），只吃解析结果；
// * 链接**没有**外部打开通道 ⇒ 渲染成「文字（地址）」这种可见文本，不做死按钮
//   （D-36-d 原文：无可用通道则渲染为可见文本）。
import 'package:flutter/material.dart';

import '../../theme/app_fonts.dart';
import '../../theme/app_tokens.dart';

/// 块与块之间的垂直间距。
const double _blockGap = 8;

/// 列表项与项之间的垂直间距。
const double _itemGap = 2;

/// 块类型。
enum LearningMarkdownBlockKind {
  /// `#` / `##` / `###` 标题。
  heading,

  /// 普通段落（连续非空行合并成一块，行内换行原样保留）。
  paragraph,

  /// `- ` / `* ` / `+ ` 无序列表。
  bulletList,

  /// `1.` / `1）` 有序列表。
  orderedList,

  /// `> ` 引用块。
  quote,

  /// 独占一行的 `![alt](url)` 图片。
  image,
}

/// 一个已解析的 Markdown 块。
@immutable
final class LearningMarkdownBlock {
  /// 创建块。
  const LearningMarkdownBlock({
    required this.kind,
    this.level = 0,
    this.lines = const <String>[],
    this.imageUrl,
    this.imageAlt = '',
  });

  /// 块类型。
  final LearningMarkdownBlockKind kind;

  /// 标题层级（`1`~`3`；非标题块为 `0`）。
  final int level;

  /// 段落原文行 / 列表项（每项一行） / 引用行。
  final List<String> lines;

  /// 图片地址（相对地址已按资料来源地址解析；无地址时为 `null`）。
  final String? imageUrl;

  /// 图片替代文本。
  final String imageAlt;
}

final RegExp _headingPattern = RegExp(r'^(#{1,6})\s+(.*)$');
final RegExp _bulletPattern = RegExp(r'^\s*[-*+]\s+(.*)$');
// 有序列表：半角 `1.` / `1)` 与全角 `1）` 都认 —— 讲义（`100小词走天下`）里
// 有 95 行走全角，漏掉会把它们当成普通段落渲染。
final RegExp _orderedPattern = RegExp(r'^\s*(\d+[.)）])\s+(.*)$');
final RegExp _quotePattern = RegExp(r'^\s*>\s?(.*)$');
final RegExp _imagePattern = RegExp(r'^\s*!\[([^\]]*)\]\(([^)]*)\)\s*$');

/// 把一段 Markdown 解析成块列表。
///
/// [baseUri] 只用于解析图片的相对地址（D-36-d：相对 URL 按 `sourceUrl` 解析）。
/// 空行是块分隔符；连续的非空行归入同一个段落块（换行原样保留，不做硬折行）。
List<LearningMarkdownBlock> parseLearningMarkdown(
  String source, {
  Uri? baseUri,
}) {
  final List<LearningMarkdownBlock> blocks = <LearningMarkdownBlock>[];
  final List<String> pending = <String>[];
  LearningMarkdownBlockKind? pendingKind;
  int pendingLevel = 0;
  String? pendingImageUrl;
  String pendingImageAlt = '';

  void flush() {
    final LearningMarkdownBlockKind? kind = pendingKind;
    if (kind == null) {
      return;
    }
    blocks.add(
      LearningMarkdownBlock(
        kind: kind,
        level: pendingLevel,
        lines: List<String>.unmodifiable(pending),
        imageUrl: pendingImageUrl,
        imageAlt: pendingImageAlt,
      ),
    );
    pending.clear();
    pendingKind = null;
    pendingLevel = 0;
    pendingImageUrl = null;
    pendingImageAlt = '';
  }

  void start(
    LearningMarkdownBlockKind kind, {
    int level = 0,
    String line = '',
  }) {
    pendingKind = kind;
    pendingLevel = level;
    pending.add(line);
  }

  for (final String rawLine in source.split(RegExp(r'\r?\n'))) {
    final String line = rawLine.trimRight();
    if (line.trim().isEmpty) {
      flush();
      continue;
    }

    final RegExpMatch? image = _imagePattern.firstMatch(line);
    if (image != null) {
      flush();
      pendingKind = LearningMarkdownBlockKind.image;
      pendingImageAlt = image.group(1)!.trim();
      pendingImageUrl = _resolveImageUrl(image.group(2)!.trim(), baseUri);
      flush();
      continue;
    }

    final RegExpMatch? heading = _headingPattern.firstMatch(line);
    if (heading != null) {
      flush();
      pendingKind = LearningMarkdownBlockKind.heading;
      pendingLevel = heading.group(1)!.length.clamp(1, 3);
      pending.add(heading.group(2)!.trim());
      flush();
      continue;
    }

    final RegExpMatch? bullet = _bulletPattern.firstMatch(line);
    if (bullet != null) {
      if (pendingKind != LearningMarkdownBlockKind.bulletList) {
        flush();
      }
      start(LearningMarkdownBlockKind.bulletList, line: bullet.group(1)!.trim());
      continue;
    }

    final RegExpMatch? ordered = _orderedPattern.firstMatch(line);
    if (ordered != null) {
      if (pendingKind != LearningMarkdownBlockKind.orderedList) {
        flush();
      }
      // 保留原序号（`1.` / `1）` 都照原样），不重编号。
      start(
        LearningMarkdownBlockKind.orderedList,
        line: '${ordered.group(1)!} ${ordered.group(2)!.trim()}',
      );
      continue;
    }

    final RegExpMatch? quote = _quotePattern.firstMatch(line);
    if (quote != null) {
      if (pendingKind != LearningMarkdownBlockKind.quote) {
        flush();
      }
      start(LearningMarkdownBlockKind.quote, line: quote.group(1)!.trim());
      continue;
    }

    if (pendingKind != LearningMarkdownBlockKind.paragraph) {
      flush();
    }
    start(LearningMarkdownBlockKind.paragraph, line: line.trim());
  }
  flush();
  return blocks;
}

String _resolveImageUrl(String raw, Uri? baseUri) {
  if (raw.isEmpty) {
    return raw;
  }
  final Uri? parsed = Uri.tryParse(raw);
  if (parsed == null) {
    return raw;
  }
  if (parsed.hasScheme) {
    return parsed.toString();
  }
  if (baseUri == null || !baseUri.hasScheme) {
    return raw;
  }
  try {
    return baseUri.resolveUri(parsed).toString();
  } on Object {
    return raw;
  }
}

/// 把一行文本切成「普通 / 加粗 / 行内代码 / 链接」四类 span。
///
/// 链接没有外部打开通道 ⇒ 直接展开成 `label（地址）` 的可见文本（D-36-d）。
List<InlineSpan> buildLearningInlineSpans(
  String text, {
  required TextStyle base,
  required TextStyle strong,
  required TextStyle code,
}) {
  final List<InlineSpan> spans = <InlineSpan>[];
  final StringBuffer plain = StringBuffer();

  void flushPlain() {
    if (plain.isEmpty) {
      return;
    }
    spans.add(TextSpan(text: plain.toString(), style: base));
    plain.clear();
  }

  int index = 0;
  while (index < text.length) {
    if (text[index] == '`') {
      final int end = text.indexOf('`', index + 1);
      if (end > index + 1) {
        flushPlain();
        spans.add(TextSpan(text: text.substring(index + 1, end), style: code));
        index = end + 1;
        continue;
      }
    }
    if (text.startsWith('**', index)) {
      final int end = text.indexOf('**', index + 2);
      if (end > index + 2) {
        flushPlain();
        spans.add(
          TextSpan(text: text.substring(index + 2, end), style: strong),
        );
        index = end + 2;
        continue;
      }
    }
    if (text[index] == '[') {
      final int labelEnd = text.indexOf(']', index + 1);
      if (labelEnd > index + 1 &&
          labelEnd + 1 < text.length &&
          text[labelEnd + 1] == '(') {
        final int urlEnd = text.indexOf(')', labelEnd + 2);
        if (urlEnd > labelEnd + 2) {
          final String label = text.substring(index + 1, labelEnd);
          final String url = text.substring(labelEnd + 2, urlEnd);
          flushPlain();
          spans.add(TextSpan(text: '$label（$url）', style: base));
          index = urlEnd + 1;
          continue;
        }
      }
    }
    plain.write(text[index]);
    index++;
  }
  flushPlain();
  return spans;
}

/// 把解析好的块列表渲染成一段连续正文。
///
/// **不自带滚动**：学习页的滚动由外层 `LedgerPaper` 承担（D-36-e 明令不新增
/// 内层滚动），所以这里只输出一个 `mainAxisSize.min` 的 `Column`。
class LearningMarkdownView extends StatelessWidget {
  /// 创建正文渲染。
  const LearningMarkdownView({super.key, required this.blocks});

  /// 已解析的块。
  final List<LearningMarkdownBlock> blocks;

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = context.tokens;
    final TextStyle base = TextStyle(
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.bodyFallback,
      fontSize: 13,
      height: 1.7,
      color: t.ink2,
    );
    final TextStyle strong = base.copyWith(
      fontWeight: FontWeight.w700,
      color: t.ink,
    );
    final TextStyle code = base.copyWith(
      fontFamily: AppFonts.mono,
      fontFamilyFallback: AppFonts.monoFallback,
      fontSize: 12,
      backgroundColor: t.hairSoft,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < blocks.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : _blockGap),
            child: _buildBlock(t, base, strong, code, blocks[i]),
          ),
      ],
    );
  }

  Widget _buildBlock(
    ThemeTokens t,
    TextStyle base,
    TextStyle strong,
    TextStyle code,
    LearningMarkdownBlock block,
  ) {
    switch (block.kind) {
      case LearningMarkdownBlockKind.heading:
        final TextStyle heading = base.copyWith(
          fontSize: block.level <= 1 ? 17 : (block.level == 2 ? 15 : 13.5),
          height: 1.5,
          fontWeight: FontWeight.w600,
          color: t.ink,
        );
        return Text.rich(
          TextSpan(
            children: buildLearningInlineSpans(
              block.lines.isEmpty ? '' : block.lines.first,
              base: heading,
              strong: heading,
              code: code,
            ),
          ),
          style: heading,
        );
      case LearningMarkdownBlockKind.paragraph:
        return Text.rich(
          TextSpan(
            children: buildLearningInlineSpans(
              block.lines.join('\n'),
              base: base,
              strong: strong,
              code: code,
            ),
          ),
          style: base,
        );
      case LearningMarkdownBlockKind.bulletList:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (int i = 0; i < block.lines.length; i++)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : _itemGap),
                child: _listRow(
                  marker: '·',
                  text: block.lines[i],
                  base: base,
                  strong: strong,
                  code: code,
                  markerColor: t.faint,
                ),
              ),
          ],
        );
      case LearningMarkdownBlockKind.orderedList:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (int i = 0; i < block.lines.length; i++)
              Padding(
                padding: EdgeInsets.only(
                  top: i == 0 ? 0 : _itemGap,
                  left: 2,
                ),
                child: Text.rich(
                  TextSpan(
                    children: buildLearningInlineSpans(
                      block.lines[i],
                      base: base,
                      strong: strong,
                      code: code,
                    ),
                  ),
                  style: base,
                ),
              ),
          ],
        );
      case LearningMarkdownBlockKind.quote:
        return Container(
          padding: const EdgeInsets.only(left: 10),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: t.hair)),
          ),
          child: Text.rich(
            TextSpan(
              children: buildLearningInlineSpans(
                block.lines.join('\n'),
                base: base,
                strong: strong,
                code: code,
              ),
            ),
            style: base.copyWith(color: t.meta),
          ),
        );
      case LearningMarkdownBlockKind.image:
        return _buildImage(t, base, block);
    }
  }

  Widget _listRow({
    required String marker,
    required String text,
    required TextStyle base,
    required TextStyle strong,
    required TextStyle code,
    required Color markerColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 16,
          child: Text(marker, style: base.copyWith(color: markerColor)),
        ),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: buildLearningInlineSpans(
                text,
                base: base,
                strong: strong,
                code: code,
              ),
            ),
            style: base,
          ),
        ),
      ],
    );
  }

  Widget _buildImage(
    ThemeTokens t,
    TextStyle base,
    LearningMarkdownBlock block,
  ) {
    final String? url = block.imageUrl;
    final Uri? parsed = url == null ? null : Uri.tryParse(url);
    final bool remote =
        parsed != null && (parsed.scheme == 'http' || parsed.scheme == 'https');
    final String label = block.imageAlt.isNotEmpty
        ? block.imageAlt
        : (url == null || url.isEmpty ? '图片' : url);
    final TextStyle labelStyle = base.copyWith(color: t.meta);
    if (!remote) {
      // 解析不出可用的远程地址 ⇒ 只显示可见替代文本，不摆一张必然加载失败的图。
      return Text(label, style: labelStyle);
    }
    return Image.network(
      parsed.toString(),
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      errorBuilder:
          (BuildContext context, Object error, StackTrace? stackTrace) =>
              Text(label, style: labelStyle),
    );
  }
}