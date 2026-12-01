import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../providers.dart';
import '../providers_p1.dart';
import '../theme/app_fonts.dart';
import '../theme/app_tokens.dart';
import '../widgets/chip_row.dart';
import '../widgets/date_bar.dart';
import '../widgets/est_duration_text.dart';
import '../widgets/priority_marks.dart';
import '../widgets/timeline/slot_state.dart';
import '../widgets/timeline/timeline_store.dart';

/// 待办池：把「还没排到某一天」的事捞进当前选中日。
///
/// 这是 B1 遗留 #3 的闭环入口 —— 在此之前的待办池只是一个没有 UI 的数据表，
/// 用户没有任何办法把池子里的条目变成今日计划。
///
/// 页面是**内容体**：`Scaffold` / `AppBar` 由 `LedgerShell` 承担。
///
/// 六列口径（B39）：完成 / 标题 / 优先级 / 预估 / 象限 / 到期 + 动作。
/// 「完成」列在最左（勾选前先看得到它是哪一行，动作列固定在最右）。
/// 「领域」列**不存在** —— `todo` 表与 `Todo` 实体都没有 `domain` 字段，
/// 为了凑列编一个假列，等于在界面上说谎。
///
/// B39 之后表单只剩 标题 / 截止日期 / 紧急 / 重要 四项 + 唯一动作
/// 「加入主页计划」：登记与排期一步完成，不再要求用户先建后捞。
class TodoPoolPage extends ConsumerStatefulWidget {
  /// 创建待办池页。
  const TodoPoolPage({super.key});

  @override
  ConsumerState<TodoPoolPage> createState() => _TodoPoolPageState();
}

class _TodoPoolPageState extends ConsumerState<TodoPoolPage> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _due = TextEditingController();

  /// 紧急轴的选择：`'urgent'` / `'noturgent'` / `null`（没点过 = 不紧急）。
  String? _urgentChoice;

  /// 重要轴的选择：`'important'` / `'notimportant'` / `null`（没点过 = 不重要）。
  String? _importantChoice;

  /// 新建请求进行中。
  bool _creating = false;

  /// 正在勾完成的待办 id（只禁用那一行的勾选框，不冻整页）。
  String? _completingId;

  /// 正在捞取的待办 id（只禁用那一行的按钮，不冻整页）。
  String? _pullingId;

  /// 正在加入主页计划的待办 id（只禁用那一行的按钮，不冻整页）。
  String? _planningId;

  /// 行内错误横幅文案；`null` 表示无错误。
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _due.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final pool = ref.watch(todoPoolWithDoneProvider);
    final target = ref.watch(todoPullTargetDateProvider);
    // 「已填时间」是派生事实：加载中 / 出错就当没有徽标，绝不编造。
    final slotted =
        ref.watch(slottedTodosProvider).asData?.value ??
            const <String, SlottedTodo>{};
    final countLabel = pool.maybeWhen(
      // 计数只算还没做完的：已完成的行留在表里是为了给 ✅，不该灌进「可用 N 条」。
      data: (rows) => l10n.dialogPoolAvailable(
        rows.where((row) => row.status == TodoStatus.open).length,
      ),
      orElse: () => l10n.dialogPoolLoading,
    );
    final error = _error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const DateBar(),
        const SizedBox(height: AppTokens.gapCard),
        _PoolHead(subtitle: l10n.dialogPoolHead(countLabel, target)),
        const SizedBox(height: AppTokens.gapCard),
        _buildCreateForm(),
        if (error != null) ...<Widget>[
          const SizedBox(height: 10),
          _ErrorBanner(
            key: const ValueKey<String>('todo-pool-error'),
            message: error,
          ),
        ],
        const SizedBox(height: AppTokens.gapCard),
        pool.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
          error: (error, stack) => _ErrorBanner(message: '$error'),
          data: (rows) => rows.isEmpty
              ? const _EmptyState(key: ValueKey<String>('todo-pool-empty'))
              : _buildTable(rows, slotted),
        ),
      ],
    );
  }

  /// 新建待办表单。
  ///
  /// 外层用 [Wrap] 而不是 `Row`：元信息一行的总宽会随字号缩放（裁定 B 的 200%）
  /// 变化，`Row` 会直接溢出，`Wrap` 只会换行。
  Widget _buildCreateForm() {
    final t = context.tokens;
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(AppTokens.radius),
        border: Border.all(color: t.hairSoft, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TextField(
            key: const ValueKey<String>('todo-new-title'),
            controller: _title,
            textInputAction: TextInputAction.done,
            style: _bodyStyle(tokens: t, size: 13, color: t.ink),
            onSubmitted: (_) => _submit(),
            decoration: _fieldDecoration(
              tokens: t,
              hint: l10n.dialogPoolTitleHint,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              SizedBox(
                width: 148,
                child: TextField(
                  key: const ValueKey<String>('todo-new-due'),
                  controller: _due,
                  style: _bodyStyle(tokens: t, size: 13, color: t.ink),
                  decoration: _fieldDecoration(
                    tokens: t,
                    hint: l10n.dialogPoolDueHint,
                  ),
                ),
              ),
              // 两条轴各两枚芯片：同一轴互斥由「点谁就把状态改成谁」保证，
              // 两轴都没点 ⇒ 不紧急 / 不重要 ⇒ Q4。
              _axisChip(
                keyName: 'todo-new-urgent-urgent',
                label: l10n.commonAxisUrgent,
                selected: _urgentChoice == 'urgent',
                onPressed: () => setState(() => _urgentChoice = 'urgent'),
              ),
              _axisChip(
                keyName: 'todo-new-urgent-noturgent',
                label: l10n.commonAxisNotUrgent,
                selected: _urgentChoice == 'noturgent',
                onPressed: () => setState(() => _urgentChoice = 'noturgent'),
              ),
              _axisChip(
                keyName: 'todo-new-important-important',
                label: l10n.commonAxisImportant,
                selected: _importantChoice == 'important',
                onPressed: () => setState(() => _importantChoice = 'important'),
              ),
              _axisChip(
                keyName: 'todo-new-important-notimportant',
                label: l10n.commonAxisNotImportant,
                selected: _importantChoice == 'notimportant',
                onPressed: () =>
                    setState(() => _importantChoice = 'notimportant'),
              ),
              _PoolButton(
                key: const ValueKey<String>('todo-new-submit'),
                label: l10n.dialogPoolAddToToday,
                primary: true,
                onPressed: _creating ? null : _submit,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 一枚「轴芯片」：单选项 [ChipRow] 外面挂一个固定 widget key。
  ///
  /// [ChipRow] 只接受整条 key（`_ChipButton` 是私有实现，不透传 per-chip key，
  /// 且 `chip_row.dart` 不在本批写集内），所以把 key 挂在外层 [KeyedSubtree]。
  /// `KeyedSubtree` 的 render object 就是子节点的 —— `tester.tap(find.byKey(…))`
  /// 依然打在芯片本体上，不是打在空气里。
  ///
  /// [selected] 为假时传空集：芯片回到「未选」的常态外观，而不是自己记一个
  /// 「被取消」的三态。四个 key 的名字由实现契约 C 定死。
  Widget _axisChip({
    required String keyName,
    required String label,
    required bool selected,
    required VoidCallback onPressed,
  }) {
    return KeyedSubtree(
      key: ValueKey<String>(keyName),
      child: ChipRow(
        options: <ChipOption>[ChipOption(key: keyName, label: label)],
        selected: selected ? <String>{keyName} : const <String>{},
        onChanged: (_) => onPressed(),
      ),
    );
  }

  /// 待办表格（表头 + 行）。列宽固定，标题列吃掉剩余宽度。
  Widget _buildTable(List<Todo> rows, Map<String, SlottedTodo> slotted) {
    final t = context.tokens;
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(AppTokens.radius),
        border: Border.all(color: t.hairSoft, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: t.hair)),
            ),
            child: Row(
              children: <Widget>[
                // 「完成」列在最左：勾选框挨着行首，扫读时不会和动作按钮混淆。
                _fixed(_wDone, _headCell(l10n.goalsColumnDone)),
                Expanded(child: _headCell(l10n.commonTitle)),
                _fixed(_wPriority, _headCell(l10n.dialogPoolColPriority)),
                _fixed(_wEst, _headCell(l10n.dialogPoolColEst)),
                _fixed(_wQuadrant, _headCell(l10n.dialogPoolColQuadrant)),
                _fixed(_wDue, _headCell(l10n.dialogPoolColDue)),
                _fixed(_wAction, _headCell(l10n.dialogPoolColAction)),
              ],
            ),
          ),
          for (int i = 0; i < rows.length; i++)
            _TodoRow(
              key: ValueKey<String>('todo-row-${rows[i].id}'),
              todo: rows[i],
              // 只读徽标，放在标题单元格内 ⇒ 表头列数不受影响。
              slottedLabel: slotted[rows[i].id] == null
                  ? null
                  : l10n.dialogPoolScheduled(
                      formatMinute(slotted[rows[i].id]!.startMinute),
                    ),
              last: i == rows.length - 1,
              pulling: _pullingId == rows[i].id,
              planning: _planningId == rows[i].id,
              completing: _completingId == rows[i].id,
              onPull: () => _pull(rows[i]),
              onPlan: () => _planToMain(rows[i]),
              onDone: () => _complete(rows[i]),
            ),
        ],
      ),
    );
  }

  Widget _headCell(String label) {
    final t = context.tokens;
    return Text(label, style: _bodyStyle(tokens: t, size: 11.5, color: t.meta));
  }

  Widget _fixed(double width, Widget child) {
    return SizedBox(width: width, child: Align(alignment: Alignment.centerLeft, child: child));
  }

  /// 新建一条待办，并**立即**把它加入主页计划（B39 表单的唯一动作）。
  ///
  /// 建待办与排期合成一步：用户点一次就得到「池子里有这条、计划里也有这条」，
  /// 不必先新建再回行尾点第二下。
  ///
  /// 落点 = 待办自己的 `due_date`；没填到期日就进今天（C6）。象限恒有值：
  /// 两轴都没点 ⇒ 不紧急 / 不重要 ⇒ Q4，写库不留 NULL（C3）。
  Future<void> _submit() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = l10n.dialogTodoTitleRequired);
      return;
    }

    final String dueText = _due.text.trim();
    final String? dueDate = dueText.isEmpty ? null : dueText;
    final Quadrant quadrant = quadrantOf(
      important: _importantChoice == 'important',
      urgent: _urgentChoice == 'urgent',
    );

    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      final repos = ref.read(repositoriesProvider);
      final String todoId = await repos.todo.create(
        title: title,
        dueDate: dueDate,
        quadrant: quadrant.code,
      );
      await repos.todo.pullToPlan(todoId, dueDate ?? ref.read(todayProvider));
      _title.clear();
      _due.clear();
      _urgentChoice = null;
      _importantChoice = null;
      ref.invalidate(todoPoolProvider);
      ref.invalidate(todoPoolWithDoneProvider);
      ref.invalidate(slottedTodosProvider);
    } on ArgumentError catch (error) {
      // 仓储层对空标题 / 非法日历日抛 ArgumentError；原文直接给用户看。
      setState(() => _error = '${error.message}');
    } catch (error) {
      setState(() => _error = '$error');
    } finally {
      if (mounted) {
        setState(() => _creating = false);
      }
    }
  }

  /// 勾选一条待办为已完成。
  ///
  /// 只写 `todo` 本体（`status` + `completed_at`），**不碰**计划行 ——
  /// 见 `TodoRepository.markDone` 的注释。这里失效 `todoPoolProvider` 是给
  /// 右栏看的：右栏只查 `status='open'`，勾掉的条目会自然消失，右栏本身零改动。
  Future<void> _complete(Todo todo) async {
    setState(() {
      _completingId = todo.id;
      _error = null;
    });
    try {
      await ref.read(repositoriesProvider).todo.markDone(todo.id);
      ref.invalidate(todoPoolProvider);
      ref.invalidate(todoPoolWithDoneProvider);
    } on StateError catch (error) {
      setState(() => _error = error.message);
    } catch (error) {
      setState(() => _error = '$error');
    } finally {
      if (mounted) {
        setState(() => _completingId = null);
      }
    }
  }

  /// 把一条待办捞进当前选中日。
  Future<void> _pull(Todo todo) async {
    final date = ref.read(todoPullTargetDateProvider);
    setState(() {
      _pullingId = todo.id;
      _error = null;
    });
    try {
      await ref.read(repositoriesProvider).todo.pullToPlan(todo.id, date);
      // 池子是 FutureProvider ⇒ 必须显式失效；今日计划是 Stream ⇒ 自动 +1。
      ref.invalidate(todoPoolProvider);
      ref.invalidate(todoPoolWithDoneProvider);
    } on StateError catch (error) {
      // 非 open / 已被删 / 不存在：仓储层抛 StateError，`message` 就是原因。
      setState(() => _error = error.message);
    } catch (error) {
      setState(() => _error = '$error');
    } finally {
      if (mounted) {
        setState(() => _pullingId = null);
      }
    }
  }

  /// 把一条待办加入主页计划（Task 56 诉求 2 的终点）。
  ///
  /// 日期口径：待办自己的到期日（`due_date`）；没有到期日就进今天。
  /// 只走 `pullToPlan`（建 `plan_item` + 写 `source_todo_id`）—— **不置 done**，
  /// 待办本体仍留在池子里（待办池只查 `status='open'`）。
  Future<void> _planToMain(Todo todo) async {
    final String date = todo.dueDate ?? ref.read(todayProvider);
    setState(() {
      _planningId = todo.id;
      _error = null;
    });
    try {
      await ref.read(repositoriesProvider).todo.pullToPlan(todo.id, date);
      ref.invalidate(todoPoolProvider);
      ref.invalidate(todoPoolWithDoneProvider);
      ref.invalidate(slottedTodosProvider);
    } on StateError catch (error) {
      // 同一天已经捞过 ⇒ 仓储层抛 StateError，`message` 就是原因。
      setState(() => _error = error.message);
    } catch (error) {
      setState(() => _error = '$error');
    } finally {
      if (mounted) {
        setState(() => _planningId = null);
      }
    }
  }
}

/// 列宽（与表头、行共用同一组常量）。
/// 「完成」列只装一枚勾选框 / 一个 ✅，窄到不抢标题的宽度。
const double _wDone = 34;
const double _wPriority = 72;
const double _wEst = 72;
const double _wQuadrant = 64;
const double _wDue = 96;
/// 动作列宽：装得下「捞入」+「加入主页计划」两个按钮（Task 56）。
const double _wAction = 132;

/// 页头：标题 + 副标（条数 · 捞入日期）。
class _PoolHead extends StatelessWidget {
  const _PoolHead({required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          l10n.dialogPoolTitle,
          style: TextStyle(
            fontFamily: AppFonts.display,
            fontFamilyFallback: AppFonts.displayFallback,
            fontSize: 24,
            fontWeight: FontWeight.w600,
            height: 1.2,
            color: t.ink,
          ),
        ),
        const SizedBox(height: 2),
        Text(subtitle, style: _monoStyle(tokens: t, size: 11.5, color: t.faint)),
      ],
    );
  }
}

/// 表格的一行。
class _TodoRow extends StatelessWidget {
  const _TodoRow({
    super.key,
    required this.todo,
    required this.last,
    required this.pulling,
    required this.planning,
    required this.completing,
    required this.onPull,
    required this.onPlan,
    required this.onDone,
    required this.slottedLabel,
  });

  final Todo todo;

  /// 已排期只读徽标文案（`已排期 09:15`）；`null` = 未排期。
  final String? slottedLabel;
  final bool last;
  final bool pulling;
  final bool planning;
  final bool completing;
  final VoidCallback onPull;
  final VoidCallback onPlan;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(bottom: BorderSide(color: t.hairSoft)),
      ),
      child: Row(
        children: <Widget>[
          // 「完成」列：未完成给勾选框，勾完立刻变成 ✅（行不消失，看得见结果）。
          SizedBox(
            width: _wDone,
            child: Align(
              alignment: Alignment.centerLeft,
              child: todo.status == TodoStatus.done
                  ? Text(
                      '✅',
                      key: ValueKey<String>('todo-done-mark-${todo.id}'),
                      style: _bodyStyle(tokens: t, size: 13, color: t.ink),
                    )
                  : SizedBox(
                      width: 22,
                      height: 22,
                      child: Checkbox(
                        key: ValueKey<String>('todo-done-${todo.id}'),
                        value: false,
                        onChanged: completing ? null : (_) => onDone(),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        side: BorderSide(color: t.hairStrong),
                        activeColor: t.ink,
                        checkColor: t.paper,
                      ),
                    ),
            ),
          ),
          Expanded(
            child: Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    todo.title,
                    style: _bodyStyle(tokens: t, size: 13, color: t.ink),
                  ),
                ),
                if (slottedLabel != null) ...<Widget>[
                  const SizedBox(width: 8),
                  Text(
                    slottedLabel!,
                    style: _bodyStyle(tokens: t, size: 11, color: t.meta),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(
            width: _wPriority,
            child: Text(todo.priorityAbc?.code ?? '—', style: _monoStyle(tokens: t)),
          ),
          SizedBox(
            width: _wEst,
            child: Text(
              // 库里只存分钟数；显示侧统一走确定性阶梯（90 分钟 / 2 小时 / 1 日…）。
              todo.estMinutes == null
                  ? '—'
                  : formatEstDuration(todo.estMinutes!, l10n),
              style: _monoStyle(tokens: t, size: 12, color: t.meta),
            ),
          ),
          SizedBox(
            width: _wQuadrant,
            child: Text(todo.quadrant?.code ?? '—', style: _monoStyle(tokens: t)),
          ),
          SizedBox(
            width: _wDue,
            child: Text(
              todo.dueDate ?? '—',
              style: _monoStyle(tokens: t, size: 11.5, color: t.meta),
            ),
          ),
          SizedBox(
            width: _wAction,
            child: Align(
              alignment: Alignment.centerLeft,
              // 两个动作并排放：大字号档下宁可换行，也不许把按钮挤出格子。
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  // 已完成行不给动作（C10）：它已经从「池子里的活」退场，
                  // 捞入 / 加入计划都没有意义，也要防误点。
                  if (todo.status != TodoStatus.done) ...<Widget>[
                    _PoolButton(
                      key: ValueKey<String>('todo-pull-${todo.id}'),
                      label: l10n.dialogTodoPull,
                      dense: true,
                      onPressed: pulling ? null : onPull,
                    ),
                    _PoolButton(
                      key: ValueKey<String>('todo-plan-${todo.id}'),
                      label: l10n.dialogPoolAddToToday,
                      dense: true,
                      onPressed: planning ? null : onPlan,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 空态。
class _EmptyState extends StatelessWidget {
  const _EmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(AppTokens.radius),
        border: Border.all(color: t.hairSoft, width: 1),
      ),
      child: Text(
        l10n.dialogPoolEmptyLong,
        style: _bodyStyle(tokens: t, size: 12.5, color: t.faint),
      ),
    );
  }
}

/// 行内错误横幅（不用 `SnackBar` —— 内容体没有 `Scaffold`，定位不可靠）。
class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: t.accentWash,
        borderRadius: BorderRadius.circular(AppTokens.radius),
        border: Border.all(color: t.accent, width: 1),
      ),
      child: Text(message, style: _bodyStyle(tokens: t, size: 12.5, color: t.accentInk)),
    );
  }
}

/// 账页按钮（`_GhostAction` / 主按钮两态）。
///
/// 主按钮用 `--ink` 反白：`.btn.pri` 是 B 版允许反白的三处之一。
class _PoolButton extends StatefulWidget {
  const _PoolButton({
    super.key,
    required this.label,
    this.onPressed,
    this.primary = false,
    this.dense = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool dense;

  @override
  State<_PoolButton> createState() => _PoolButtonState();
}

class _PoolButtonState extends State<_PoolButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = widget.onPressed != null;
    final Color background;
    final Color foreground;
    if (!enabled) {
      background = t.sunken;
      foreground = t.faint;
    } else if (widget.primary) {
      background = _hovered ? t.ink2 : t.ink;
      foreground = t.paper;
    } else {
      background = _hovered ? t.sunken : t.card;
      foreground = _hovered ? t.ink : t.ink2;
    }

    return Semantics(
      button: true,
      enabled: enabled,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(AppTokens.radius),
          child: InkWell(
            onTap: widget.onPressed,
            borderRadius: BorderRadius.circular(AppTokens.radius),
            child: Container(
              constraints: BoxConstraints(minHeight: widget.dense ? 22 : 28),
              padding: EdgeInsets.symmetric(
                horizontal: widget.dense ? 6 : 10,
                vertical: widget.dense ? 2 : 5,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTokens.radius),
                border: Border.all(
                  color: widget.primary && enabled
                      ? t.ink
                      : t.hairStrong,
                  width: 1,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                widget.label,
                style: _bodyStyle(
                  tokens: t,
                  size: widget.dense ? 11.5 : 12.5,
                  color: foreground,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 输入框统一外观：4px 圆角 + `hair-strong` 边（可交互边界）+ `card` 底。
InputDecoration _fieldDecoration({
  required ThemeTokens tokens,
  required String hint,
}) {
  OutlineInputBorder border(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTokens.radius),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  return InputDecoration(
    hintText: hint,
    hintStyle: _bodyStyle(tokens: tokens, size: 12.5, color: tokens.faint),
    isDense: true,
    filled: true,
    fillColor: tokens.card,
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    border: border(tokens.hairStrong),
    enabledBorder: border(tokens.hairStrong),
    focusedBorder: border(tokens.ink, width: 1.5),
  );
}

/// 正文字体样式（`AppFonts.body` + 兜底族）。
TextStyle _bodyStyle({
  required ThemeTokens tokens,
  double size = 12.5,
  Color? color,
}) {
  return TextStyle(
    fontFamily: AppFonts.body,
    fontFamilyFallback: AppFonts.bodyFallback,
    fontSize: size,
    color: color ?? tokens.ink,
    height: 1.45,
  );
}

/// 数字字体样式（`AppFonts.mono` + `tabular-nums`）。
TextStyle _monoStyle({
  required ThemeTokens tokens,
  double size = 11.5,
  Color? color,
}) {
  return TextStyle(
    fontFamily: AppFonts.mono,
    fontFamilyFallback: AppFonts.monoFallback,
    fontSize: size,
    color: color ?? tokens.meta,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );
}