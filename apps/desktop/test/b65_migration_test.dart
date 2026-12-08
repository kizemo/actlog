// B65 · 改名后的**三代只读搬迁**专项用例。
//
// 派工书 §5.2 的迁移契约逐条落成可执行判据：
//   * 新库名 `fluxlog.db`；两代旧库名 `actlog.db` / `practilog.db` 只作**读取来源**，
//     旧文件**只复制不删**（保留退回旧版本构建的能力）；
//   * 来源优先级固定：二代 %APPDATA% → 三代 %APPDATA% → 二代 %PROGRAMDATA% →
//     三代 %PROGRAMDATA% → 二代 %LOCALAPPDATA% → 三代 %LOCALAPPDATA%，**先命中先用**；
//   * 新位置已有库时**不搬**（不许用旧快照覆盖新数据）；
//   * 显式 `--data-dir` / `FLUXLOG_DATA_DIR` **不搬**（验收目录不混真实数据）。
//
// 每个「搬得动」的用例都配一条**负控**（不该发生的事必须不发生），
// 否则判据没有鉴别力：好样本与坏样本各跑一次才算数。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/app_paths.dart';
import 'package:path/path.dart' as p;

void main() {
  final scratch = <Directory>[];

  Directory makeTemp(String tag) {
    final d = Directory.systemTemp.createTempSync('fluxlog_b65_$tag');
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

  group('库名与来源清单', () {
    test('新库名是 fluxlog.db，两代旧名只作来源', () {
      expect(kDbFileName, 'fluxlog.db');
      expect(kLegacyDbFileNames, <String>['actlog.db', 'practilog.db']);
    });

    test('负控：来源清单里不含新库名（否则会把新库当旧库再搬一次）', () {
      expect(kLegacyDbFileNames.contains(kDbFileName), isFalse);
      expect(kLegacyDbFileNames.contains('fluxlog.db'), isFalse);
    });
  });

  group('三代来源各搬一次', () {
    test('二代来源 %APPDATA%\\com.actlog\\actlog\\actlog.db 被搬成 fluxlog.db', () async {
      final exeHome = makeTemp('exe2gen');
      final appDataHome = makeTemp('ad2gen');
      final legacyDir = Directory(legacyAppDataDirPathFromAppData(appDataHome.path))
        ..createSync(recursive: true);
      File(p.join(legacyDir.path, 'actlog.db')).writeAsStringSync('SECOND');

      final res = await resolveDataDirectory(
        exePath: p.join(exeHome.path, 'fluxlog.exe'),
        appData: appDataHome.path,
        programData: '',
        localAppData: '',
      );

      expect(res.layout, DataDirLayout.install);
      expect(File(p.join(res.dir.path, 'fluxlog.db')).readAsStringSync(), 'SECOND');
      expect(res.notes.any((n) => n.startsWith('migrated fluxlog.db')), isTrue);
      // 负控：旧文件必须还在原地（只复制不删）。
      expect(File(p.join(legacyDir.path, 'actlog.db')).existsSync(), isTrue);
      // 负控：新目录里不得同时留下旧名副本。
      expect(File(p.join(res.dir.path, 'actlog.db')).existsSync(), isFalse);
    });

    test('三代来源 %APPDATA%\\com.practiclog\\practilog\\practilog.db 被搬成 fluxlog.db', () async {
      final exeHome = makeTemp('exe3gen');
      final appDataHome = makeTemp('ad3gen');
      final legacyDir = Directory(legacyAppDataDirPathV1FromAppData(appDataHome.path))
        ..createSync(recursive: true);
      File(p.join(legacyDir.path, 'practilog.db')).writeAsStringSync('THIRD');

      final res = await resolveDataDirectory(
        exePath: p.join(exeHome.path, 'fluxlog.exe'),
        appData: appDataHome.path,
        programData: '',
        localAppData: '',
      );

      expect(File(p.join(res.dir.path, 'fluxlog.db')).readAsStringSync(), 'THIRD');
      expect(File(p.join(legacyDir.path, 'practilog.db')).existsSync(), isTrue);
    });

    test('两代同时存在时优先搬二代（actlog.db），不混搬', () async {
      final exeHome = makeTemp('exe_both');
      final appDataHome = makeTemp('ad_both');
      final second = Directory(legacyAppDataDirPathFromAppData(appDataHome.path))
        ..createSync(recursive: true);
      final third = Directory(legacyAppDataDirPathV1FromAppData(appDataHome.path))
        ..createSync(recursive: true);
      File(p.join(second.path, 'actlog.db')).writeAsStringSync('SECOND');
      File(p.join(third.path, 'practilog.db')).writeAsStringSync('THIRD');

      final res = await resolveDataDirectory(
        exePath: p.join(exeHome.path, 'fluxlog.exe'),
        appData: appDataHome.path,
        programData: '',
        localAppData: '',
      );

      expect(File(p.join(res.dir.path, 'fluxlog.db')).readAsStringSync(), 'SECOND');
      // 负控：三代那份不得被搬进来（混搬会把两代数据搅在一起）。
      expect(File(p.join(res.dir.path, 'fluxlog.db')).readAsStringSync(), isNot('THIRD'));
    });

    test('来源顺序：%APPDATA% 先于 %PROGRAMDATA%', () async {
      final exeHome = makeTemp('exe_order');
      final appDataHome = makeTemp('ad_order');
      final programDataHome = makeTemp('pd_order');
      final adDir = Directory(legacyAppDataDirPathFromAppData(appDataHome.path))
        ..createSync(recursive: true);
      final pdDir = Directory(legacyProgramDataDirPathFromProgramData(programDataHome.path))
        ..createSync(recursive: true);
      File(p.join(adDir.path, 'actlog.db')).writeAsStringSync('FROM_APPDATA');
      File(p.join(pdDir.path, 'actlog.db')).writeAsStringSync('FROM_PROGRAMDATA');

      final res = await resolveDataDirectory(
        exePath: p.join(exeHome.path, 'fluxlog.exe'),
        appData: appDataHome.path,
        programData: programDataHome.path,
        localAppData: '',
      );

      expect(File(p.join(res.dir.path, 'fluxlog.db')).readAsStringSync(), 'FROM_APPDATA');
    });

    test('WAL 附属文件随主库一起搬', () async {
      final exeHome = makeTemp('exe_wal');
      final appDataHome = makeTemp('ad_wal');
      final legacyDir = Directory(legacyAppDataDirPathFromAppData(appDataHome.path))
        ..createSync(recursive: true);
      File(p.join(legacyDir.path, 'actlog.db')).writeAsStringSync('DB');
      File(p.join(legacyDir.path, 'actlog.db-wal')).writeAsStringSync('WAL');
      File(p.join(legacyDir.path, 'actlog.db-shm')).writeAsStringSync('SHM');

      final res = await resolveDataDirectory(
        exePath: p.join(exeHome.path, 'fluxlog.exe'),
        appData: appDataHome.path,
        programData: '',
        localAppData: '',
      );

      expect(File(p.join(res.dir.path, 'fluxlog.db')).readAsStringSync(), 'DB');
      expect(File(p.join(res.dir.path, 'fluxlog.db-wal')).readAsStringSync(), 'WAL');
      expect(File(p.join(res.dir.path, 'fluxlog.db-shm')).readAsStringSync(), 'SHM');
    });
  });

  group('不该搬的时候就不搬', () {
    test('新位置已有库时不搬（旧快照不得覆盖新数据）', () async {
      final exeHome = makeTemp('exe_exist');
      final dataDir = Directory(userDataDirPathFromExe(p.join(exeHome.path, 'fluxlog.exe')))
        ..createSync(recursive: true);
      File(p.join(dataDir.path, 'fluxlog.db')).writeAsStringSync('NEW');
      final appDataHome = makeTemp('ad_exist');
      final legacyDir = Directory(legacyAppDataDirPathFromAppData(appDataHome.path))
        ..createSync(recursive: true);
      File(p.join(legacyDir.path, 'actlog.db')).writeAsStringSync('OLD');

      final res = await resolveDataDirectory(
        exePath: p.join(exeHome.path, 'fluxlog.exe'),
        appData: appDataHome.path,
        programData: '',
        localAppData: '',
      );

      expect(File(p.join(res.dir.path, 'fluxlog.db')).readAsStringSync(), 'NEW');
      expect(res.notes, contains('legacy migration not needed'));
      expect(res.notes.any((n) => n.startsWith('migrated')), isFalse);
    });

    test('三代来源都没有时不搬，也不凭空造库', () async {
      final exeHome = makeTemp('exe_none');
      final appDataHome = makeTemp('ad_none');
      // 目录存在但里面没有旧库。
      Directory(legacyAppDataDirPathFromAppData(appDataHome.path))
          .createSync(recursive: true);
      Directory(legacyAppDataDirPathV1FromAppData(appDataHome.path))
          .createSync(recursive: true);

      final res = await resolveDataDirectory(
        exePath: p.join(exeHome.path, 'fluxlog.exe'),
        appData: appDataHome.path,
        programData: '',
        localAppData: '',
      );

      expect(res.notes, contains('legacy migration not needed'));
      expect(res.notes.any((n) => n.startsWith('migrated')), isFalse);
      expect(File(p.join(res.dir.path, 'fluxlog.db')).existsSync(), isFalse);
    });

    test('显式 --data-dir 不搬（验收目录不混真实数据）', () async {
      final explicitHome = makeTemp('exp');
      final explicit = p.join(explicitHome.path, 'given');
      final appDataHome = makeTemp('ad_exp');
      final legacyDir = Directory(legacyAppDataDirPathFromAppData(appDataHome.path))
        ..createSync(recursive: true);
      File(p.join(legacyDir.path, 'actlog.db')).writeAsStringSync('REAL');

      final res = await resolveDataDirectory(
        explicitDir: explicit,
        exePath: p.join(makeTemp('exe_exp').path, 'fluxlog.exe'),
        appData: appDataHome.path,
        programData: '',
        localAppData: '',
      );

      expect(res.layout, DataDirLayout.explicit);
      expect(File(p.join(explicit, 'fluxlog.db')).existsSync(), isFalse);
      expect(res.notes.any((n) => n.startsWith('migrated')), isFalse);
      // 负控：旧库原地未动。
      expect(File(p.join(legacyDir.path, 'actlog.db')).readAsStringSync(), 'REAL');
    });
  });

  group('环境变量三代优先级', () {
    test('FLUXLOG_DATA_DIR > ACTLOG_DATA_DIR > PRACTILOG_DATA_DIR', () {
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
      expect(
        dataDirOverrideFromArgs(
          <String>[],
          environment: <String, String>{
            'ACTLOG_DATA_DIR': 'E:\\mid',
            'PRACTILOG_DATA_DIR': 'E:\\old',
          },
        ),
        'E:\\mid',
      );
      expect(
        dataDirOverrideFromArgs(
          <String>[],
          environment: <String, String>{'PRACTILOG_DATA_DIR': 'E:\\old'},
        ),
        'E:\\old',
      );
    });

    test('命令行 --data-dir 仍压过环境变量', () {
      expect(
        dataDirOverrideFromArgs(
          <String>['--data-dir=E:\\cli'],
          environment: <String, String>{'FLUXLOG_DATA_DIR': 'E:\\new'},
        ),
        'E:\\cli',
      );
    });
  });
}
