# B62 P3 · 本机安卓虚拟机可行性研究与安装调试记录

- 日期：2026-12-06（控制器会话，B62 批）
- 用户指令（~09:01）：「请研究是否可以在本机安装安卓虚拟机。并直接在本机进行安装调试。」
- 本文件匹配门禁白名单 `docs/b62-*`；结论一律以盘上实测为准（R5）。

## §1 结论（一句话）

本机**已有**完整可用的安卓虚拟机环境（B57/B60/B61/W2 设备证据均出自它）；**纯 arm64 虚拟机**技术上可装但实践不可用（x86_64 主机无跨架构硬件加速）；可行的本机路径 = 现有 x86_64 模拟器 + **ARM 翻译桥（ndk_translation）**安装运行 arm64 包——本机桥能力已实测成立（§4）。

## §2 本机盘点（盘上实测）

- SDK：`C:\Tools\android`（emulator / cmdline-tools / platform-tools / system-images 齐全）。
- emulator 版本 **37.3.10.0**（build 16970787）；adb = `C:\Tools\android\platform-tools\adb.exe`。
- 现有 AVD **actlogB57**：API 36（Android 16）google_apis **x86_64**，1080x2400@420，data 10G；
  config = `C:\Users\Duanyi\.android\avd\actlogB57.avd\config.ini`（另有 `.b57wrongdev-20261205-021931` 归档副本）。
- 硬件加速：`emulator -accel-check` ⇒ **WHPX (10.0.26300) is installed and usable**；CPU = Intel i9-10900 @2.80GHz；HypervisorPresent=True。
- arm64 目标二进制存在：`C:\Tools\android\emulator\qemu\windows-x86_64\qemu-system-aarch64.exe`（另有 -headless 版）。
- 已装系统镜像仅 `system-images\android-36\google_apis\x86_64`，**无 arm64 镜像**；C 盘余量 94.14 GB（下载镜像空间充足）。
- 盘点时 `adb devices` 为空（模拟器未运行）；本回合已重启（§6）。

## §3 为什么不装纯 arm64 虚拟机

1. x86_64 主机跑 arm64 guest = QEMU **TCG 纯软件逐指令翻译**；WHPX/KVM 只加速**同架构** guest，跨架构无硬件加速——这是 QEMU/WHPX 的机制事实。
2. 多源一致：慢 5–10 倍以上、启动数十分钟、UI 交互与帧取证不可用。
3. `docs\b62-plan.md` §7（行 128）本就预判：「x86_64 主机无法高效跑 arm64 模拟器镜像 ⇒ 须用户真机」。
4. 裁决：技术上可装（二进制在、磁盘够），但尝试成本极高、产出的是不可用证据 ⇒ **不做**。

采信来源（已检索）：
- https://www.devopssupport.in/blog/resolving-the-emulator-architecture-mismatch-error/（arm64-on-x86_64 架构失配）
- https://deepwiki.com/thyrlian/AndroidSDK/5.3-running-the-android-emulator（ARM 镜像任意主机可跑但慢、-accel off）
- https://tsight.io/articles/19474973（TCG 5–10x 开销、KVM 须同架构）
- https://mefmobile.org/how-to-install-apks-with-arm-native-code-on-an-android-emulator/（APK ABI 与 native bridge 机制）

**不采信**：CSDN ask.csdn.net/questions/9541497 与 w3tutorials.net 所谓「新版模拟器内置 AArch64-on-x86_64 翻译器达 70–85% 速度 / ARM 镜像可 hypervisor 加速」——AI 内容农场说法，与上述机制事实矛盾。真实存在的机制是 §4 的 ARM 应用翻译桥，不是 arm64 系统镜像加速。

## §4 可行路径：x86_64 模拟器 + ARM native bridge（本机实证成立）

机制：Android 11+ 的 x86_64 google_apis 镜像内置 `libndk_translation.so`，可翻译执行 arm64-v8a 原生代码；只含 arm64 库的 APK 可正常安装运行。

本机实测（2026-12-06，重启 actlogB57 后 adb getprop）：

```
BOOT_COMPLETED=True（等待 15 s）；adb devices ⇒ emulator-5554  device
ro.dalvik.vm.native.bridge=libndk_translation.so
ro.product.cpu.abilist=x86_64,arm64-v8a
ro.product.cpu.abilist64=x86_64,arm64-v8a
ro.build.version.sdk=36
ro.build.version.release=16
ro.kernel.qemu=1
```

⇒ 设备 ABI 列表明确含 `arm64-v8a`，arm64-only APK 可经 `adb install` 安装。

执行链：`flutter build apk --target-platform android-arm64` → `adb -s emulator-5554 install -r` →
复跑 `reports\b57-android-gate.ps1`（-Apk 指向 arm64 包）+ `reports\b61-android\b61_device_accept.py` → 证据落 `reports\b62-android\`。

## §5 口径诚实（重要）

- 本路径设备 ABI 仍是 x86_64，arm64 代码经翻译层运行，**不等价于计划判据 7 的「arm64 真机」**。
- 证据一律标注 **emulator + ndk_translation**；P3 是否以此闭合（或继续等真机补证）**待用户裁决，裁决前 P3 不打勾**。
- 翻译层计时失真 ⇒ 本路径只取功能性证据（安装 / 启动 / 前台 / 正向标记 / UI 帧 / 设备验收），**不外推任何性能结论**（P1 基准仍以 desktop 装置为准）。
- 出包纪律（R3）：本 APK 是取证调试包，不进 `release\`、不上传、不替换站点；唯一可分发包 sha16 `7A953D5D1194CDC1` 不变。

## §6 安装调试动作记录（追加式）

1. 2026-12-06：P2 官方门禁复跑 PASS（summary 3,540 B / `29E223940FB5B66C` / RUN_AT 09:01:50），P2 已打勾（见 b62-plan §5 注记）。
2. 2026-12-06：重启模拟器 `Start-Process emulator.exe -ArgumentList '-avd','actlogB57','-no-boot-anim'`，15 s 完成启动；native bridge 实证见 §4。
3. 2026-12-06 ~09:19：首次 arm64 构建为**混合包**（未加 `--split-per-abi`），plain install 错选 x86_64 ⇒ 已归档 `app-release-hybrid-20261206-091937.apk`（40,874,474 B / `909F0C648851F9DB`），改用 `--split-per-abi` 重建纯包。
4. 2026-12-06 10:21：**纯 arm64 release 分包**构建 50 s ⇒ `app-arm64-v8a-release.apk`＝40,672,481 B / sha16 `294273490835CE83`；ZipFile 核对 lib 仅 arm64-v8a 5 条。plain `adb install -r`（无 --abi）⇒ Success，dumpsys primaryCpuAbi=**arm64-v8a**、versionName=1.2.15（`pure-arm64-evidence.txt`，CAPTURED_AT 10:21:47）。
5. b57 设备门禁（-Label b62-arm64，release 纯包）⇒ **GATE_VERDICT=PASS**：J1/J2/J2B/J3/J4/J5 全 PASS、J6 SKIPPED（预期）；FATAL/MISSINGPLUGIN/DART_EXCEPTION/DATA_DIR_ERROR 全 0；J5 标记命中 1（`database.selfcheck=OK … written=1 readback=1796523727826768 match=true`）；J4 帧 33 色 / NEARWHITE 0.8477 / 1080x2400 / 165,526 B；APP_PID=4332。全文 `gate\gate-b62-arm64.txt`。
6. b61 设备验收（release 纯包）⇒ **11/13**：11 条 UI/功能判据全 PASS；2 条 FAIL＝T3_db_exactly_one_row / T3_db_date_is_today，失败原文 `run-as: package not debuggable` ⇒ **构建模式约束（release 包不可 run-as），非产品缺陷**；DB 写读功能性由 b57 J5 标记承担。ACCEPT_EXIT=1。verdict 落盘 `release-accept-verdict.txt`；现场 20 文件在 `b61-accept\`。
7. 为让 run-as 判据可执行，重建**纯 arm64 debug 分包**（BUILD_EXIT=0 / 70 s）⇒ `app-arm64-v8a-debug.apk`＝117,381,784 B / sha16 `B5F51BBB7FF830B8`，lib 5 条全 arm64-v8a（debug 无 libapp.so 属预期）。b61 验收**两轮（r1=bg_bfd02194 / r2=bg_862fc14d）确定性 6/8**，同签名 FAIL＝T2_records_tab / T3_sheet_opens；失败现场 XML+focus 双证设备在 **launcher**；events 时间线：launch_time≈18–20 s，Focus entering 后 ~0.4–0.55 s 即 `wm_finish_activity … app-request`；无 crash/ANR。有界重试（2 轮）耗尽。
8. 手动复现（bg_42291291：force-stop→logcat -c→am start→静置 40 s）⇒ 焦点**仍在 MainActivity**（token 262434078 / task 58）、launch_time=17,937 ms、期间**无** wm_finish_activity ⇒ **activity 不自行死亡**，验收中的 finish 系装置动作触发。Leading hypothesis（未完全证明）：翻译层长启动使装置固定 sleep 失同步，T1 后的 BACK（b61 装置行 336）落在路由栈已空时刻 ⇒ FlutterActivity back→finish。证据 `repro-launch-events.txt`（222 行）/ `repro-launch-ui.xml`。
9. **降级口径（待用户裁决，裁决前 P3 不打勾）**：release 11/13（2 条 DB 判据注明 release 不可 run-as）+ b57 J5 标记承担 DB 功能性证据；debug 6/8 如实标注为翻译层计时/装置交互 artifact（非产品 UI 缺陷）。不改装置、不绕判据、不再重跑。verdict 落盘 `debug-accept-verdict.txt`；r2 现场含全量 logcat 在 `b61-accept-debug-r2\`。本节全部数字均盘上回读复核（R5 / 坑 100）。
