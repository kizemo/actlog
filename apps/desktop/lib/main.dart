import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import 'src/app.dart';
import 'src/app_paths.dart';
import 'src/desktop_shell.dart';
import 'src/l10n/app_localizations.dart';
import 'src/mobile_shell.dart';
import 'src/notification_init.dart';
import 'src/providers.dart';
import 'src/reminders/reminder_scheduler.dart';
import 'src/selftest.dart';
import 'src/toast_probe.dart';

/// 启动时选用的壳。
///
/// 「桌面壳」= 窗口 / 托盘 / 任务栏按钮名那一整套 Windows 专属行为；
/// 「移动壳」= 最小可运行界面，**一行桌面插件代码都不执行**。
enum AppShellKind {
  /// Windows / Linux / macOS：沿用现有桌面壳。
  desktop,

  /// Android / iOS：移动壳。
  mobile,
}

/// 由目标平台决定用哪个壳。
///
/// 为什么按平台而不是按「有没有桌面插件」判断：`window_manager` /
/// `tray_manager` 在 Android 上没有平台实现，被调用即 `MissingPluginException`；
/// 而 `if (dart.library.io)` 条件导入在 Android 上同样命中桌面分支（两边都有
/// `dart:io`），所以只能在运行时判平台。
///
/// 纯函数（不读环境、不碰插件），便于单测直接注入平台。
AppShellKind shellKindFor(TargetPlatform platform) => switch (platform) {
      TargetPlatform.android || TargetPlatform.iOS => AppShellKind.mobile,
      _ => AppShellKind.desktop,
    };

/// 在 `runApp` 之前分派启动链路：移动壳与桌面壳**互斥**。
///
/// 桌面专属初始化（窗口标题、窗口选项、托盘、任务栏按钮名）只出现在
/// [startDesktop] 里；[startMobile] 分支一行都不碰，因此 Android 冷启动不会
/// 触发 `MissingPluginException`。抽成独立函数是为了让这条互斥性可以被单测
/// 直接断言（好/坏样本各一次）。
Future<void> dispatchShellStartup({
  required AppShellKind kind,
  required Future<void> Function() startMobile,
  required Future<void> Function() startDesktop,
}) =>
    switch (kind) {
      AppShellKind.mobile => startMobile(),
      AppShellKind.desktop => startDesktop(),
    };

/// 解析「首次 Show 之前」要用的界面语言：读 `settings` 表里的 `locale` 行。
///
/// 为什么必须在 [runApp] 之前解析：[setupDesktopShell] 会在窗口 show 之前推一次
/// 窗口标题与任务栏按钮名，而 Windows shell 会拿第一次读到的名字做缓存。
/// 启动时若一律按 zh 推 `FluxLog`，en 态用户的任务栏就永远挂着中文前缀
/// （Task 47 W1c-3 实测：三臂读数逐字相同 ⇒ 语言压根没进到这条链路）。
///
/// 解析口径与 `currentPreferencesProvider` 完全同源：同一张 `settings` 表、
/// 同一行 `locale`、同一个 [AppLanguage.fromCode]，所以「首推」与「设置页显示」
/// 不会各说各话。读库失败一律回落 zh —— 启动链路不能被偏好读取拖垮。
Future<AppLanguage> resolveStartupLanguage(FluxLogDatabase db) async {
  try {
    final String? code =
        await FluxLogRepositories(db).settings.get(settingsKeyLocale);
    return AppLanguage.fromCode(code);
  } catch (_) {
    return AppLanguage.zh;
  }
}

/// 解析「首次 Show 之前」要不要用深色托盘图标：读 `settings` 表里的
/// `theme_mode` 行。
///
/// 托盘图标随主题切换（浅色主题用深色标，深色主题用浅色标），而托盘是在
/// `runApp()` 之前建立的 —— 那一刻还没有 ThemeData，只能直接读偏好。
/// 口径与设置页完全同源（同一张表、同一行、同一个 `parseThemeMode`）。
/// `system` 档回落系统亮度；读库失败一律回落浅色（托盘图标只是外观，
/// 失败不该拖垮启动链路）。
Future<bool> resolveStartupDarkTheme(FluxLogDatabase db) async {
  try {
    final String? code =
        await FluxLogRepositories(db).settings.get(settingsKeyThemeMode);
    final ThemeMode mode = AppPreferences.parseThemeMode(code);
    if (mode == ThemeMode.dark) {
      return true;
    }
    if (mode == ThemeMode.light) {
      return false;
    }
    return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
  } catch (_) {
    return false;
  }
}

/// 移动端启动期「建库 → 写入 → 读回」自证。
///
/// 为什么需要它：W2 的移动壳首屏只显示数据目录，「应用起来了」并不等于「数据库
/// 跑通了」——启动期读偏好的失败被 [resolveStartupLanguage] 兜成 zh，所以单看界面
/// 无法区分「库能用」与「库打不开但被兜底」。
///
/// 这里做一次真实往返：往 `settings` 表写一行 `token`，再用**同一个 key** 读回来
/// 比对。`token` 取当前微秒时间戳，**每次启动都不同**，因此「读回值 == 写入值」
/// 排除了常量、缓存与预置数据的可能；而写不进去（库只读 / 引擎没加载 / 表不存在）
/// 会直接抛异常，不会静默成功。
///
/// 证据落两个通道，都是真机可直接抓的：数据目录里的 `fluxlog_startup.log`
/// （`run-as` 可读，进程退出后仍在）与 logcat（`debugPrint`，tag = flutter）。
///
/// 失败**不抛出**：一次自检不该把应用拖崩；失败同样打一行 `database.selfcheck=FAIL`
/// 并附原因，让判据变红，而不是变成「应用崩了、看不出为什么」。
Future<void> logDatabaseSelfProof({
  required FluxLogDatabase db,
  required File dbFile,
  required Directory dataDir,
}) async {
  const String table = 'settings';
  const String key = 'startup.selfcheck.last';
  final String token = DateTime.now().microsecondsSinceEpoch.toString();
  try {
    final FluxLogRepositories repos = FluxLogRepositories(db);
    await repos.settings.set(key, token);
    final String? readBack = await repos.settings.get(key);

    // 直接用 drift 问引擎：能答出来说明 native 库确实被加载了，且 schema 已建好。
    const String tableCountSql =
        "SELECT COUNT(*) AS c FROM sqlite_master "
        "WHERE type = 'table' AND name NOT LIKE 'sqlite_%'";
    final String engine =
        (await db.customSelect('SELECT sqlite_version() AS v').getSingle())
            .data['v'] as String;
    final int tables =
        (await db.customSelect(tableCountSql).getSingle()).data['c'] as int;

    final bool match = readBack == token;
    final String line =
        'database.selfcheck=${match ? 'OK' : 'MISMATCH'} '
        'engine=sqlite/$engine tables=$tables '
        'path=${dbFile.absolute.path} table=$table written=1 '
        'readback=$readBack match=$match';
    debugPrint(line);
    await logStartupLine(dataDir, line);
  } on Object catch (e) {
    final String line = 'database.selfcheck=FAIL '
        'path=${dbFile.absolute.path} table=$table written=0 reason=$e';
    debugPrint(line);
    await logStartupLine(dataDir, line);
  }
}

/// 应用入口：解析数据目录 → 打开 SQLite → 按平台选壳并注入 Riverpod 作用域。
///
/// 命令行参数与环境变量：
/// * `--selftest`（或 `ACTLOG_SELFTEST=1`）→ 跑一次自检并退出；
/// * `--toast-probe`（或 `ACTLOG_TOAST_PROBE=1`）→ 发一条探针通知并退出；
/// * `--data-dir=<path>`（或 `ACTLOG_DATA_DIR`）→ 把数据目录钉死在该路径，
///   供验收与自测使用；该档位**不触发**旧库搬迁；
/// * `ACTLOG_TEXT_SCALE=<倍数>` → 全局字号缩放（`2` = 200%），非法值回落
///   100%；只影响本进程的 `MediaQuery.textScaler`，**不改用户的系统环境**；
/// * 不带开关 → 正常启动，**不做**任何自检。
///
/// 数据目录：桌面（Windows/Linux/macOS）仍走「安装目录内 `userdata` 优先」的
/// 老语义，详见 [resolveDataDirectory] 的候选优先级说明；Android 上那些候选
/// 全部不可写（APK 安装目录只读、`%PROGRAMDATA%` / `%LOCALAPPDATA%` 不存在），
/// 因此在显式目录之后插一档 `path_provider` 的应用私有目录。
Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  final AppShellKind shellKind = shellKindFor(defaultTargetPlatform);
  final bool isMobile = shellKind == AppShellKind.mobile;

  final resolution = await resolveDataDirectory(
    explicitDir: dataDirOverrideFromArgs(args),
    // 只在移动壳上问 `path_provider`；桌面不传，候选顺序与语义保持原样。
    androidSupportDir: isMobile ? await androidSupportDirectoryPath() : null,
    dbFileName: kDbFileName,
  );
  final dataDir = resolution.dir;
  final dbFile = File(p.join(dataDir.path, kDbFileName));

  if (selftestRequested(args)) {
    exit(
      await runSelfTest(supportDir: dataDir, dbFile: dbFile),
    );
  }

  // Toast 探针（P1 §16.5 验证用）：刻意放在建库与建托盘之前，
  // 保证探针既不碰用户真实库、也不影响正常启动路径。
  if (toastProbeRequested(args)) {
    exit(
      await runToastProbe(supportDir: dataDir),
    );
  }

  // 先把「数据到底落在哪」写进启动日志：这条证据不依赖 stdout，且日志本身就在
  // 数据目录里，是真机判定 layout 的唯一可靠入口。移动端同样写这一行。
  await logStartupLine(
    dataDir,
    'data.layout=${resolution.layout.name} dir=${dataDir.path} '
        'notes=${resolution.notes.join('; ')}',
  );

  final db = openFluxLogDatabase(dbFile);

  // W3：移动端启动期必须留下「真的建库 → 写进去 → 读回来」的正向自证。
  // 只在移动壳执行，桌面启动行为一字不改（桌面另有 1400+ 测试覆盖）。
  if (isMobile) {
    await logDatabaseSelfProof(db: db, dbFile: dbFile, dataDir: dataDir);
  }

  // 首次 Show 之前先把持久化语言解析出来：标题 / 任务栏按钮名只在这一步推送一次
  // （见 setupDesktopShell），推错就得等重启才会改。
  final AppLanguage language = await resolveStartupLanguage(db);

  // 托盘图标随主题切换：托盘在 runApp 之前建立，那一刻还没有 ThemeData，
  // 所以直接读偏好（与设置页同源：同一张表、同一行、同一个 parseThemeMode）。
  final bool darkTheme = await resolveStartupDarkTheme(db);

  // 裁定 B：字号 200% 走环境变量，只在本进程的 MediaQuery 上层施加。
  final double textScale = resolveTextScaleFromEnvironment(Platform.environment);

  await dispatchShellStartup(
    kind: shellKind,
    startMobile: () async {
      runApp(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MobileShellApp(
            language: language,
            textScale: textScale,
            dataDirPath: dataDir.path,
          ),
        ),
      );
      // W2：Android 13+ 运行时申请 `POST_NOTIFICATIONS` → 建 NotificationChannel
      // → 发一条本地通知，全部走 `MethodChannel` 原生实现（不引第三方插件）。
      // 非 Android 平台返回 null：不碰通道、不打印契约行，桌面端零改动。
      final NotificationPermission? permission = await initNotifications();
      if (permission != null) {
        final String line = notificationInitLine(permission);
        debugPrint(line);
        await logStartupLine(dataDir, line);
      }
      // B79：计划条目提醒调度。Android 侧负责未来 7 天内的
      // `notify.schedule/cancel` 排期与重排；桌面侧不碰 `notify` 通道。
      await ReminderScheduler(repos: FluxLogRepositories(db)).start();
    },
    // 窗口与托盘（标题、关闭隐藏到托盘、托盘切换窗口）：仅桌面分支可达。
    startDesktop: () async {
      await setupDesktopShell(
        supportDir: dataDir,
        language: language,
        darkTheme: darkTheme,
      );
      runApp(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: FluxLogApp(
            textScale: textScale,
            // 根组件拿同一个语言做初值，避免第一帧后再白推一次 zh→en 往返。
            initialLanguage: language,
          ),
        ),
      );
      // B79：桌面侧的到点检查（PC 右下角气泡），与 Android 分支同一个实现。
      // 原生未就绪时内部捕获 `MissingPluginException` 并降级为 debugPrint。
      await ReminderScheduler(repos: FluxLogRepositories(db)).start();
    },
  );
}
