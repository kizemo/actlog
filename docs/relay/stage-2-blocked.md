# Stage 2 · A2 底色分离守卫 —— **BLOCKED**（停链，待人工裁决）

| 项 | 值 |
|---|---|
| 阶段 | 2 / 6 —— `b14-inkwash-guard` |
| 状态 | **blocked**（未写守卫、未派 worker、未起 stage 3） |
| 本环会话 | `mvs_0594cecc9a0844dc96225ad2dfd43e5b` |
| 落盘时间 | 2026-11-27T01:42:13+08:00 |
| 仓库 | HEAD `1b42e7cee219bae01cc099244813055a5e59d91c`，`git status --porcelain --untracked-files=all` = 30 条 |
| 上游派工书 | `docs\relay\stage-1-inventory.md`（18,540 B / sha16 `4134be1d61749eb6` / mtime 2026-11-27 01:38:11） |
| 写集纪律 | 控制器**零改动** `apps\**`、`packages\**`、`reports\**`；本环未派 worker，故 `apps\desktop\test\b14_theme_test.dart` 仍为 14,462 B / sha16 `1d1af2bc49beb5c5`（与 stage 1 交付时逐字节相同） |

---

## 1. 结论

A2 的判据是「活动底色 `tokens.inkWash` 与模块底色 `tokens.card` 对比度 ≥ 3:1」，覆盖 3 档 accent × 明暗两态共 6 组。

**六组实测全部落在 1.1042–1.1589 之间，没有一组达到 3.0，最接近的一组仍差 2.6 倍以上。**

按上游派工书第 2 条显式分支（`stage-1-inventory.md:164`）：「若任一组 < 3:1，停链写 blocked」——本环停在 blocked，**不写断言**。若强行按 3:1 写守卫，该断言对当前代码必红，会把整棵树留红，直接违反派工书里「已确认该断言对当前代码必绿」的前提。

这不是「加一个测试就能闭合的缺口」，而是**用户第③条诉求（活动页签不与模块底色融于一体）在现有设计色的数值上尚未满足**，属产品口径问题，只能由用户裁决。

---

## 2. 六组实测值

口径：WCAG 2.x relative luminance，与 `apps\desktop\test\b14_theme_test.dart` 内 `_luminance` / `_contrast` 同式——
`sRGB 通道 c/255`；`c ≤ 0.03928 ? c/12.92 : ((c+0.055)/1.055)^2.4`；`L = 0.2126·R + 0.7152·G + 0.0722·B`；`contrast = (Lhi+0.05)/(Llo+0.05)`。

| 组 | 活动底色 `inkWash` | 模块底色 `card` | L(inkWash) | L(card) | **对比度** | 判据 3.0 |
|---|---|---|---|---|---|---|
| ink-light | `0xFFEFE9DE` | `0xFFFBFAF6` | 0.8190 | 0.9553 | **1.1569** | ❌ 缺 2.59× |
| green-light | `0xFFE6EDDF` | `0xFFFAFCF7` | 0.8272 | 0.9666 | **1.1589** | ❌ 缺 2.59× |
| blue-light | `0xFFE3EAF3` | `0xFFF8FAFD` | 0.8165 | 0.9542 | **1.1589** | ❌ 缺 2.59× |
| ink-dark | `0xFF2B2620` | `0xFF221E1A` | 0.0200 | 0.0134 | **1.1042** | ❌ 缺 2.72× |
| green-dark | `0xFF262E1F` | `0xFF1F2419` | 0.0246 | 0.0162 | **1.1271** | ❌ 缺 2.66× |
| blue-dark | `0xFF232A33` | `0xFF1B1F25` | 0.0225 | 0.0135 | **1.1427** | ❌ 缺 2.63× |

「缺 N×」= 3.0 ÷ 实测值。

**色值来源行号**（`apps\desktop\lib\src\theme\theme_tokens.dart`，23,114 B / sha16 `475e868f4559c8fb` / mtime 2026-11-27 00:21:20）：

- 浅态 ink 档：`card` L505、`inkWash` L517
- 深态 ink 档：`_darkCard` L73、`inkWash` L229
- green 浅：`card` L265、`inkWash` L269；blue 浅：`card` L292、`inkWash` L296
- green 深：`card` L327、`inkWash` L331；blue 深：`card` L346、`inkWash` L350

**复算自证**：本轮的六组数值由两条相互独立的计算路径得到（stage 2 首轮一次、本轮收尾重算一次），逐位相同；`ink-light` 的 `L(card)=0.9553` 与 `#FBFAF6` 手算吻合。公式自检：同色对比度按式恒为 1.0000，纯黑对纯白为 21.0000（WCAG 定义值）。

---

## 3. 要达 3:1 需要把 `inkWash` 改到什么明度

由 `(Lhi+0.05)/(Llo+0.05) ≥ 3` 反解（算术值为计算值，非实测）：

| 组 | 现状 L(inkWash) | 达 3:1 所需 L(inkWash) | 变动量级 |
|---|---|---|---|
| ink-light | 0.8190 | **≤ 0.2851** | 需降到现值的 ~35% |
| green-light | 0.8272 | ≤ 0.2889 | 同上量级 |
| blue-light | 0.8165 | ≤ 0.2847 | 同上量级 |
| ink-dark | 0.0200 | **≥ 0.1402** | 需升到现值的 ~7.0 倍 |
| green-dark | 0.0246 | ≥ 0.1486 | 同上量级 |
| blue-dark | 0.0225 | ≥ 0.1405 | 同上量级 |

结论：**不是「微调一个色值」**。浅态 `inkWash` 现在接近白（L 0.82，与 card 0.955 只差一档米色），要达 3:1 必须压成**中等明度的米/棕**；深态反之必须提亮成**中等明度的暖灰**。合计牵动 6 个历史常量。

另一条可行方向是反向改 `card`（压暗浅态 / 提亮深态），但 `card` 是全模块底色，波及面远大于 `inkWash`，且同样要动历史常量。两条路都绕不开「改设计色」。

---

## 4. 硬冲突：3:1 与 B14 口径② 不可同时满足

`AGENTS.md:616` 逐字（B14 三条新增口径）：

> ① **页签选中态** —— 活动页签底色用 `tokens.inkWash`（**不得再用 `tokens.card`**，会与模块底色融成一片）+ 顶部 3px `tokens.ink` 指示条（键 `goal-blueprint-tab-indicator-{key}`）+ 字重 w600；非活动仍 `tokens.sunken`。② **三主题 accent 真源** —— `theme\theme_tokens.dart` 的 `enum AppAccent {ink, green, blue}` 是唯一色源，配 `lightFor` / `darkFor` 两套；**`ink` 档必须返回历史常量实例**（默认主题逐字节不变是硬约束）；装配点唯一（`app.dart` 传 `prefs.accent`），设置页「配色」行三枚 chip 是唯一入口。③ **就地编辑入口** …… **对比度判据**：标签文字对活动底色 ≥ 4.5:1（`b14_theme_test.dart` T4-T6，浅深各一，阈值不得放宽）。

冲突点：只要 3:1 成立，`inkWash` 就必须离开「近白米色 / 近黑暖色」区间 ⇒ `LightPalette` 与深态 palette 的 `inkWash` 常量必然改变 ⇒ **`ink` 档不再返回历史常量实例，默认主题不再逐字节不变**，与口径② 的硬约束正面相撞。

同时，3:1 不是既有项目标准：`AGENTS.md` 全文的对比度判据只有「标签文字 vs 活动底色 ≥ 4.5:1」这一条；`tools\gates\g4_contrast.ps1` 存在但 grep `inkWash|3\.0|3:1` 零命中（它只跑 `theme_tokens_test` + `app_theme_test`）。3:1 是 stage 1 引用 WCAG 2.1 SC 1.4.11 新提的**新增口径**，`stage-1-inventory.md:73` 自己也写了「是既有标准的引用，非新造阈值」——但它确实是**本项目新增的验收项**，只能由用户拍板。

**已排除的错误解法**：把阈值降到实测值附近（如 1.05）来凑绿。任何两个不同颜色几乎恒过该值，判据零鉴别力，等于自造标准篡改用户口径。

---

## 5. 对 stage-1 盘点的两处订正

**订正 A** —— `stage-1-inventory.md:72` 原文：

> ⇒ 把活动底色改回 `tokens.card` 时整套测试仍全绿，这正是 D14 担心的退化路径。

实测：**不成立**。`apps\desktop\test\b14_theme_test.dart:212` 已有

```dart
expect(_paints(tester, _tab('ultimate'), tokens.card), isFalse);
```

（紧邻 `:213` 还有 `tokens.paper isFalse`，`:210` 是 `tokens.inkWash isTrue`）。把活动底色改回 `tokens.card` 会让 light/ink 档的 B14-3 首个 test 立即转红。所以「改回 card 无人报警」这条退化路径**已被部分覆盖**。

真实缺口更精确地说是：**缺「面-面数值阈值」**，不是「零守卫」。语义上二者不同——`_paints(..., tokens.card) isFalse` 只证明活动底色**不等于** card，不证明二者**对比度够**；两个不同但亮度接近的颜色（正是当前 1.10–1.16 的现状）照样通过 T3-1。

**订正 B** —— `stage-1-inventory.md:76` 原文：

> **先做**：本环已确认该断言对当前代码必绿（inkWash `0xFFE6EDDF` / `0xFF2B2620` 等 vs card 不同值），所以不会把树留红。

该前提把「色值不相等」误当成「对比度达标」。六组实测 1.1042–1.1589 ⇒ 按 3:1 落地必红。stage 1 自己在 `:151` 留的口子已经命中：

> 若当前值 < 3:1 则此项**升级为需人拍板**（那意味着用户第③条诉求在数值上仍未满足）。

---

## 6. 已验证 / 推断 / 未验证

**已验证（本环实测或盘上回读）**

1. 六组 `inkWash` vs `card` 对比度：1.1569 / 1.1589 / 1.1589 / 1.1042 / 1.1271 / 1.1427 —— 两条独立计算路径一致。
2. 12 个色常量及其行号（见第 2 节）来自 `theme_tokens.dart`，该文件 23,114 B / sha16 `475e868f4559c8fb`，本环未变。
3. `b14_theme_test.dart:212/213` 的既有不等值断言确实存在；该文件 14,462 B / sha16 `1d1af2bc49beb5c5`，本环**零改动**。
4. `AGENTS.md:616` 的 ①②③ 与 4.5:1 判据逐字如上（文件 367,562 B / sha16 `3905cd3d26e28b9a`）。
5. `tools\gates\g4_contrast.ps1` 存在，但不含 3:1 / `inkWash` 判据。
6. HEAD 与工作树条数：`1b42e7ce…`、30 条。

**推断（未实测，已标依据）**

1. 若把 `inkWash` 改到 3:1，`b14_theme_test.dart` 的 T4-6（`ink` 文字对 `inkWash` ≥ 4.5:1，浅深各一）会被同时牵动：中等明度底色上的文字对比度需重算。⇒ 设计改动必须把 3:1（面-面）与 4.5:1（文字-面）**联立求解**，本环未求解。
2. 反向改 `card` 同样可达 3:1，但波及全模块底色；本环未量化其影响面。

**未验证（本环主动不做，理由附后）**

1. 未跑 `flutter test`：本环零代码改动，跑测试不能把 1.15 变成 3.0，只会引入无关噪声；`All tests passed` 也证明不了 A2 成立。
2. 未做阳性对照：没有守卫可对照（阳性对照的前提是先有断言）。
3. 未取证肉眼观感：`stage-1-inventory.md:74` 已声明「数值上分离 ≠ 肉眼上不融」，D14 仍留 C 类。
4. 未估算 6 个新色值：属设计决策，链上不代拍。

---

## 7. 停止点：本环做过 / 没做过什么

**做过**：读状态机与派工书 → `relay-lock.ps1 -Action adopt`（持有人 = 本会话，stage=2）→ 取齐 12 个色常量与行号 → 两轮独立计算六组对比度 → 核对 `AGENTS.md:616` 与 `g4_contrast.ps1` 的权威口径 → 定位 `b14_theme_test.dart:212` 的既有断言 → 落盘本文件 → 回写 `docs\relay.json` → `relay-lock.ps1 -Action release`（依 `docs\relay\start-relay.ps1:192`：「If the chain must stop: write status=blocked …, release the lock …, Never start a next session in that case.」）。

**没做过（全部是有意为之）**

- 未改 `apps\desktop\test\b14_theme_test.dart`（本环唯一允许写集）——一个字节都没动。
- 未派 worker：派工书的前提（断言必绿）不成立，派出去只会让它写出红测试。
- 未建 `docs\relay\stage-2-scope.md`：该文件按派工书是「阳性对照记录」，本环无对照可记，内容并进本文件。
- 未调用 `session_create` 起 stage 3（停链条件命中）。
- 未做 git commit / push / tag（人工验收点）。

**锁处置**：按 `start-relay.ps1:192` 在写完本文件与 `relay.json` 后释放锁，实测回读：

```
LOCK_RELEASED holder=mvs_0594cecc9a0844dc96225ad2dfd43e5b
RELEASE_EXIT=0
LOCK_FREE path=F:\soft\00selfmade\practilog\docs\relay\.relay.lock
LOCK_EXIT=0
```

**回写回读**：`relay.json` 经 `ConvertFrom-Json` 解析通过 —— `status=blocked`、`current_stage=2`、`next_session_id` 为空、`stages[1].status=blocked`、`sessions` 2 条；`b14_theme_test.dart` 仍为 14,462 B / sha16 `1d1af2bc49beb5c5`（本环零改动的最硬证据）。释放锁前后 `git status` 计数均为 30，可对账：写入前含未跟踪的 `docs\relay\.relay.lock`（+1），释放后该文件消失（−1）、本文件新增（+1）。

---

## 8. 需用户裁决：两条互斥路径

### (a) 撤掉「面-面 3:1」这个新增口径，A2 以现有断言收口

以 `b14_theme_test.dart:210–213` 的 `inkWash isTrue` / `card isFalse` / `paper isFalse` 为验收，再加一条 `inkWash != card`（三档 accent × 明暗两态，6 组逐字不等），**零产品改动**，stage 2 记 done。

- 代价：用户第③条「不融于一体」在**数值上仍无保证**（现状 1.10–1.16:1）。肉眼是否可辨，由用户在装机版上定。
- 风险：低，纯 test-only，可逆。
- 反例提示：1.15:1 的米色 vs 近白，肉眼在小面积页签上通常是**勉强可辨但很弱**——这一点本环未取证，不作断言。

### (b) 保留 3:1 ⇒ 另立设计批次，并显式豁免「默认主题逐字节不变」

必须同时做三件事：

1. 改 6 个 `inkWash` 历史常量到中等明度（第 3 节给的是亮度界，具体色值需设计侧给），或反向改 `card`。
2. **显式豁免** `AGENTS.md:616` 口径② 的「`ink` 档必须返回历史常量实例（默认主题逐字节不变是硬约束）」。
3. 联立求解 T4-6 的文字 4.5:1，避免修好面-面又打破文字对比度。

- 代价：默认主题外观改变（截图级变化）+ 破坏一条既有硬约束；需重打安装包才能真机验收。
- 风险：中高，且不适合无人值守链自动做（外观变更属人工验收点）。

### 我的建议

先按 **(a)** 收口：数值守卫的鉴别力来自「不等值」而非「凑一个阈值」，`(a)` 零产品风险。把「肉眼不融」的更高要求留给 **(b)** 作为独立设计批次，由用户看着真机截图定色。若用户坚持 3:1 且不愿放弃「默认主题逐字节不变」，则两条要求本身不可同时满足，必须先松一条。

---

## 9. 复现命令

```powershell
# 六组对比度（与 b14_theme_test.dart 的 _luminance 同式）
$pairs=@(@{n='ink-light';a=0xEFE9DE;b=0xFBFAF6},@{n='green-light';a=0xE6EDDF;b=0xFAFCF7},@{n='blue-light';a=0xE3EAF3;b=0xF8FAFD},@{n='ink-dark';a=0x2B2620;b=0x221E1A},@{n='green-dark';a=0x262E1F;b=0x1F2419},@{n='blue-dark';a=0x232A33;b=0x1B1F25})
foreach($p in $pairs){
  $lums=@()
  foreach($cc in @($p.a,$p.b)){
    $r=(($cc -shr 16) -band 0xFF)/255.0; $g=(($cc -shr 8) -band 0xFF)/255.0; $bl=($cc -band 0xFF)/255.0
    $lr = if($r -le 0.03928){$r/12.92}else{[Math]::Pow(($r+0.055)/1.055,2.4)}
    $lg = if($g -le 0.03928){$g/12.92}else{[Math]::Pow(($g+0.055)/1.055,2.4)}
    $lb = if($bl -le 0.03928){$bl/12.92}else{[Math]::Pow(($bl+0.055)/1.055,2.4)}
    $lums += 0.2126*$lr+0.7152*$lg+0.0722*$lb
  }
  $hi=[Math]::Max($lums[0],$lums[1]); $lo=[Math]::Min($lums[0],$lums[1])
  "{0} L_inkWash={1:F4} L_card={2:F4} contrast={3:F4}" -f $p.n,$lums[0],$lums[1],(($hi+0.05)/($lo+0.05))
}
```

```powershell
# 色常量定位
Select-String -Path 'apps\desktop\lib\src\theme\theme_tokens.dart' -Pattern 'static const Color (card|inkWash)|_darkCard =' -AllMatches | ForEach-Object { "$($_.LineNumber): $($_.Line.Trim())" }
```

---

## 10. 证据路径与指纹

| 路径 | 字节 | sha16 | mtime |
|---|---|---|---|
| `apps\desktop\lib\src\theme\theme_tokens.dart` | 23,114 | `475e868f4559c8fb` | 2026-11-27 00:21:20 |
| `apps\desktop\test\b14_theme_test.dart` | 14,462 | `1d1af2bc49beb5c5` | 2026-11-27 01:03:00 |
| `docs\relay\stage-1-inventory.md` | 18,540 | `4134be1d61749eb6` | 2026-11-27 01:38:11 |
| `AGENTS.md` | 367,562 | `3905cd3d26e28b9a` | 2026-11-27 01:29:59 |
| `docs\relay.json` | 4,155（回写前） | `011b9f2b02eeb940` | 2026-11-27 01:39:51 |

本文件回写后，`docs\relay.json` 的 `status` = `blocked`、`stages[1].status` = `blocked`、`next_session_id` = `null`。

---

## 11. 裁决与结案（2026-11-27 约 08:40 起，追加）

### 11.1 用户裁决：走 (a)，撤销 3:1

用户回复「按(a)撤掉3:1」⇒ **撤销本环提出的「面-面 ≥ 3:1」这条新增判据**，A2 改以「不等值断言」收口；§8 里的 (b) 路（改 6 个历史调色板常量 + 显式豁免「默认主题逐字节不变」）**未被选择，未执行**。

第 1–10 节保留原文不改，作为「先算后写」这一段的完整审计留痕；本节记录裁决后的落地。

### 11.2 实际交付（stage 2 / A2 已完成）

写集：`apps\desktop\test\b14_theme_test.dart` 唯一一个文件（worker 子会话 `mvs_574bd2fd520247ffbf03512a5227c55a` 落盘，控制器派工并独立复核）。

| 项 | 值（盘上回读） |
|---|---|
| 文件 | `apps\desktop\test\b14_theme_test.dart` |
| 改前 | 14,462 B / sha16 `1d1af2bc49beb5c5` / mtime 2026-11-27 01:03:00 |
| 改后 | **19,173 B / sha16 `88c2cd3a6b5fabd8` / mtime 2026-11-27 08:56:26** |
| 用例数 | 12 → **14**（新增 A2-1 令牌层、A2-2 控件层） |
| 生产文件 | `apps\desktop\lib\src\widgets\goal_blueprint_matrix.dart` **50,052 B / sha16 `0f99c0c569aa3981`**，阳性对照后逐字节还原，`git diff` 为空、mtime 也回设原值 |
| 调色板 | `apps\desktop\lib\src\theme\theme_tokens.dart` **23,114 B / sha16 `475e868f4559c8fb`**，零改动（`git diff` 为空） |

新增守卫（group `B14-A2 活动底色与模块底色分离守卫`）：

- **A2-1 令牌层**：3 档 accent × 明暗两态 = 6 组，逐组断言 `inkWash.toARGB32() != card.toARGB32()`（并一并断言 `!= paper`），`reason` 带 `${accent.name} dark=$dark`。
- **A2-2 控件层**：6 组各自用 `AppTheme.light/dark(DensityProfile.comfortable, accent: accent)` 渲染 `GoalBlueprintMatrix`，断言活动页签 `goal-blueprint-tab-ultimate` **确实刷 `inkWash`**、**不刷 `card`**、**不刷 `paper`**。
- 6 组实测对比度用 `debugPrint` 留档（`A2 inkWash-vs-card accent=… dark=… contrast=…`），**无任何阈值断言**。
  用 `debugPrint` 而非 `print`：`AGENTS.md:53` 家规是「Dart 源 `print(` 计数 = 0」；`flutter_test` 把 `debugPrint` 接到 `debugPrintSynchronously`，输出逐字一致。

### 11.3 控制器亲跑的门禁（不采信 worker 自述）

```powershell
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
Set-Location 'F:\soft\00selfmade\practilog\apps\desktop'
& 'F:\soft\flutter\flutter\bin\flutter.bat' test test\b14_theme_test.dart --reporter compact
# => 00:16 +14: All tests passed!    TEST_EXIT=0
& 'F:\soft\flutter\flutter\bin\flutter.bat' analyze
# => No issues found! (ran in 4.3s)   ANALYZE_EXIT=0
```

测试输出里打印的 6 个数值与本文件 §2 用 PowerShell 独立算出的 6 个值**逐位相同**（1.1569 / 1.1589 / 1.1589 / 1.1042 / 1.1271 / 1.1427）——Dart 侧 `_contrast` 与外部复算互为佐证。

**阳性对照（worker 实测，控制器回读了还原后的文件指纹）**：把 `goal_blueprint_matrix.dart:520` 临时改成 `backgroundColor: active ? tokens.card : tokens.sunken,` ⇒ 转红 2 处（B14-3 的 T3-1 与新的 A2-2，失败文案带 `ink dark=false`）；逐字节还原后 ⇒ `+14: All tests passed!`。**这条退化路径已被守住。**

### 11.4 本环结账

- `docs\relay.json`：`status` 回到 `running`，`stages[1].status` = `done`，`current_stage` = 3，`next_session_id` = `mvs_8da97fb4cf0b4e9d8ed398b176c4de3e`，`sessions[]` 追加本会话与 stage 3 会话。
- 接力锁已交棒：`LOCK_ADOPTED holder=mvs_8da97fb4cf0b4e9d8ed398b176c4de3e prev_holder=mvs_0594cecc9a0844dc96225ad2dfd43e5b stage=3`。
- stage 3 的提示词落盘：`docs\relay\stage-3-prompt.md`（7,024 B）。
- **仍未做**：未改任何产品常量、未重打安装包、未做肉眼验收（D14 仍在 C 类等用户肉眼）、未做 git 写操作。

### 11.5 口径变化留痕（对后续环有效）

`AGENTS.md:616` 的对比度判据**只有**「标签文字对活动底色 ≥ 4.5:1」这一条；本环的「面-面 ≥ 3:1」是 stage 1 新提、用户已撤销的口径。**它从未进入 `AGENTS.md`，也不得被后续环当成既有标准引用。** stage 5 复跑门禁时，desktop 全量预期为 **1041**（基线 1039 + 本环 2 条），必须显式传 `-ExpectDesktopTests 1041`（`task51-gate.ps1` 的 `$ExpectDesktopTests` 默认 -1 会回落历史常量 `$baseline=596`，沿用旧数必假红）。