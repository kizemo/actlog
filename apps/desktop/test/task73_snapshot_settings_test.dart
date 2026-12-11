// apps/desktop/test/task73_snapshot_settings_test.dart
//
// B73 · W2 —— 设置页「数据快照」分组。
//
// 纪律：只用**写集内**的文件与既有 provider。快照要碰的三样东西（真实数据
// 目录 / drift 句柄 / 进程退出）全部由 `_FakeSnapshotService` 顶替：
//   · 测试进程不会被 `exit(0)` 掉；
//   · 不碰本机数据目录，也不写任何真实快照文件。
// 真实落盘验证（真的备份出 .db、真的恢复）走 core_db 侧的测试与手工脚本，
// 不在本文件里假装。
import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:fluxlog/src/app_paths.dart';
import 'package:fluxlog/src/data/snapshot_service.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/pages/settings_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_harness.dart';

/// 固定「今天」，让页面里依赖日期的部分不跟真实时钟跑。
const String _today = '2026-11-09';

/// 系统集成的假实现：只记调用，不碰系统。
final class _FakeSystem implements SystemIntegration {
  final List<String> calls = <String>[];

  String? bootValue;
  bool bootOk = true;
  bool shortcutOk = true;

  @override
  String executablePath() => r'C:\fake\fluxlog.exe';

  @override
  Future<bool> setLaunchOnBoot(bool enabled) async {
    calls.add('setLaunchOnBoot($enabled)');
    if (bootOk) {
      bootValue = enabled ? r'"C:\fake\fluxlog.exe"' : null;
    }
    return bootOk;
  }

  @override
  Future<String?> readLaunchOnBoot() async {
    calls.add('readLaunchOnBoot');
    return bootValue;
  }

  @override
  Future<bool> createDesktopShortcut() async {
    calls.add('createDesktopShortcut');
    return shortcutOk;
  }

  @override
  Future<bool> openUrl(String url) async {
    calls.add('openUrl($url)');
    return true;
  }
}

/// 快照服务的假实现：一切结果由用例摆布，`calls` 记下调用顺序。
final class _FakeSnapshotService implements SnapshotService {
  _FakeSnapshotService({Directory? dataDir})
      : dataDir = dataDir ?? Directory('fake-data');

  /// 模拟内存库：`dataDirectory()` 返回 null（页面应给「取不到数据目录」）。
  _FakeSnapshotService.withoutDataDir() : dataDir = null;

  /// `dataDirectory()` 的返回值；null 模拟内存库。
  final Directory? dataDir;

  SnapshotListResult listResult = const SnapshotListResult(
    snapshots: <SnapshotInfo>[],
    skippedPaths: <String>[],
    directoryMissing: false,
  );

  /// 校验要返回什么（不设就抛，避免用例忘了摆结果却静默通过）。
  SnapshotInfo? verifyResult;

  RestoreInfo restoreResult = const RestoreInfo(
    restored: true,
    backupPath: null,
    sidecarsRemoved: false,
  );

  /// 非 null 时让 `restore` 抛这个错误（覆盖「失败也要退出」）。
  Object? restoreError;

  /// 非 null 时让 `list` 抛这个错误。
  Object? listError;

  /// 全部调用的顺序表；恢复用例靠它断言「先关句柄再覆盖」。
  final List<String> calls = <String>[];

  @override
  Future<Directory?> dataDirectory() async {
    calls.add('dataDirectory');
    return dataDir;
  }

  @override
  Future<SnapshotListResult> list(Directory directory) async {
    calls.add('list:${directory.path}');
    final Object? error = listError;
    if (error != null) {
      throw error;
    }
    return listResult;
  }

  @override
  Future<SnapshotInfo> create({
    required File live,
    required Directory directory,
  }) async {
    calls.add('create:${live.path}->${directory.path}');
    final SnapshotInfo info = SnapshotInfo(
      path: '${directory.path}${Platform.pathSeparator}20261209T114530123Z.db',
      byteLength: 4096,
      integrityOk: true,
      userVersion: 7,
      modifiedAt: DateTime.utc(2026, 12, 9, 11, 45, 30),
    );
    // 备份成功后目录里就多了一份：让紧随其后的重扫能看见它。
    listResult = SnapshotListResult(
      snapshots: <SnapshotInfo>[info, ...listResult.snapshots],
      skippedPaths: listResult.skippedPaths,
      directoryMissing: false,
    );
    return info;
  }

  @override
  Future<SnapshotInfo> verify(File snapshot) async {
    calls.add('verify:${snapshot.path}');
    final SnapshotInfo? result = verifyResult;
    if (result == null) {
      throw StateError('verifyResult 未设置');
    }
    return result;
  }

  @override
  Future<RestoreInfo> restore({
    required File snapshot,
    required File live,
  }) async {
    calls.add('restore:${snapshot.path}->${live.path}');
    final Object? error = restoreError;
    if (error != null) {
      throw error;
    }
    return restoreResult;
  }

  @override
  Future<void> openDirectory(Directory directory) async {
    calls.add('openDirectory:${directory.path}');
  }

  @override
  Future<void> closeDatabase() async {
    calls.add('closeDatabase');
  }

  @override
  Future<void> quit() async {
    calls.add('quit');
  }
}

/// 内存真库 + 真仓储 + 固定今天 + 假快照服务。
final class _Harness {
  _Harness._(this.container, this.snapshots);

  final ProviderContainer container;
  final _FakeSnapshotService snapshots;

  static _Harness create({_FakeSnapshotService? snapshots}) {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'task73-snapshot-test');
    final fake = snapshots ?? _FakeSnapshotService();
    final container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => _today),
        systemIntegrationProvider.overrideWithValue(_FakeSystem()),
        snapshotServiceProvider.overrideWithValue(fake),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, fake);
  }

  Future<void> mount(WidgetTester tester) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: l10nScope(_settingsHost()),
      ),
    );
  }
}

/// 设置页是壳内内容体（没有自己的 `Scaffold`），测试里给它一个滚动视口。
Widget _settingsHost() {
  return const MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: SettingsPage()),
    ),
  );
}

/// 挂起设置页并切到「数据快照」标签（B75 起快照控件只在该标签下渲染）。
Future<void> _mountWithSnapshots(WidgetTester tester, _Harness h) async {
  await h.mount(tester);
  await _settle(tester);
  await tester.tap(find.byKey(_key('settings-tab-snapshots')));
  await _settle(tester);
}

void _useTallSurface(WidgetTester tester) {
  // 本页是竖排长表，新增分组落在下半截：默认 800x600 会让按钮落到视口外，
  // `tap` 就变成「点不到」。
  tester.view.physicalSize = const Size(1400, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等真库写入 / 首帧回调里的异步刷新回来。
///
/// 不用 `pumpAndSettle`：drift 的流订阅会让它永远等不到「没有待处理帧」。
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// 开局 + 让确认弹窗的进出过渡走完。
Future<void> _pumpDialog(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}

ValueKey<String> _key(String value) => ValueKey<String>(value);

/// `_ActionButton` 传 null 的 `onTap` 表示不可用；这里按最近的 `InkWell`
/// 读实际值，而不是只看控件在不在。
bool _actionEnabled(WidgetTester tester, String key) {
  final Finder ink = find.ancestor(
    of: find.byKey(_key(key)),
    matching: find.byType(InkWell),
  );
  return tester.widget<InkWell>(ink.first).onTap != null;
}

SnapshotInfo _snapshot({
  required String path,
  int byteLength = 2048,
  bool integrityOk = true,
  DateTime? modifiedAt,
}) {
  return SnapshotInfo(
    path: path,
    byteLength: byteLength,
    integrityOk: integrityOk,
    userVersion: 7,
    modifiedAt: modifiedAt,
  );
}

void main() {
  final AppLocalizations zh = AppLocalizations.forLanguage(AppLanguage.zh);

  testWidgets('B73 快照分组：标题与五个控件都在，未选中时校验/恢复不可点',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final _Harness h = _Harness.create();
    await _mountWithSnapshots(tester, h);

    // B75 起「数据快照」既是标签文案也是区块标题 ⇒ 两份。
    expect(find.text(zh.sectionSnapshots), findsWidgets);
    for (final String key in <String>[
      'settings-snapshot-backup',
      'settings-snapshot-refresh',
      'settings-snapshot-verify',
      'settings-snapshot-restore',
      'settings-snapshot-open-dir',
    ]) {
      expect(find.byKey(_key(key)), findsOneWidget, reason: '缺少控件 $key');
    }

    // 目录空 ⇒ 空态；没有选中项 ⇒ 校验与恢复都点不动。
    expect(find.byKey(_key('settings-snapshot-empty')), findsOneWidget);
    expect(_actionEnabled(tester, 'settings-snapshot-backup'), isTrue);
    expect(_actionEnabled(tester, 'settings-snapshot-refresh'), isTrue);
    expect(_actionEnabled(tester, 'settings-snapshot-open-dir'), isTrue);
    expect(_actionEnabled(tester, 'settings-snapshot-verify'), isFalse);
    expect(_actionEnabled(tester, 'settings-snapshot-restore'), isFalse);
  });

  testWidgets('B73 已有备份：逐条列出，标签带完整性与跳过项说明',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final fake = _FakeSnapshotService();
    fake.listResult = SnapshotListResult(
      snapshots: <SnapshotInfo>[
        _snapshot(
          path: 'ok.db',
          byteLength: 2048,
          modifiedAt: DateTime.utc(2026, 12, 9, 10, 0),
        ),
        _snapshot(path: 'bad.db', integrityOk: false),
      ],
      skippedPaths: const <String>['junk.db'],
      directoryMissing: false,
    );
    final _Harness h = _Harness.create(snapshots: fake);
    await _mountWithSnapshots(tester, h);

    expect(find.byKey(_key('settings-snapshot-empty')), findsNothing);
    expect(find.byKey(_key('settings-snapshot-list')), findsOneWidget);
    expect(find.byKey(_key('settings-snapshot-entry-0')), findsOneWidget);
    expect(find.byKey(_key('settings-snapshot-entry-1')), findsOneWidget);

    String labelOf(String key) {
      return tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(_key(key)),
              matching: find.byType(Text),
            ),
          )
          .data!;
    }

    expect(labelOf('settings-snapshot-entry-0'), contains(zh.snapshotIntegrityOkShort));
    expect(labelOf('settings-snapshot-entry-0'), contains('2.0 KB'));
    expect(labelOf('settings-snapshot-entry-1'), contains(zh.snapshotIntegrityBadShort));

    final Text skipped =
        tester.widget<Text>(find.byKey(_key('settings-snapshot-skipped')));
    expect(skipped.data, contains(zh.snapshotSkipped));
    expect(skipped.data, contains('junk.db'));
  });

  testWidgets('B73 立即备份：走 create、重扫列表、自动选中新快照并报字节数',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final fake = _FakeSnapshotService();
    final _Harness h = _Harness.create(snapshots: fake);
    await _mountWithSnapshots(tester, h);

    await tester.tap(find.byKey(_key('settings-snapshot-backup')));
    await _settle(tester);

    // create 拿到的是运行时 live 库路径与 snapshots 子目录。
    final String createCall =
        fake.calls.firstWhere((String c) => c.startsWith('create:'));
    expect(createCall, contains(kDbFileName));
    expect(createCall, contains(kSnapshotsDirName));

    // 备份后重扫了一次（首帧一次 + 备份后一次）。
    expect(
      fake.calls.where((String c) => c.startsWith('list:')).length,
      2,
    );

    final Text status =
        tester.widget<Text>(find.byKey(_key('settings-snapshot-status')));
    expect(status.data, contains(zh.snapshotBackupDone));
    expect(status.data, contains('4.0 KB'));

    // 新快照自动选中 ⇒ 校验与恢复变为可点。
    expect(_actionEnabled(tester, 'settings-snapshot-verify'), isTrue);
    expect(_actionEnabled(tester, 'settings-snapshot-restore'), isTrue);
  });

  testWidgets('B73 校验：状态行报损坏文案', (WidgetTester tester) async {
    _useTallSurface(tester);
    final fake = _FakeSnapshotService();
    fake.listResult = const SnapshotListResult(
      snapshots: <SnapshotInfo>[
        SnapshotInfo(
          path: 'bad.db',
          byteLength: 1024,
          integrityOk: false,
          userVersion: 7,
        ),
      ],
      skippedPaths: <String>[],
      directoryMissing: false,
    );
    fake.verifyResult = const SnapshotInfo(
      path: 'bad.db',
      byteLength: 1024,
      integrityOk: false,
      userVersion: 7,
    );
    final _Harness h = _Harness.create(snapshots: fake);
    await _mountWithSnapshots(tester, h);

    await tester.tap(find.byKey(_key('settings-snapshot-entry-0')));
    await tester.pump();
    await tester.tap(find.byKey(_key('settings-snapshot-verify')));
    await _settle(tester);

    expect(fake.calls, contains('verify:bad.db'));
    final Text status =
        tester.widget<Text>(find.byKey(_key('settings-snapshot-status')));
    expect(status.data, contains(zh.snapshotIntegrityBad));
  });

  testWidgets('B73 恢复取消：不动库、不恢复、不退出', (WidgetTester tester) async {
    _useTallSurface(tester);
    final fake = _FakeSnapshotService();
    fake.listResult = const SnapshotListResult(
      snapshots: <SnapshotInfo>[
        SnapshotInfo(
          path: 'ok.db',
          byteLength: 2048,
          integrityOk: true,
          userVersion: 7,
        ),
      ],
      skippedPaths: <String>[],
      directoryMissing: false,
    );
    final _Harness h = _Harness.create(snapshots: fake);
    await _mountWithSnapshots(tester, h);

    await tester.tap(find.byKey(_key('settings-snapshot-entry-0')));
    await tester.pump();
    await tester.tap(find.byKey(_key('settings-snapshot-restore')));
    await _pumpDialog(tester);
    expect(
      find.byKey(_key('settings-snapshot-restore-confirm')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(_key('settings-snapshot-restore-cancel')));
    await _pumpDialog(tester);

    expect(fake.calls, isNot(contains('closeDatabase')));
    expect(
      fake.calls.where((String c) => c.startsWith('restore:')),
      isEmpty,
    );
    expect(fake.calls, isNot(contains('quit')));
  });

  testWidgets('B73 恢复确认：先关句柄、再覆盖 live 库、最后退出，且不重开',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final fake = _FakeSnapshotService();
    fake.listResult = const SnapshotListResult(
      snapshots: <SnapshotInfo>[
        SnapshotInfo(
          path: 'ok.db',
          byteLength: 2048,
          integrityOk: true,
          userVersion: 7,
        ),
      ],
      skippedPaths: <String>[],
      directoryMissing: false,
    );
    fake.restoreResult = const RestoreInfo(
      restored: true,
      backupPath: 'live.db.pre-restore-20261209T114530123Z.bak',
      sidecarsRemoved: true,
    );
    final _Harness h = _Harness.create(snapshots: fake);
    await _mountWithSnapshots(tester, h);

    await tester.tap(find.byKey(_key('settings-snapshot-entry-0')));
    await tester.pump();
    await tester.tap(find.byKey(_key('settings-snapshot-restore')));
    await _pumpDialog(tester);
    await tester.tap(find.byKey(_key('settings-snapshot-restore-confirm')));
    await _settle(tester);

    final int closeAt = fake.calls.indexOf('closeDatabase');
    final int restoreAt =
        fake.calls.indexWhere((String c) => c.startsWith('restore:'));
    final int quitAt = fake.calls.indexOf('quit');
    expect(closeAt, isNonNegative);
    expect(restoreAt, greaterThan(closeAt));
    expect(quitAt, greaterThan(restoreAt));
    // 覆盖的是 live 库，不是快照文件。
    expect(fake.calls[restoreAt], endsWith(kDbFileName));
    // 句柄不再重建：整段调用里只有一次 closeDatabase，没有重开。
    expect(
      fake.calls.where((String c) => c == 'closeDatabase').length,
      1,
    );

    final Text status =
        tester.widget<Text>(find.byKey(_key('settings-snapshot-status')));
    expect(status.data, contains(zh.snapshotRestoreDone));
    expect(status.data, contains('live.db.pre-restore-'));
  });

  testWidgets('B73 恢复失败：句柄已关，仍然退出，状态行报失败',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final fake = _FakeSnapshotService();
    fake.listResult = const SnapshotListResult(
      snapshots: <SnapshotInfo>[
        SnapshotInfo(
          path: 'ok.db',
          byteLength: 2048,
          integrityOk: true,
          userVersion: 7,
        ),
      ],
      skippedPaths: <String>[],
      directoryMissing: false,
    );
    fake.restoreError = const FileSystemException('被占用');
    final _Harness h = _Harness.create(snapshots: fake);
    await _mountWithSnapshots(tester, h);

    await tester.tap(find.byKey(_key('settings-snapshot-entry-0')));
    await tester.pump();
    await tester.tap(find.byKey(_key('settings-snapshot-restore')));
    await _pumpDialog(tester);
    await tester.tap(find.byKey(_key('settings-snapshot-restore-confirm')));
    await _settle(tester);

    expect(fake.calls, contains('closeDatabase'));
    expect(fake.calls, contains('quit'));

    final Text status =
        tester.widget<Text>(find.byKey(_key('settings-snapshot-status')));
    expect(status.data, contains(zh.snapshotFailed));
  });

  testWidgets('B73 取不到数据目录：给说明、不扫目录', (WidgetTester tester) async {
    _useTallSurface(tester);
    final fake = _FakeSnapshotService.withoutDataDir();
    final _Harness h = _Harness.create(snapshots: fake);
    await _mountWithSnapshots(tester, h);

    final Text error =
        tester.widget<Text>(find.byKey(_key('settings-snapshot-error')));
    expect(error.data, zh.snapshotNoDataDir);
    expect(fake.calls, contains('dataDirectory'));
    expect(
      fake.calls.where((String c) => c.startsWith('list:')),
      isEmpty,
    );
  });
}