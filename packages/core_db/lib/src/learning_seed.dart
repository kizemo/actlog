// =============================================================================
// core_db · 学习模块种子数据（schema v5 建表 / schema v6 补 source_url /
//             schema v7 分节按 15 分钟分片）
// =============================================================================
// 本文件只负责「首次建库后把默认分类与第一份学习资源灌进去」，不含任何 UI。
//
// 三条纪律：
//   1. **幂等**：全部走 `INSERT OR IGNORE` + 固定 seed id，
//      重复调用（每次打开库都调用一次）不会产生第二份数据；
//      `learning_category.name` 与 `learning_session(plan_id, day, section_id)`
//      的唯一约束在表级兜底。
//   2. **不改源文件**：种子内容是从下面这份只读讲义里抽取的标题文本，
//      源文件本身只读，本仓库不复制、不修改它。
//   3. **时刻固定**：`created_at` / `updated_at` 用固定常量而不是 `now()`，
//      否则同一份种子在两次建库里内容不同，判据测试无法逐字比对。
//
// v7（B35 · D-35-a）：「一节」= **15 分钟的时间片**。
// 种子因此**直接按片插入**：50 个 Day × 30 分钟 ⇒ 100 片 × 15 分钟，
// 片 id = `lsec-seed-NN#1` / `lsec-seed-NN#2`，片标题 = `Day N｜…（1/2）`。
// 切分规则来自 `learning_split.dart`（**与 v7 迁移共用同一份函数**）
// ⇒ 新建库与升级库的种子行逐字一致。`total_minutes` 仍是 1500。
//
// 源文件（仓库外，只读）：
//   path   = G:/study/100小词走天下·学习文档.md
//   sha256 = 4CD89A1D38D5901D2A947DE07C035BDCC10AA1D0B302E6AA5852DCBA19DC7170
//   bytes  = 96453
//   headings = 50 条 `## Day N｜…`（Day 1–50；Day 30 在源文件里只有音频，
//              标题就是 `Day 30｜（无课件图片）`，按「用文件实际文本」原样保留）
// =============================================================================

import 'connection.dart';
import 'learning_split.dart';

/// 种子来源文件路径（仓库外只读，仅作文档与溯源用）。
const String learningSeedSourcePath = 'G:/study/100小词走天下·学习文档.md';

/// 种子来源文件的 sha256（抽取标题时的那一版；源文件改动后须重核）。
const String learningSeedSourceSha256 =
    '4CD89A1D38D5901D2A947DE07C035BDCC10AA1D0B302E6AA5852DCBA19DC7170';

/// 种子来源文件的字节数（与 sha256 同期核对）。
const int learningSeedSourceBytes = 96453;

/// 种子行的 `created_at` / `updated_at`（固定值，保证可复现）。
///
/// 2025-11-28T00:00:00Z 的 Unix 毫秒。
const int learningSeedTimestamp = 1764288000000;

/// 默认分类「语言」的固定 id（第一资源挂在这一类下）。
const String learningSeedCategoryLanguageId = 'lcat-seed-language';

/// 默认分类「诗词文学」的固定 id。
const String learningSeedCategoryPoetryId = 'lcat-seed-poetry';

/// 默认分类「管理营销」的固定 id。
const String learningSeedCategoryManagementId = 'lcat-seed-management';

/// 第一份学习资源（100 小词）的固定 id。
const String learningSeedMaterial100WordsId = 'lmat-seed-100words';

/// 分节 id 前缀；第 N 天 = `lsec-seed-<NN>`（两位补零）。
///
/// v7 起这是**源分节**（Day）的 id；落库的**片** id = `<本 id>#<序号>`。
const String learningSeedSectionIdPrefix = 'lsec-seed-';

/// 每个**源分节**（Day）的预计时长（分钟）。
///
/// v7 起它只用于推导片：30 分钟 ⇒ 2 片 × 15 分钟（分片规则见
/// `learning_split.dart`）。桌面端「每天投入分钟数」的默认值仍引用它。
const int learningSeedSectionMinutes = 30;

/// 第一份学习资源的分节条数（Day 1–Day 50）。
const int learningSeedSectionCount = 50;

/// 默认分类（顺序即 `sort_order`；首项固定是「语言」）。
///
/// 「语言」覆盖 b19-plan 的「语言学习」—— 分类名以本表为真源。
const List<({String id, String name, int sortOrder})> learningSeedCategories =
    <({String id, String name, int sortOrder})>[
      (id: learningSeedCategoryLanguageId, name: '语言', sortOrder: 0),
      (id: learningSeedCategoryPoetryId, name: '诗词文学', sortOrder: 1),
      (id: learningSeedCategoryManagementId, name: '管理营销', sortOrder: 2),
    ];

/// 第一份学习资源的标题。
const String learningSeedMaterialTitle = '100小词走天下';

/// 第一份学习资源在**站点**上的下载地址（schema v6 起）。
///
/// 逐字值；**中文路径不预编码** —— 客户端用 `Uri.parse` 自己编码，
/// 禁止在库里存预编码串（会被二次编码）。
/// 其余分类（诗词文学 / 管理营销）目前没有资料，故没有对应的下载地址。
const String learningSeedMaterialSourceUrl =
    'https://www.aiec.fun/fluxlog/study/语言/100小词走天下·学习文档.md';

/// 第一份学习资源的**源分节**（Day 1–50，标题逐字取自源文件 `## ` 之后）。
///
/// 列表按 Day 升序排列；Day 的序号即其源分节 id（`lsec-seed-<NN>`）。
/// v7 起落库的是**片**：每个 Day 按 15 分钟切成 2 片，片在资料内的
/// `sort_order` 连续编号（1..100）。
/// 注意源文件里 Day 31 出现在 Day 30 之前（Day 30 只有音频），
/// 这里按天数重排，保证 UI 上是 Day 1 → Day 50。
const List<({int day, String title})> learningSeedSections =
    <({int day, String title})>[
      (day: 1, title: 'Day 1｜小词 break'),
      (day: 2, title: 'Day 2｜小词 turn'),
      (day: 3, title: 'Day 3｜小词 give（Part 1）'),
      (day: 4, title: 'Day 4｜小词 give（Part 2）'),
      (day: 5, title: 'Day 5｜小词 send、wish/hope'),
      (day: 6, title: 'Day 6｜小词 other、new'),
      (day: 7, title: 'Day 7｜小词 good、high、take'),
      (day: 8, title: 'Day 8｜小词 take'),
      (day: 9, title: 'Day 9｜小词 take'),
      (day: 10, title: 'Day 10｜小词 old、big'),
      (day: 11, title: 'Day 11｜小词 small / young / come'),
      (day: 12, title: 'Day 12｜小词 come（续）/ different'),
      (day: 13, title: 'Day 13｜小词 long'),
      (day: 14, title: 'Day 14｜小词 little / important / stand'),
      (day: 15, title: 'Day 15｜小词 stand（续）/ fall / bad'),
      (day: 16, title: 'Day 16｜小词 white / real / right / let'),
      (day: 17, title: 'Day 17｜小词 work'),
      (day: 18, title: 'Day 18｜小词 work（续）/ social / sure / try'),
      (day: 19, title: 'Day 19｜小词 try（续）'),
      (day: 20, title: 'Day 20｜小词 help / run'),
      (day: 21, title: 'Day 21｜小词 run（含 sure、low 开头）'),
      (day: 22, title: 'Day 22｜小词 low（续）、tell'),
      (day: 23, title: 'Day 23｜小词 put（Part 1）'),
      (day: 24, title: 'Day 24｜小词 put（Part 2）'),
      (day: 25, title: 'Day 25｜小词 early、late（Part 1）'),
      (day: 26, title: 'Day 26｜小词 late（Part 2）、hard（Part 1）'),
      (day: 27, title: 'Day 27｜小词 hard（续）、hold'),
      (day: 28, title: 'Day 28｜小词 better'),
      (day: 29, title: 'Day 29｜小词 see'),
      (day: 30, title: 'Day 30｜（无课件图片）'),
      (day: 31, title: 'Day 31｜小词 make（续）'),
      (day: 32, title: 'Day 32｜小词 make'),
      (day: 33, title: 'Day 33｜小词 strong'),
      (day: 34, title: 'Day 34｜小词 hit'),
      (day: 35, title: 'Day 35｜小词 free'),
      (day: 36, title: 'Day 36｜小词 talk'),
      (day: 37, title: 'Day 37｜小词 up'),
      (day: 38, title: 'Day 38｜小词 up'),
      (day: 39, title: 'Day 39｜小词 set'),
      (day: 40, title: 'Day 40｜小词 set'),
      (day: 41, title: 'Day 41｜小词 set'),
      (day: 42, title: 'Day 42｜小词 clear'),
      (day: 43, title: 'Day 43｜小词 bring'),
      (day: 44, title: 'Day 44｜小词 get'),
      (day: 45, title: 'Day 45｜小词 go'),
      (day: 46, title: 'Day 46｜小词 hot'),
      (day: 47, title: 'Day 47｜小词 feel'),
      (day: 48, title: 'Day 48｜小词 dead'),
      (day: 49, title: 'Day 49｜小词 pick'),
      (day: 50, title: 'Day 50｜小词 happy'),
    ];

/// 第一份学习资源的时长聚合缓存（源分节数 × 每个源分节的分钟数）。
// 50 节 × 30 分钟 = 1500；v7 切成 100 片 × 15 分钟后**仍是 1500**
// （片分钟之和 = 源分钟之和，迁移与种子都不改这个值）。
// 写成字面量是因为常量表达式不允许访问 List.length。
const int learningSeedMaterialTotalMinutes =
    learningSeedSectionCount * learningSeedSectionMinutes;

// -----------------------------------------------------------------------------
// B43：第二份学习资料「用日志帮助精进 —— FluxLog必读」
// -----------------------------------------------------------------------------
// 与第一份资源的差别（`docs/b43-plan.md` §2 C6）：
//   * 正文**随包分发**：`source` 是 `asset:` 前缀的资源路径，桌面端取文链把它
//     排在第一优先级（`learning_study_body.dart` 的 `learningAssetScheme`）；
//   * 不再按 15 分钟切片：源文章本来就只有 5 个 `## ` 小节，一节就是一节；
//   * 自带一条学习计划（周一 / 周三 / 周五，每天 12 分钟，合计 60 分钟）。
//
// 源文件（仓库内，`apps/desktop/assets/learning/actlog_guide.md` 是它的逐字节副本）：
//   origin  = docs/learning/actlog_guide.md
//   sha256  = FA953647D8F67B51F69C7C89517D1A6A8DDD2B36FF2E923207A481E59527B210
//   bytes   = 31075
//   小节标题 = 下面 `learningSeedFluxLogGuideSections` 的 5 条（逐字，含 ASCII 直引号）

/// 「行动日志」分类的固定 id（B43 新增；`sort_order` 排在既有三类之后）。
const String learningSeedCategoryFluxLogId = 'lcat-seed-actlog';

/// 「行动日志」分类名。
const String learningSeedCategoryFluxLogName = '行动日志';

/// 「行动日志」分类的 `sort_order`。
const int learningSeedCategoryFluxLogSortOrder = 3;

/// 第二份学习资源（fluxlog 必读）的固定 id。
const String learningSeedMaterialFluxLogGuideId = 'lmat-seed-actlog-guide';

/// 第二份学习资源的标题（与正文 H1 逐字一致）。
const String learningSeedMaterialFluxLogGuideTitle = '用日志帮助精进 —— FluxLog必读';

/// 第二份学习资源的 `source`：随包资源路径（`asset:` 前缀 + pubspec 登记的相对路径）。
const String learningSeedMaterialFluxLogGuideSource =
    'asset:assets/learning/actlog_guide.md';

/// 源文章的 sha256（与 `docs/learning/actlog_guide.md` 逐字节一致时成立）。
const String learningSeedFluxLogGuideSha256 =
    'FA953647D8F67B51F69C7C89517D1A6A8DDD2B36FF2E923207A481E59527B210';

/// 源文章的字节数（与 sha256 同期核对）。
const int learningSeedFluxLogGuideBytes = 31075;

/// 第二份学习资源的分节标题（源文章 5 个 `## ` 行，逐字）。
///
/// 注意第三条里的引号是 **ASCII 直引号** `U+0022`，不是中文引号 ——
/// 逐字匹配靠它，改一个字符正文就取不到。
const List<String> learningSeedFluxLogGuideSections = <String>[
  '一、多数人的日志，败在第三天',
  '二、蓝图与目标：先想清楚要成为什么',
  '三、待办与习惯：把"要做"拆成今天做得动的动作',
  '四、日志页与学习：把今天摊开，把输入接住',
  '五、复盘与心态：让记录长出下一步',
];

/// 第二份学习资源每节的预计时长（分钟）。
const int learningSeedFluxLogGuideSectionMinutes = 15;

/// B43 那版每节的时长（分钟）。
///
/// **只作为 D-45-d 定向补写的旧值守卫**，不参与任何新写入：库里的值逐字
/// 等于它才说明这行还是种子原值（没被用户改过），才允许更新。
const int learningSeedFluxLogGuideLegacySectionMinutes = 12;

/// B43 那版的分节标题（`lsec-seed-fluxlog-2` … `-5`）。
///
/// 同上是**旧值守卫**：第 1 节标题两版相同，所以不在表里；这 4 条逐字等于
/// 库里的值才更新。用户改过任何一个字 ⇒ 不命中 ⇒ 原样不动。
const Map<String, String> learningSeedFluxLogGuideLegacySectionTitles =
    <String, String>{
      'lsec-seed-fluxlog-2': '二、日志页：把今天摊开来看',
      'lsec-seed-fluxlog-3': '三、习惯与待办：让"做了"留下证据',
      'lsec-seed-fluxlog-4': '四、目标与时间：把"想做"拆到今天',
      'lsec-seed-fluxlog-5': '五、心态与学习：两条容易被跳过的线',
    };

/// B43 那版的资料标题（`lmat-seed-actlog-guide` 行）。
///
/// 同样是**旧值守卫**：库里逐字等于它才说明这行还是种子原值（用户没改过），
/// 才允许升级成 `learningSeedMaterialFluxLogGuideTitle`。用户改过任何一个字
/// ⇒ 不命中 ⇒ 原样不动。
const String learningSeedFluxLogGuideLegacyMaterialTitle =
    '用日志帮助精进 —— actlog必读';

/// 第二份学习资源的分节 id 前缀（`lsec-seed-fluxlog-1` … `-5`，1 基）。
const String learningSeedFluxLogSectionIdPrefix = 'lsec-seed-fluxlog-';

/// 第二份学习资源的时长聚合缓存（5 节 × 15 分钟 = 75）。
const int learningSeedFluxLogGuideTotalMinutes =
    learningSeedFluxLogGuideSectionMinutes * 5;

/// 第二份学习资源的 `sort_order`（排在第一份资源之后）。
const int learningSeedMaterialFluxLogGuideSortOrder = 1;

/// 随包分发资料的学习计划固定 id。
const String learningSeedFluxLogPlanId = 'lplan-seed-fluxlog';

/// 计划的工作日掩码：bit0=周一、bit2=周三、bit4=周五 ⇒ 1 + 4 + 16 = 21。
const int learningSeedFluxLogPlanWeekdayMask = 21;

/// 计划的每天投入分钟数（正好一节）。
const int learningSeedFluxLogPlanDailyMinutes = 15;

/// 计划的起始日：2026-01-05（**周一**，固定值 ⇒ 种子可复现）。
const String learningSeedFluxLogPlanStartDay = '2026-01-05';

/// 分节 id：第 [day] 天。
String learningSeedSectionId(int day) =>
    '$learningSeedSectionIdPrefix${day.toString().padLeft(2, '0')}';

/// 把默认分类与第一份学习资源灌进库（**幂等**，可每次打开库后调用）。
///
/// 全部语句在一个事务里，任一条失败则整批回滚，不会留下半套种子。
Future<void> seedLearningModule(FluxLogDatabase db) async {
  await db.transaction(() async {
    for (final category in learningSeedCategories) {
      await db.customStatement(
        'INSERT OR IGNORE INTO learning_category '
        '(id, name, sort_order, archived, created_at, updated_at) '
        'VALUES (?, ?, ?, 0, ?, ?)',
        <Object?>[
          category.id,
          category.name,
          category.sortOrder,
          learningSeedTimestamp,
          learningSeedTimestamp,
        ],
      );
    }

    await db.customStatement(
      'INSERT OR IGNORE INTO learning_material '
      '(id, category_id, title, source, summary, total_minutes, archived, '
      'sort_order, created_at, updated_at, source_url) '
      'VALUES (?, ?, ?, ?, NULL, ?, 0, 0, ?, ?, ?)',
      <Object?>[
        learningSeedMaterial100WordsId,
        learningSeedCategoryLanguageId,
        learningSeedMaterialTitle,
        learningSeedSourcePath,
        learningSeedMaterialTotalMinutes,
        learningSeedTimestamp,
        learningSeedTimestamp,
        learningSeedMaterialSourceUrl,
      ],
    );

    // v5 → v6 升级上来的库里，种子行**已经存在**（上面的 INSERT OR IGNORE 不生效），
    // 而 `source_url` 是 v6 新列 ⇒ 升级后它是 NULL。这里补写一次：
    // 只碰固定 seed id 的这一列，且只在为空时写 ⇒ 幂等、不覆盖已有值、
    // 不动该行的其它任何列。
    await db.customStatement(
      'UPDATE learning_material SET source_url = ? '
      'WHERE id = ? AND source_url IS NULL',
      <Object?>[
        learningSeedMaterialSourceUrl,
        learningSeedMaterial100WordsId,
      ],
    );

    // v7：分节**按 15 分钟片**插入（片 id = `lsec-seed-NN#<序号>`），
    // 与 v7 迁移切出来的片逐字一致 ⇒ 新建库与升级库的种子行全等。
    var sortOrder = 0;
    for (final section in learningSeedSections) {
      final pieces = splitLearningSection(
        learningSeedSectionId(section.day),
        section.title,
        learningSeedSectionMinutes,
      );
      for (final piece in pieces) {
        sortOrder++;
        await db.customStatement(
          'INSERT OR IGNORE INTO learning_section '
          '(id, material_id, title, minutes, sort_order, created_at, updated_at) '
          'VALUES (?, ?, ?, ?, ?, ?, ?)',
          <Object?>[
            piece.id,
            learningSeedMaterial100WordsId,
            piece.title,
            piece.minutes,
            sortOrder,
            learningSeedTimestamp,
            learningSeedTimestamp,
          ],
        );
      }
    }

    // ---- B43：「行动日志」栏目 + fluxlog 必读资料 + 5 分节 + 学习计划 ----------
    // 全部固定 seed id + `INSERT OR IGNORE` ⇒ 重复调用不产生第二份，也不覆盖
    // 用户改过的任何字段（标题 / 时长 / 计划状态都只在新库首次写入时生效）。
    await db.customStatement(
      'INSERT OR IGNORE INTO learning_category '
      '(id, name, sort_order, archived, created_at, updated_at) '
      'VALUES (?, ?, ?, 0, ?, ?)',
      <Object?>[
        learningSeedCategoryFluxLogId,
        learningSeedCategoryFluxLogName,
        learningSeedCategoryFluxLogSortOrder,
        learningSeedTimestamp,
        learningSeedTimestamp,
      ],
    );

    await db.customStatement(
      'INSERT OR IGNORE INTO learning_material '
      '(id, category_id, title, source, summary, total_minutes, archived, '
      'sort_order, created_at, updated_at, source_url) '
      'VALUES (?, ?, ?, ?, NULL, ?, 0, ?, ?, ?, NULL)',
      <Object?>[
        learningSeedMaterialFluxLogGuideId,
        learningSeedCategoryFluxLogId,
        learningSeedMaterialFluxLogGuideTitle,
        learningSeedMaterialFluxLogGuideSource,
        learningSeedFluxLogGuideTotalMinutes,
        learningSeedMaterialFluxLogGuideSortOrder,
        learningSeedTimestamp,
        learningSeedTimestamp,
      ],
    );

    for (var i = 0; i < learningSeedFluxLogGuideSections.length; i++) {
      await db.customStatement(
        'INSERT OR IGNORE INTO learning_section '
        '(id, material_id, title, minutes, sort_order, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?)',
        <Object?>[
          '$learningSeedFluxLogSectionIdPrefix${i + 1}',
          learningSeedMaterialFluxLogGuideId,
          learningSeedFluxLogGuideSections[i],
          learningSeedFluxLogGuideSectionMinutes,
          i + 1,
          learningSeedTimestamp,
          learningSeedTimestamp,
        ],
      );
    }

    await db.customStatement(
      'INSERT OR IGNORE INTO learning_plan '
      '(id, material_id, weekday_mask, daily_minutes, start_day, status, '
      'created_at, updated_at) '
      "VALUES (?, ?, ?, ?, ?, 'active', ?, ?)",
      <Object?>[
        learningSeedFluxLogPlanId,
        learningSeedMaterialFluxLogGuideId,
        learningSeedFluxLogPlanWeekdayMask,
        learningSeedFluxLogPlanDailyMinutes,
        learningSeedFluxLogPlanStartDay,
        learningSeedTimestamp,
        learningSeedTimestamp,
      ],
    );

    // ---- B45 · D-45-d：存量库受控定向补写 -------------------------------------
    // B43 已经把 fluxlog 资料的种子行写进老库（12 分钟 / 旧分节标题），
    // 上面的 `INSERT OR IGNORE` 对它们不生效 ⇒ 旧库里标题与时长仍是 B43 那版，
    // 而正文已经换成 B45 的新结构 ⇒ 正文按分节标题逐字匹配取不到，学习页空白。
    //
    // 这里做**受控定向 UPDATE**，判据是「固定 seed id + 当前值逐字等于已知旧
    // 种子值」两个条件同时成立。用户改过任何一个字或一个数字 ⇒ 条件不命中 ⇒
    // 该行原样不动。只碰 title / minutes / total_minutes / daily_minutes 四列，
    // 不碰 `learning_session` 历史，不碰非 seed 行；也不 bump `updated_at`
    // （沿用上面 source_url 补写那段的先例，改动面最小）。
    for (final entry in learningSeedFluxLogGuideLegacySectionTitles.entries) {
      final sectionNo = int.parse(
        entry.key.substring(learningSeedFluxLogSectionIdPrefix.length),
      );
      await db.customStatement(
        'UPDATE learning_section SET title = ? WHERE id = ? AND title = ?',
        <Object?>[
          learningSeedFluxLogGuideSections[sectionNo - 1],
          entry.key,
          entry.value,
        ],
      );
    }

    for (
      var sectionNo = 1;
      sectionNo <= learningSeedFluxLogGuideSections.length;
      sectionNo++
    ) {
      await db.customStatement(
        'UPDATE learning_section SET minutes = ? WHERE id = ? AND minutes = ?',
        <Object?>[
          learningSeedFluxLogGuideSectionMinutes,
          '$learningSeedFluxLogSectionIdPrefix$sectionNo',
          learningSeedFluxLogGuideLegacySectionMinutes,
        ],
      );
    }

    await db.customStatement(
      'UPDATE learning_material SET total_minutes = ? '
      'WHERE id = ? AND total_minutes = ?',
      <Object?>[
        learningSeedFluxLogGuideTotalMinutes,
        learningSeedMaterialFluxLogGuideId,
        learningSeedFluxLogGuideLegacySectionMinutes * 5,
      ],
    );

    await db.customStatement(
      'UPDATE learning_material SET title = ? '
      'WHERE id = ? AND title = ?',
      <Object?>[
        learningSeedMaterialFluxLogGuideTitle,
        learningSeedMaterialFluxLogGuideId,
        learningSeedFluxLogGuideLegacyMaterialTitle,
      ],
    );

    await db.customStatement(
      'UPDATE learning_plan SET daily_minutes = ? '
      'WHERE id = ? AND daily_minutes = ?',
      <Object?>[
        learningSeedFluxLogPlanDailyMinutes,
        learningSeedFluxLogPlanId,
        learningSeedFluxLogGuideLegacySectionMinutes,
      ],
    );
  });
}