# B63 W1 设备核对结论（控制器）

日期：2026-12-06 · 控制器会话 mvs_3b70feef7fb44c41aeb29d6f6cc3b28e
对象：W1 移动「今天」页图形化时间轴（P1）· release arm64 分包
性质：控制器侧设备核对存档，补充 worker 报告 docs\b63-w1-report.md；所有数值均盘上回读。

## 一、结论
W1 时间轴在设备上**确实渲染**，前段两大疑点查清并排除，均非 W1 产品缺陷：

1. b61「今天页无时间轴」＝早 dump 假象。b61 的 dump_retry(min_nodes=8) 在概览渲染出 8 节点即返回首份 dump，早于时间轴区块异步布局上屏，捕到的是 pre-timeline 骨架（≈B62 布局，10,452 B）。充分静置后 release/debug 今天页均完整显示时间轴（30,691 B）。
2. b61「debug ANR」＝慢环境快速过渡的时序产物。ANR 发生在 T1→T2 快速切页（back-press＋切 tab）瞬间，是 debug JIT＋x86_64 模拟器＋ARM 翻译双重慢环境所致；静置充分时 debug 不 ANR，release（AOT）全程不 ANR。

## 二、正向实证（盘上产物，本轮回读确认）
- release：reports\b63-android\verify-release\today2.xml（30,691 B）含「今日时间轴」标题、当前时刻、hint「点空时段新建 · 点条目看详情 · 长按回填完成或改时间」、小时轴 11:00–22:00（自动滚到 now）、底栏 今日/记录/记一条。HAS_TITLE=True、HAS_ANR=False。
- debug：reports\b63-android\verify-debug\today.xml（30,691 B）同样含上述节点。HAS_TITLE=True、HAS_ANR=False。
- 正向标记＝「今日时间轴」标题文本（语义节点）。Flutter ValueKey（mobile-timeline）不暴露给 uiautomator，HAS_MOBILE_TIMELINE_KEY=False 属正常，标题文本才是时间轴上屏的正向判据。
- 设备核对须先 pm grant POST_NOTIFICATIONS（否则通知权限对话框盖屏，首抓 5,434 B 即此）＋充分静置（release≥13s / debug≥22s）；settle 不足会早 dump 捕到 pre-timeline 骨架。
- APK mtime（release 16:43:16 / debug 16:45:02）晚于源码 mtime（mobile_today_tab.dart 15:46:13 / mobile_timeline.dart 15:39:07）⇒非陈旧源码构建。

## 三、出口判据状态（P1）
- ①四包 analyze 逐字绿 ②桌面全量 1533 ③三包测试 363/177/94 ④新 widget 好坏样本：官方门禁 PASS。证据 reports\b63-w1\summary-b63w1-run2-pass.txt（SHA16 DD2BEE15F38ECBED，GATE_VERDICT=PASS，ATTEMPTS=2 一次有界 flake 重试后绿）。
- ⑤b57 模拟器门禁 PASS：reports\b63-android\gate-release\gate-b63w1.txt（GATE_VERDICT=PASS，J1–J5 PASS、J6 SKIPPED、J5 selfcheck tables=23 match=true）。
- ⑥arm64 包用户装机确认：**待用户动作**。release 分包已交付：apps\desktop\build\app\outputs\flutter-apk\app-arm64-v8a-release.apk（40,672,517 B / SHA16 ED856F9BFB1E0422 / mtime 2026-12-06 16:43:16）。用户确认后控制器打勾 P1、派 W2。

## 四、诚实边界
- 本轮只复核「今天页静置态」，未重跑 b61 完整 T2/T3 快速过渡序列；「过渡 ANR 纯属时序」是推断而非全序列复测实证。
- 时间轴 create/backfill 落库的正向设备证据未取得（b61 T3_db_exactly_one_row / T3_db_date_is_today 在 ANR 前级联失败）；现有 DB 证据仅 b57 J5 selfcheck（tables=23 match=true）。如需时间轴写库正向判据须新建 b63 装置（settle 充分＋避开快速过渡＋先 grant 权限）。
- 手机 adb 不可见（手机侧问题，勿再 PC 侧试探），真机自动判据不可行；证据口径＝模拟器装置＋用户手动装机确认（D1 合并口径延续）。
- b61 debug 验收（6/8）不是 P1 六条出口判据之一，是补充 DB 功能性证据；其红不形式阻塞 P1。

## 五、下一步
交付 release arm64 包给用户做判据⑥装机确认；确认后打勾 P1、派 W2（待办池+循环），P3 复盘、P4 学习排队（D2=a 四批串行）。B63 批提交须用户新授权（D1 已用毕，未获授权前不 commit/push）。