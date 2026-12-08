import 'dart:io';

import 'package:fluxlog/main.dart' as entry;
import 'package:fluxlog/src/app_paths.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/mobile_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// B57 · W2 判别性测试：平台选壳、启动分派互斥、Android 数据目录。
///
/// 每一项都按「好样本 + 坏样本」成对写：好样本证明目标行为成立，坏样本证明
/// 断言不是恒真（把守卫删掉就会红）。
void main() {
  group('平台 → 壳（好/坏样本）', () {
    test('好样本：android → 移动壳', () {
      expect(entry.shellKindFor(TargetPlatform.android), entry.AppShellKind.mobile);
    });

    test('好样本：iOS 也走移动壳', () {
      expect(entry.shellKindFor(TargetPlatform.iOS), entry.AppShellKind.mobile);
    });

    test('坏样本：windows → 桌面壳（证明分派不是恒为移动壳）', () {
      expect(
        entry.shellKindFor(TargetPlatform.windows),
        entry.AppShellKind.desktop,
      );
    });

    test('坏样本：linux/macOS 仍走桌面壳（桌面不回退到移动壳）', () {
      expect(entry.shellKindFor(TargetPlatform.linux), entry.AppShellKind.desktop);
      expect(entry.shellKindFor(TargetPlatform.macOS), entry.AppShellKind.desktop);
    });
  });

  group('启动分派互斥（好/坏样本）', () {
    test('好样本：kind=mobile → 只跑移动启动，桌面启动 0 次', () async {
      var mobileCalls = 0;
      var desktopCalls = 0;
      await entry.dispatchShellStartup(
        kind: entry.AppShellKind.mobile,
        startMobile: () async => mobileCalls++,
        startDesktop: () async => desktopCalls++,
      );
      expect(mobileCalls, 1);
      expect(desktopCalls, 0);
    });

    test('坏样本：kind=desktop → 只跑桌面启动，移动启动 0 次', () async {
      var mobileCalls = 0;
      var desktopCalls = 0;
      await entry.dispatchShellStartup(
        kind: entry.AppShellKind.desktop,
        startMobile: () async => mobileCalls++,
        startDesktop: () async => desktopCalls++,
      );
      expect(desktopCalls, 1);
      expect(mobileCalls, 0);
    });
  });

  group('Android 数据目录（好/坏样本）', () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync('b57_w2_paths_');
    });

    tearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
    });

    /// 造一个「安装目录候选必失败」的 exe 路径：父级是一个普通文件，
    /// `Directory(create(recursive: true))` 一定抛 `FileSystemException`。
    String blockedExePath() {
      final File blocker = File(p.join(root.path, 'blocker'))
        ..writeAsStringSync('x');
      return p.join(blocker.path, 'fluxlog.exe');
    }

    test('好样本：androidSupportDir 生效 —— 不抛 StateError 且不是 exe 同级目录',
        () async {
      final Directory support = Directory(p.join(root.path, 'support'))
        ..createSync(recursive: true);
      final String exe = blockedExePath();

      final DataDirResolution r = await resolveDataDirectory(
        exePath: exe,
        appData: '',
        programData: '',
        localAppData: '',
        androidSupportDir: support.path,
      );

      expect(r.layout, DataDirLayout.androidAppSupport);
      expect(r.dir.path, support.path);
      // 关键反面：不能退回「exe 同级 userdata」（Android 上那是只读安装目录）。
      expect(r.dir.path, isNot(userDataDirPathFromExe(exe)));
      expect(r.notes.join(' '), contains('selected androidAppSupport'));
    });

    test('坏样本：不给 Android 候选时同一组输入抛 StateError（证明新候选是承重的）',
        () async {
      final String exe = blockedExePath();

      await expectLater(
        resolveDataDirectory(
          exePath: exe,
          appData: '',
          programData: '',
          localAppData: '',
        ),
        throwsA(
          isA<StateError>().having(
            (StateError e) => e.message,
            'message',
            contains('no writable data directory'),
          ),
        ),
      );
    });

    test('显式 --data-dir 仍然压过 Android 候选（验收口径不变）', () async {
      final Directory explicitDir = Directory(p.join(root.path, 'explicit'))
        ..createSync(recursive: true);
      final Directory support = Directory(p.join(root.path, 'support'))
        ..createSync(recursive: true);

      final DataDirResolution r = await resolveDataDirectory(
        explicitDir: explicitDir.path,
        exePath: blockedExePath(),
        appData: '',
        programData: '',
        localAppData: '',
        androidSupportDir: support.path,
      );

      expect(r.layout, DataDirLayout.explicit);
      expect(r.dir.path, explicitDir.path);
    });
  });

  group('移动壳', () {
    testWidgets('首屏可见且不崩；没有 ProviderScope 也能渲染', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MobileShellApp(
          language: AppLanguage.zh,
          dataDirPath: '/tmp/fluxlog-data',
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('FluxLog'), findsWidgets);

      final SelectableText shown =
          tester.widget<SelectableText>(find.byType(SelectableText));
      expect(shown.data, '/tmp/fluxlog-data');
    });

    test('移动壳源码不 import 桌面插件（window_manager / tray_manager）', () {
      final String source = _readLibSource('src/mobile_shell.dart');
      // 只看 import 行：注释里提插件名是为了说明纪律，不构成引用。
      final List<String> imports = source
          .split('\n')
          .map((String line) => line.trim())
          .where((String line) => line.startsWith('import '))
          .toList();
      expect(imports, isNotEmpty);
      final String importBlock = imports.join('\n');
      expect(importBlock.contains('window_manager'), isFalse);
      expect(importBlock.contains('tray_manager'), isFalse);
      expect(importBlock.contains('desktop_shell.dart'), isFalse);
    });
  });
}

/// 从若干可能的 CWD 里找到 `lib/` 下的源码（`flutter test` 通常在包根执行）。
String _readLibSource(String relative) {
  final List<String> candidates = <String>[
    p.join('lib', relative),
    p.join('..', 'lib', relative),
    p.join('..', '..', 'lib', relative),
  ];
  for (final String candidate in candidates) {
    final File file = File(candidate);
    if (file.existsSync()) {
      return file.readAsStringSync();
    }
  }
  fail('找不到 $relative 的源码；当前目录=${Directory.current.path}');
}