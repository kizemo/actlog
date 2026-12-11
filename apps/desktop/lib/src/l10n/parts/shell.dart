// =============================================================================
// l10n part：应用外壳（导航 / 快捷键 / 右轨面板，Task 61）
// =============================================================================
// 一个 part = 一个模块的「接口 + 中英两态实现」。形状照 `parts\settings.dart`：
//  1. `ShellL10n` 只声明 getter，不带任何实现；
//  2. `ShellZhL10n` / `ShellEnL10n` 用 `mixin` 实现接口，`@override` 必须齐全；
//  3. 聚合在 `app_localizations.dart`：zh / en 两个子类各混一个 mixin。
//
// 本 part 只收**外壳自己**的文案：左导航 6 项、导航底注「页面切换」、快捷键面板
// 标题与 10 条快捷键说明、右轨 4 个面板的 7 条标题/按钮文案。
//
// 品牌标题（FluxLog / fluxlog）**不新增 getter** —— 复用 `parts\about.dart` 里
// 既有的 `appName`（zh `FluxLog` / en `fluxlog`）。
//
// 中文取值与迁入前的 UI 字面量**逐字一致**（含全角 `＋` 与斜杠两侧的空格），
// 所以中文界面的渲染结果不变。
// =============================================================================

/// 应用外壳文案。
abstract class ShellL10n {
  // --- 左导航 6 项 -----------------------------------------------------------

  /// 左导航：日志。
  String get shellNavToday;

  /// 左导航：待办（B42 / C7 起由「待办池」改名，Key 名不动）。
  String get shellNavInbox;

  /// 左导航：习惯。
  String get shellNavHabits;

  /// 左导航：项目。
  String get shellNavProjects;

  /// 左导航：日历。
  String get shellNavCalendar;

  /// 左导航：设置。
  String get shellNavSettings;

  /// 左导航：目标。
  ///
  /// Task 64 起「设置」沉底成齿轮（左栏项数仍是 6），第 6 项换成「目标」。
  String get shellNavGoals;

  /// 左导航：蓝图。
  ///
  /// Task 72（裁决 D-72-b）：蓝图从目标页第 4 个页签升级为第 7 个导航项。
  String get shellNavBlueprint;

  /// 左导航：学习。
  ///
  /// B16：新增占位项，排在「项目」之后、「日历」之前（序位 07）。
  /// B42 / C7：显示文案由「学习管理」改名为「学习」（Key 名不动）。
  String get shellNavLearning;

  /// 左导航：心态。
  ///
  /// B42 / C7：新增第 9 项，排在「日历」之后、底部「设置」行之前；
  /// 本轮只落地占位页（`pages\mood_page.dart`），页面设计下一轮做。
  String get shellNavMood;

  /// 心态占位页的正文说明（一句，占位用）。
  String get moodPlaceholder;

  /// 左导航：蓝图（快捷键说明口径，`Ctrl+7`）。
  String get shellNavBlueprintDesc;

  // --- 面板标题 / 导航底注 ---------------------------------------------------

  /// 右轨「快捷键」面板标题。
  String get shellShortcutsTitle;

  /// 导航底注：页面切换。
  String get shellPageSwitch;

  // --- 快捷键说明 10 条 ------------------------------------------------------

  /// 快捷键：＋ 手写一条。
  String get shellKeyAddEntry;

  /// 快捷键：打卡第一条未打习惯。
  String get shellKeyCheckFirstHabit;

  /// 快捷键：切日期。
  String get shellKeySwitchDate;

  /// 快捷键：勾选 / 取消勾选。
  String get shellKeyToggleCheck;

  /// 快捷键：展开回填。
  String get shellKeyExpandBackfill;

  /// 快捷键：关闭弹层。
  String get shellKeyClosePopup;

  /// 快捷键：切页。
  String get shellKeySwitchTab;

  /// 快捷键：切到项目。
  String get shellKeyGoProjects;

  /// 快捷键：切到目标。
  String get shellKeyGoGoals;

  /// 快捷键：切到蓝图。
  String get shellKeyGoBlueprint;

  // --- 右轨 4 个面板的 7 条文案 ----------------------------------------------

  /// 右轨面板：待办列表。
  String get shellPanelTodoList;

  /// 右轨面板：添加待办。
  String get shellPanelAddTodo;

  /// 右轨面板：习惯速览。
  String get shellPanelHabitOverview;

  /// 右轨面板：添加习惯。
  String get shellPanelAddHabit;

  /// 右轨面板：循环任务。
  String get shellPanelRecurringTasks;

  /// 右轨面板：添加循环任务。
  String get shellPanelAddRecurringTask;

  /// 右轨面板：闭环提示。
  String get shellPanelLoopHint;

  // --- 同步页 61 条（B69 W3-C1） ---------------------------------------------

  /// 左导航：同步。
  String get shellNavSync;
  String get syncTitle;
  String get syncSubtitle;
  String get syncSectionIdentity;
  String get syncDeviceIdLabel;
  String get syncMachineCodeLabel;
  String get syncMachineCodeUnset;
  String get syncDisplayNameLabel;
  String get syncSave;
  String get syncSaved;
  String get syncSectionPassword;
  String get syncPasswordLabel;
  String get syncPasswordHint;
  String get syncPasswordSet;
  String get syncPasswordUpdate;
  String get syncPasswordNote;
  String get syncPasswordEmpty;
  String get syncPasswordDone;
  String get syncSectionDiscover;
  String get syncScan;
  String get syncScanning;
  String get syncScanEmpty;
  String get syncScanTimeout;
  String get syncScanFailed;
  String get syncAddressLabel;
  String get syncPairAction;
  String get syncPairTitle;
  String get syncPairMachineCode;
  String get syncPairPassword;
  String get syncPairConfirm;
  String get syncCancel;
  String get syncPairBadMachineCode;
  String get syncPairBadPassword;
  String get syncPairUnreachable;
  String get syncPairFailed;
  String get syncPairSuccess;
  String get syncSectionPeers;
  String get syncPeersEmpty;
  String get syncNeverSynced;
  String get syncSyncNow;
  String get syncSyncing;
  String get syncSyncOk;
  String get syncAppliedLabel;
  String get syncConflictsLabel;
  String get syncRemove;
  String get syncRemoveConfirm;
  String get syncSectionServer;
  String get syncServerOn;
  String get syncServerOff;
  String get syncServerRunning;
  String get syncServerStopped;
  String get syncServerPort;
  String get syncServerPortInUse;
  String get syncServerNeedPassword;
  String get syncSectionConflicts;
  String get syncConflictEmpty;
  String get syncConflictTable;
  String get syncConflictField;
  String get syncConflictLocal;
  String get syncConflictRemote;
  String get syncLoadFailed;

  /// 同步页顶部概览条：五个标签。
  String get syncOverviewDevice;
  String get syncOverviewCredential;
  String get syncOverviewServer;
  String get syncOverviewPeers;
  String get syncOverviewConflicts;

  /// 概览条取值：已设置 / 未设置。
  String get syncOverviewReady;
  String get syncOverviewNotSet;

  /// 概览条加载态。
  String get syncOverviewLoading;
}

/// 应用外壳文案：简体中文。
mixin ShellZhL10n implements ShellL10n {
  @override
  String get shellNavToday => '日志';

  @override
  String get shellNavInbox => '待办';

  @override
  String get shellNavHabits => '习惯';

  @override
  String get shellNavProjects => '项目';

  @override
  String get shellNavCalendar => '日历';

  @override
  String get shellNavSettings => '设置';

  @override
  String get shellNavGoals => '目标';

  @override
  String get shellNavBlueprint => '蓝图';

  @override
  String get shellNavLearning => '学习';

  @override
  String get shellNavMood => '心态';

  @override
  String get moodPlaceholder => '心态页面将在下一轮完成设计。';

  @override
  String get shellNavBlueprintDesc => '切到蓝图';

  @override
  String get shellShortcutsTitle => '快捷键';

  @override
  String get shellPageSwitch => '页面切换';

  @override
  String get shellKeyAddEntry => '＋ 手写一条';

  @override
  String get shellKeyCheckFirstHabit => '打卡第一条未打习惯';

  @override
  String get shellKeySwitchDate => '切日期';

  @override
  String get shellKeyToggleCheck => '勾选 / 取消勾选';

  @override
  String get shellKeyExpandBackfill => '展开回填';

  @override
  String get shellKeyClosePopup => '关闭弹层';

  @override
  String get shellKeySwitchTab => '切页';

  @override
  String get shellKeyGoProjects => '切到项目';

  @override
  String get shellKeyGoGoals => '切到目标';

  @override
  String get shellKeyGoBlueprint => '切到蓝图';

  @override
  String get shellPanelTodoList => '待办列表';

  @override
  String get shellPanelAddTodo => '添加待办';

  @override
  String get shellPanelHabitOverview => '习惯速览';

  @override
  String get shellPanelAddHabit => '添加习惯';

  @override
  String get shellPanelRecurringTasks => '循环任务';

  @override
  String get shellPanelAddRecurringTask => '添加循环任务';

  @override
  String get shellPanelLoopHint => '闭环提示';

  @override
  String get shellNavSync => '同步';
  @override
  String get syncTitle => '同步';
  @override
  String get syncSubtitle => '在本机与手机端之间通过局域网同步数据';
  @override
  String get syncSectionIdentity => '本机身份';
  @override
  String get syncDeviceIdLabel => '设备 ID';
  @override
  String get syncMachineCodeLabel => '机器码';
  @override
  String get syncMachineCodeUnset => '设置口令后生成机器码';
  @override
  String get syncDisplayNameLabel => '设备名称';
  @override
  String get syncSave => '保存';
  @override
  String get syncSaved => '已保存';
  @override
  String get syncSectionPassword => '本机口令';
  @override
  String get syncPasswordLabel => '口令';
  @override
  String get syncPasswordHint => '至少 6 位';
  @override
  String get syncPasswordSet => '设置口令';
  @override
  String get syncPasswordUpdate => '修改口令';
  @override
  String get syncPasswordNote => '口令只用于派生密钥，明文不会写入磁盘或日志';
  @override
  String get syncPasswordEmpty => '口令不能为空';
  @override
  String get syncPasswordDone => '口令已设置';
  @override
  String get syncSectionDiscover => '发现设备';
  @override
  String get syncScan => '扫描局域网';
  @override
  String get syncScanning => '扫描中…';
  @override
  String get syncScanEmpty => '未发现设备';
  @override
  String get syncScanTimeout => '扫描超时，请重试';
  @override
  String get syncScanFailed => '扫描失败';
  @override
  String get syncAddressLabel => '地址';
  @override
  String get syncPairAction => '配对';
  @override
  String get syncPairTitle => '配对设备';
  @override
  String get syncPairMachineCode => '对方机器码';
  @override
  String get syncPairPassword => '对方口令';
  @override
  String get syncPairConfirm => '配对';
  @override
  String get syncCancel => '取消';
  @override
  String get syncPairBadMachineCode => '机器码格式不对，应形如 ABCD-EFGH-IJKL-MNOP';
  @override
  String get syncPairBadPassword => '口令不正确';
  @override
  String get syncPairUnreachable => '连不上对方设备';
  @override
  String get syncPairFailed => '配对失败';
  @override
  String get syncPairSuccess => '配对成功';
  @override
  String get syncSectionPeers => '已配对设备';
  @override
  String get syncPeersEmpty => '还没有配对设备';
  @override
  String get syncNeverSynced => '从未同步';
  @override
  String get syncSyncNow => '立即同步';
  @override
  String get syncSyncing => '同步中…';
  @override
  String get syncSyncOk => '同步完成';
  @override
  String get syncAppliedLabel => '应用';
  @override
  String get syncConflictsLabel => '冲突';
  @override
  String get syncRemove => '移除';
  @override
  String get syncRemoveConfirm => '移除后需要重新配对才能再同步';
  @override
  String get syncSectionServer => '本机服务';
  @override
  String get syncServerOn => '启动服务';
  @override
  String get syncServerOff => '停止服务';
  @override
  String get syncServerRunning => '服务运行中';
  @override
  String get syncServerStopped => '服务已停止';
  @override
  String get syncServerPort => '端口';
  @override
  String get syncServerPortInUse => '端口被占用，请换一个端口';
  @override
  String get syncServerNeedPassword => '先设置口令再启动服务';
  @override
  String get syncSectionConflicts => '冲突箱';
  @override
  String get syncConflictEmpty => '无冲突';
  @override
  String get syncConflictTable => '表';
  @override
  String get syncConflictField => '字段';
  @override
  String get syncConflictLocal => '本地';
  @override
  String get syncConflictRemote => '远端';
  @override
  String get syncLoadFailed => '加载失败';

  @override
  String get syncOverviewDevice => '设备';

  @override
  String get syncOverviewCredential => '口令';

  @override
  String get syncOverviewServer => '服务端';

  @override
  String get syncOverviewPeers => '对端';

  @override
  String get syncOverviewConflicts => '冲突';

  @override
  String get syncOverviewReady => '已设置';

  @override
  String get syncOverviewNotSet => '未设置';

  @override
  String get syncOverviewLoading => '正在读取同步状态…';
}

/// 应用外壳文案：English。
mixin ShellEnL10n implements ShellL10n {
  @override
  String get shellNavToday => 'Journal';

  @override
  String get shellNavInbox => 'To-do';

  @override
  String get shellNavHabits => 'Habits';

  @override
  String get shellNavProjects => 'Projects';

  @override
  String get shellNavCalendar => 'Calendar';

  @override
  String get shellNavSettings => 'Settings';

  @override
  String get shellNavGoals => 'Goals';

  @override
  String get shellNavBlueprint => 'Blueprint';

  @override
  String get shellNavLearning => 'Learning';

  @override
  String get shellNavMood => 'Mood';

  @override
  String get moodPlaceholder => 'The mood page design is coming next round.';

  @override
  String get shellNavBlueprintDesc => 'Go to blueprint';

  @override
  String get shellShortcutsTitle => 'Shortcuts';

  @override
  String get shellPageSwitch => 'Page switch';

  @override
  String get shellKeyAddEntry => '+ Add an entry';

  @override
  String get shellKeyCheckFirstHabit => 'Check the first unchecked habit';

  @override
  String get shellKeySwitchDate => 'Switch date';

  @override
  String get shellKeyToggleCheck => 'Check / uncheck';

  @override
  String get shellKeyExpandBackfill => 'Expand backfill';

  @override
  String get shellKeyClosePopup => 'Close popup';

  @override
  String get shellKeySwitchTab => 'Switch tab';

  @override
  String get shellKeyGoProjects => 'Go to Projects';

  @override
  String get shellKeyGoGoals => 'Go to Goals';

  @override
  String get shellKeyGoBlueprint => 'Go to Blueprint';

  @override
  String get shellPanelTodoList => 'To-do list';

  @override
  String get shellPanelAddTodo => 'Add to-do';

  @override
  String get shellPanelHabitOverview => 'Habit overview';

  @override
  String get shellPanelAddHabit => 'Add habit';

  @override
  String get shellPanelRecurringTasks => 'Recurring tasks';

  @override
  String get shellPanelAddRecurringTask => 'Add recurring task';

  @override
  String get shellPanelLoopHint => 'Loop hint';

  @override
  String get shellNavSync => 'Sync';
  @override
  String get syncTitle => 'Sync';
  @override
  String get syncSubtitle => 'Sync data between this device and your phone over LAN';
  @override
  String get syncSectionIdentity => 'This device';
  @override
  String get syncDeviceIdLabel => 'Device ID';
  @override
  String get syncMachineCodeLabel => 'Machine code';
  @override
  String get syncMachineCodeUnset => 'Set a password to generate the machine code';
  @override
  String get syncDisplayNameLabel => 'Device name';
  @override
  String get syncSave => 'Save';
  @override
  String get syncSaved => 'Saved';
  @override
  String get syncSectionPassword => 'Device password';
  @override
  String get syncPasswordLabel => 'Password';
  @override
  String get syncPasswordHint => 'At least 6 characters';
  @override
  String get syncPasswordSet => 'Set password';
  @override
  String get syncPasswordUpdate => 'Change password';
  @override
  String get syncPasswordNote =>
      'The password only derives a key; the plain text is never written to disk or logs';
  @override
  String get syncPasswordEmpty => 'Password cannot be empty';
  @override
  String get syncPasswordDone => 'Password set';
  @override
  String get syncSectionDiscover => 'Discover devices';
  @override
  String get syncScan => 'Scan local network';
  @override
  String get syncScanning => 'Scanning…';
  @override
  String get syncScanEmpty => 'No devices found';
  @override
  String get syncScanTimeout => 'Scan timed out, please retry';
  @override
  String get syncScanFailed => 'Scan failed';
  @override
  String get syncAddressLabel => 'Address';
  @override
  String get syncPairAction => 'Pair';
  @override
  String get syncPairTitle => 'Pair a device';
  @override
  String get syncPairMachineCode => 'Peer machine code';
  @override
  String get syncPairPassword => 'Peer password';
  @override
  String get syncPairConfirm => 'Pair';
  @override
  String get syncCancel => 'Cancel';
  @override
  String get syncPairBadMachineCode =>
      'Machine code format is invalid, expected ABCD-EFGH-IJKL-MNOP';
  @override
  String get syncPairBadPassword => 'Incorrect password';
  @override
  String get syncPairUnreachable => 'Cannot reach the peer device';
  @override
  String get syncPairFailed => 'Pairing failed';
  @override
  String get syncPairSuccess => 'Paired';
  @override
  String get syncSectionPeers => 'Paired devices';
  @override
  String get syncPeersEmpty => 'No paired devices yet';
  @override
  String get syncNeverSynced => 'Never synced';
  @override
  String get syncSyncNow => 'Sync now';
  @override
  String get syncSyncing => 'Syncing…';
  @override
  String get syncSyncOk => 'Sync finished';
  @override
  String get syncAppliedLabel => 'Applied';
  @override
  String get syncConflictsLabel => 'Conflicts';
  @override
  String get syncRemove => 'Remove';
  @override
  String get syncRemoveConfirm => 'You will need to pair again before syncing';
  @override
  String get syncSectionServer => 'Local server';
  @override
  String get syncServerOn => 'Start server';
  @override
  String get syncServerOff => 'Stop server';
  @override
  String get syncServerRunning => 'Server running';
  @override
  String get syncServerStopped => 'Server stopped';
  @override
  String get syncServerPort => 'Port';
  @override
  String get syncServerPortInUse => 'Port is in use, please pick another one';
  @override
  String get syncServerNeedPassword => 'Set a password before starting the server';
  @override
  String get syncSectionConflicts => 'Conflicts';
  @override
  String get syncConflictEmpty => 'No conflicts';
  @override
  String get syncConflictTable => 'Table';
  @override
  String get syncConflictField => 'Field';
  @override
  String get syncConflictLocal => 'Local';
  @override
  String get syncConflictRemote => 'Remote';
  @override
  String get syncLoadFailed => 'Failed to load';

  @override
  String get syncOverviewDevice => 'Device';

  @override
  String get syncOverviewCredential => 'Passphrase';

  @override
  String get syncOverviewServer => 'Server';

  @override
  String get syncOverviewPeers => 'Peers';

  @override
  String get syncOverviewConflicts => 'Conflicts';

  @override
  String get syncOverviewReady => 'Set';

  @override
  String get syncOverviewNotSet => 'Not set';

  @override
  String get syncOverviewLoading => 'Reading sync status…';
}
