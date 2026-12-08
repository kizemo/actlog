// ignore_for_file: public_member_api_docs
// =============================================================================
// core_db · fluxlog 必读正文一致性（B44 · Worker C）
// =============================================================================
// 钉住三件事：
//   1. `docs/learning/actlog_guide.md` 与随包副本
//      `apps/desktop/assets/learning/actlog_guide.md` **逐字节一致**（⇒ sha256 相等）；
//   2. 种子常量 `learningSeedFluxLogGuideSha256` / `learningSeedFluxLogGuideBytes`
//      等于盘上实测值；
//   3. 文章 5 个 `## ` 分节标题与 `learningSeedFluxLogGuideSections` 逐字且同序，
//      H1 等于 `learningSeedMaterialFluxLogGuideTitle`。
//
// 另加一组内容判据（B44 意见 5）：正文必须真正纳入个人蓝图规划 / 习惯管理 /
// 待办事项管理 / 复盘四块，并写清模块之间的联动，而不是只讲五项管理那五条线。
//
// 判别性：
//   * 改正文一个字符却不更新常量 ⇒ 「种子常量」组必红（长度或 sha256）；
//   * 两份副本不一致 ⇒ 「双份一致」组必红；
//   * 删掉四大块任一段 ⇒ 内容判据组必红；
//   * 分节标题换成中文弯引号 ⇒ 标题组必红。
// =============================================================================

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:core_db/core_db.dart';
import 'package:test/test.dart';

/// 源文章（相对 `packages/core_db`；`dart test` 的工作目录即包根）。
const String _sourceRelPath = '../../docs/learning/actlog_guide.md';

/// 随包副本（桌面端 `rootBundle` 读的就是它）。
const String _assetRelPath =
    '../../apps/desktop/assets/learning/actlog_guide.md';

void main() {
  late List<int> sourceBytes;
  late List<int> assetBytes;
  late String sourceText;

  setUpAll(() {
    sourceBytes = File(_sourceRelPath).readAsBytesSync();
    assetBytes = File(_assetRelPath).readAsBytesSync();
    sourceText = utf8.decode(sourceBytes);
  });

  group('双份一致', () {
    test('docs 源与 assets 副本逐字节相同', () {
      expect(
        assetBytes.length,
        sourceBytes.length,
        reason: '字节数不一致：assets ${assetBytes.length} vs '
            'docs ${sourceBytes.length}',
      );
      expect(
        assetBytes,
        orderedEquals(sourceBytes),
        reason: '两份正文必须逐字节一致（有差异即 sha256 不相等）',
      );
    });

    test('UTF-8 无 BOM、LF 换行', () {
      final bool hasBom = sourceBytes.length >= 3 &&
          sourceBytes[0] == 0xEF &&
          sourceBytes[1] == 0xBB &&
          sourceBytes[2] == 0xBF;
      expect(hasBom, isFalse, reason: '不得带 UTF-8 BOM');
      expect(sourceBytes.contains(0x0D), isFalse, reason: '必须是 LF 换行');
    });
  });

  group('种子常量等于盘上实测值', () {
    test('字节数', () {
      expect(sourceBytes.length, learningSeedFluxLogGuideBytes);
      expect(assetBytes.length, learningSeedFluxLogGuideBytes);
    });

    test('sha256', () {
      expect(
        learningSeedFluxLogGuideSha256,
        matches(RegExp(r'^[0-9A-F]{64}$')),
        reason: 'sha256 常量必须是 64 位大写十六进制',
      );
      expect(
        _sha256Hex(sourceBytes),
        learningSeedFluxLogGuideSha256,
        reason: '改了正文没同步 learningSeedFluxLogGuideSha256',
      );
      expect(_sha256Hex(assetBytes), learningSeedFluxLogGuideSha256);
    });
  });

  group('标题与分节', () {
    test('H1 与资料标题逐字一致', () {
      expect(
        sourceText.split('\n').first,
        '# $learningSeedMaterialFluxLogGuideTitle',
      );
    });

    test('5 个 `## ` 标题与种子常量逐字且同序', () {
      final List<String> headings = <String>[
        for (final String line in sourceText.split('\n'))
          if (line.startsWith('## ')) line.substring(3),
      ];
      expect(headings, hasLength(learningSeedFluxLogGuideSections.length));
      expect(headings, orderedEquals(learningSeedFluxLogGuideSections));
      for (final String heading in headings) {
        expect(
          heading,
          isNot(contains('\u201C')),
          reason: '分节标题禁用中文弯引号，逐字匹配靠 ASCII 直引号',
        );
      }
    });
  });

  group('内容判据（B44 意见 5）', () {
    test('四大块都在正文里有独立落点', () {
      for (final String keyword in <String>[
        '个人蓝图规划',
        '习惯管理',
        '待办事项管理',
        '复盘',
      ]) {
        expect(sourceText, contains(keyword), reason: '缺少模块：$keyword');
      }
    });

    test('写出模块之间的联动', () {
      expect(sourceText, contains('联动'));
      for (final String keyword in <String>[
        '一个动作只有一个落点',
        '年度目标',
        '时间轴',
        '闭环提示',
      ]) {
        expect(sourceText, contains(keyword), reason: '缺少联动说明：$keyword');
      }
    });

    test('不再把五项管理当作唯一骨架', () {
      // 五条线仍在文中交代，但只作为「分栏」出现；另起四大块 + 联动叙事。
      expect(sourceText, contains('五条线只是'));
      expect(sourceText, contains('不该只是'));
    });
  });
}

/// 标准 SHA-256 的常量表（FIPS 180-4）。
const List<int> _k = <int>[
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, //
  0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
  0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc,
  0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
  0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
  0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
  0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
  0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
  0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

int _rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xffffffff;

/// 极简 SHA-256：`core_db` 的写集不含 `pubspec.yaml`，不能为断言新增
/// `crypto` 依赖，因此自带一份实现；输出与 `Get-FileHash -Algorithm SHA256`
/// 逐字一致（大写十六进制）。
String _sha256Hex(List<int> input) {
  final int bitLength = input.length * 8;
  final int totalLength = ((input.length + 8) ~/ 64 + 1) * 64;
  final Uint8List data = Uint8List(totalLength)
    ..setRange(0, input.length, input);
  data[input.length] = 0x80;
  final ByteData view = ByteData.view(data.buffer);
  view.setUint32(totalLength - 8, (bitLength >>> 32) & 0xffffffff, Endian.big);
  view.setUint32(totalLength - 4, bitLength & 0xffffffff, Endian.big);

  final Uint32List w = Uint32List(64);
  final Uint32List h = Uint32List.fromList(<int>[
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, //
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
  ]);

  for (int chunk = 0; chunk < totalLength; chunk += 64) {
    for (int i = 0; i < 16; i++) {
      w[i] = view.getUint32(chunk + i * 4, Endian.big);
    }
    for (int i = 16; i < 64; i++) {
      final int s0 =
          _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
      final int s1 =
          _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }

    int a = h[0];
    int b = h[1];
    int c = h[2];
    int d = h[3];
    int e = h[4];
    int f = h[5];
    int g = h[6];
    int hh = h[7];

    for (int i = 0; i < 64; i++) {
      final int s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
      final int ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final int t1 = (hh + s1 + ch + _k[i] + w[i]) & 0xffffffff;
      final int s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
      final int maj = (a & b) ^ (a & c) ^ (b & c);
      final int t2 = (s0 + maj) & 0xffffffff;

      hh = g;
      g = f;
      f = e;
      e = (d + t1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & 0xffffffff;
    }

    h[0] = (h[0] + a) & 0xffffffff;
    h[1] = (h[1] + b) & 0xffffffff;
    h[2] = (h[2] + c) & 0xffffffff;
    h[3] = (h[3] + d) & 0xffffffff;
    h[4] = (h[4] + e) & 0xffffffff;
    h[5] = (h[5] + f) & 0xffffffff;
    h[6] = (h[6] + g) & 0xffffffff;
    h[7] = (h[7] + hh) & 0xffffffff;
  }

  return <String>[
    for (final int v in h) v.toRadixString(16).padLeft(8, '0'),
  ].join().toUpperCase();
}