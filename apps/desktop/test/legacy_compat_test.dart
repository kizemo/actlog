// B65 改名后的**旧名兼容**回归测试。
//
// 覆盖派工书 §5.2 的迁移与兼容契约：
//   ① 新库名 `fluxlog.db`；两代旧库名 `actlog.db` / `practilog.db` **只读**，
//      首次运行时被复制到新名下，旧文件保留；
//   ② 新 `FLUXLOG_TEXT_SCALE` 生效，旧 `ACTLOG_TEXT_SCALE` / `PRACTILOG_TEXT_SCALE`
//      **仍生效**；
//   ③ 旧目录分段常量与旧环境变量名一律保留（公开契约，验收装置仍在用）。
//
// 另附环境变量兜底（DATA_DIR / SELFTEST / TOAST_PROBE）的三代优先级，
// 防止后续改动把旧名兜底悄悄删掉。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/app.dart';
import 'package:fluxlog/src/app_paths.dart';
import 'package:fluxlog/src/selftest.dart';
import 'package:fluxlog/src/toast_probe.dart';
import 'package:path/path.dart' as p;

void main() {
  final scratch = <Directory>[];

  Directory makeTemp(String tag) {
    final d = Directory.systemTemp.createTempSync('fluxlog_legacy_$tag');
    scratch.add(d);
    return d;
  }

  tearDown(() {
    for (final d in scratch) {
      try {
        if (d.existsSync()) d.deleteSync(recursive: true);
      } on Object {
        // 清理失败不影响后续用例；系统临时目录会自己回收。
      }
    }
    scratch.clear();
  });

  group('旧名常量（刻意保留）', () {
    test('新库名与两代旧库名都在', () {
      expect(kDbFileName, 'fluxlog.db');
      expect(kLegacyDbFileName, 'actlog.db');
      expect(kLegacyDbFileNameV1, 'practilog.db');
    });

    test('旧库名顺序表只含两代旧名，且不含新名', () {
      expect(kLegacyDbFileNames, <String>['actlog.db', 'practilog.db']);
      expect(kLegacyDbFileNames.contains(kDbFileName), isFalse);
    });

    test('旧目录分段常量都在', () {
      expect(kLegacyAppDataDirSegments, <String>['com.actlog', 'actlog']);
      expect(kLegacyAppDataDirSegmentsV1, <String>['com.practiclog', 'practilog']);
      expect(kLegacyProgramDataDirSegments, <String>['actlog']);
      expect(kLegacyProgramDataDirSegmentsV1, <String>['practilog']);
      expect(kLegacyFallbackDataDirSegments, <String>[
        'com.actlog',
        'actlog-fallback',
      ]);
      expect(kLegacyFallbackDataDirSegmentsV1, <String>[
        'com.practiclog',
        'practilog-fallback',
      ]);
    });

    test('新目录分段常量是新名', () {
      expect(kProgramDataDirSegments, <String>['fluxlog']);
      expect(kFallbackDataDirSegments, <String>['com.fluxlog.app', 'fluxlog-fallback']);
    });

    test('环境变量名三代齐全，新名优先', () {
      expect(kDataDirEnvVar, 'FLUXLOG_DATA_DIR');
      expect(kLegacyDataDirEnvVar, 'ACTLOG_DATA_DIR');
      expect(kLegacyDataDirEnvVarV1, 'PRACTILOG_DATA_DIR');
    });
  });

  group('旧路径仍能按各代根目录推导出来', () {
    test('%APPDATA% 下的两代旧目录', () {
      final ad = p.join('C:', 'Users', 'u', 'AppData', 'Roaming');
      expect(
        legacyAppDataDirPathFromAppData(ad),
        p.join('C:', 'Users', 'u', 'AppData', 'Roaming', 'com.actlog', 'actlog'),
      );
      expect(
        legacyAppDataDirPathV1FromAppData(ad),
        p.join('C:', 'Users', 'u', 'AppData', 'Roaming', 'com.practiclog', 'practilog'),
      );
    });

    test('%PROGRAMDATA% 下的两代旧目录', () {
      final pd = p.join('C:', 'ProgramData');
      expect(
        legacyProgramDataDirPathFromProgramData(pd),
        p.join('C:', 'ProgramData', 'actlog'),
      );
      expect(
        legacyProgramDataDirPathV1FromProgramData(pd),
        p.join('C:', 'ProgramData', 'practilog'),
      );
    });

    test('%LOCALAPPDATA% 下的两代旧兜底目录', () {
      final la = p.join('C:', 'Users', 'u', 'AppData', 'Local');
      expect(
        legacyFallbackDataDirPathFromLocalAppData(la),
        p.join('C:', 'Users', 'u', 'AppData', 'Local', 'com.actlog', 'actlog-fallback'),
      );
      expect(
        legacyFallbackDataDirPathV1FromLocalAppData(la),
        p.join('C:', 'Users', 'u', 'AppData', 'Local', 'com.practiclog', 'practilog-fallback'),
      );
    });
  });

  group('判据① 旧库可见（三代各搬一次）', () {
    test('第二代旧库 %APPDATA%\\com.actlog\\actlog\\actlog.db 被搬进安装目录', () async {
      final exeHome = makeTemp('exe');
      final appDataHome = makeTemp('appdata');
      final legacyDir = Directory(
        legacyAppDataDirPathFromAppData(appDataHome.path),
      )..createSync(recursive: true);
      // 旧库本体 + WAL 附属文件都在旧位置。
      File(p.join(legacyDir.path, kLegacyDbFileName)).writeAsStringSync('OLDDB');
      File(p.join(legacyDir.path, '$kLegacyDbFileName-wal')).writeAsStringSync('WAL');

      final res = await resolveDataDirectory(
        exePath: p.join(exeHome.path, 'fluxlog.exe'),
        appData: appDataHome.path,
        programData: '',
        localAppData: '',
      );

      expect(res.layout, DataDirLayout.install);
      // 数据可见：不是空库，而是旧库那份内容。
      expect(File(p.join(res.dir.path, kDbFileName)).readAsStringSync(), 'OLDDB');
      // WAL 里的未合并写入也要跟着搬，否则丢最近数据。
      expect(
        File(p.join(res.dir.path, '$kDbFileName-wal')).readAsStringSync(),
        'WAL',
      );
      // 旧文件保留（复制而非移动），保留退回旧版本构建的能力。
      expect(
        File(p.join(legacyDir.path, kLegacyDbFileName)).existsSync(),
        isTrue,
      );
      expect(res.notes.any((n) => n.startsWith('migrated fluxlog.db')), isTrue);
    });

    test('第三代旧库 %APPDATA%\\com.practiclog\\practilog\\practilog.db 同样搬得动', () async {
      final exeHome = makeTemp('exe2');
      final appDataHome = makeTemp('appdata2');
      final legacyDir = Directory(
        legacyAppDataDirPathV1FromAppData(appDataHome.path),
      )..createSync(recursive: true);
      File(p.join(legacyDir.path, kLegacyDbFileNameV1)).writeAsStringSync('OLDDB2');

      final res = await resolveDataDirectory(
        exePath: p.join(exeHome.path, 'fluxlog.exe'),
        appData: appDataHome.path,
        programData: '',
        localAppData: '',
      );
      expect(File(p.join(res.dir.path, kDbFileName)).readAsStringSync(), 'OLDDB2');
    });

    test('新位置已有库时不搬（不许用旧快照覆盖新数据）', () async {
      final exeHome = makeTemp('exe3');
      final dataDir = Directory(
        userDataDirPathFromExe(p.join(exeHome.path, 'fluxlog.exe')),
      )..createSync(recursive: true);
      File(p.join(dataDir.path, kDbFileName)).writeAsStringSync('NEW');
      final appDataHome = makeTemp('appdata3');
      final legacyDir = Directory(
        legacyAppDataDirPathFromAppData(appDataHome.path),
      )..createSync(recursive: true);
      File(p.join(legacyDir.path, kLegacyDbFileName)).writeAsStringSync('OLD');

      final res = await resolveDataDirectory(
        exePath: p.join(exeHome.path, 'fluxlog.exe'),
        appData: appDataHome.path,
        programData: '',
        localAppData: '',
      );
      expect(File(p.join(res.dir.path, kDbFileName)).readAsStringSync(), 'NEW');
      expect(res.notes, contains('legacy migration not needed'));
    });
  });

  group('判据② 环境变量新名优先、旧名兜底', () {
    test('新 FLUXLOG_TEXT_SCALE 生效', () {
      expect(
        resolveTextScaleFromEnvironment(<String, String>{'FLUXLOG_TEXT_SCALE': '2'}),
        2.0,
      );
    });

    test('旧 ACTLOG_TEXT_SCALE 仍生效', () {
      expect(
        resolveTextScaleFromEnvironment(<String, String>{'ACTLOG_TEXT_SCALE': '2'}),
        2.0,
      );
    });

    test('旧 PRACTILOG_TEXT_SCALE 仍生效（回归）', () {
      expect(
        resolveTextScaleFromEnvironment(<String, String>{'PRACTILOG_TEXT_SCALE': '2'}),
        2.0,
      );
    });

    test('三个都设时新名优先', () {
      expect(
        resolveTextScaleFromEnvironment(<String, String>{
          'FLUXLOG_TEXT_SCALE': '1.5',
          'ACTLOG_TEXT_SCALE': '2',
          'PRACTILOG_TEXT_SCALE': '3',
        }),
        1.5,
      );
    });

    test('都没设时是 1.0', () {
      expect(resolveTextScaleFromEnvironment(<String, String>{}), 1.0);
    });

    test('旧 PRACTILOG_DATA_DIR 仍能钉住数据目录', () {
      expect(
        dataDirOverrideFromArgs(
          <String>[],
          environment: <String, String>{'PRACTILOG_DATA_DIR': 'E:\\old'},
        ),
        'E:\\old',
      );
    });

    test('三代 DATA_DIR 同时存在时新名优先', () {
      expect(
        dataDirOverrideFromArgs(
          <String>[],
          environment: <String, String>{
            'FLUXLOG_DATA_DIR': 'E:\\new',
            'ACTLOG_DATA_DIR': 'E:\\mid',
            'PRACTILOG_DATA_DIR': 'E:\\old',
          },
        ),
        'E:\\new',
      );
    });

    test('旧 PRACTILOG_SELFTEST / ACTLOG_SELFTEST 仍能开自检', () {
      expect(
        selftestRequested(
          <String>[],
          environment: <String, String>{'PRACTILOG_SELFTEST': '1'},
        ),
        isTrue,
      );
      expect(
        selftestRequested(
          <String>[],
          environment: <String, String>{'ACTLOG_SELFTEST': '1'},
        ),
        isTrue,
      );
    });

    test('新 FLUXLOG_SELFTEST 也能开自检', () {
      expect(
        selftestRequested(
          <String>[],
          environment: <String, String>{'FLUXLOG_SELFTEST': '1'},
        ),
        isTrue,
      );
    });

    test('旧 PRACTILOG_TOAST_PROBE / ACTLOG_TOAST_PROBE 仍能开 toast 探针', () {
      expect(
        toastProbeRequested(
          <String>[],
          environment: <String, String>{'PRACTILOG_TOAST_PROBE': '1'},
        ),
        isTrue,
      );
      expect(
        toastProbeRequested(
          <String>[],
          environment: <String, String>{'ACTLOG_TOAST_PROBE': 'true'},
        ),
        isTrue,
      );
    });

    test('新 FLUXLOG_TOAST_PROBE 也能开 toast 探针', () {
      expect(
        toastProbeRequested(
          <String>[],
          environment: <String, String>{'FLUXLOG_TOAST_PROBE': '1'},
        ),
        isTrue,
      );
    });
  });
}
