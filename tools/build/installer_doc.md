# PractiLog NSIS 安装程序说明

替换原 7z SFX 方案（`make_sfx.ps1` 产出的 exe 双击只会解压，不是安装程序）。
本目录新增两个文件：

| 文件 | 作用 |
| --- | --- |
| `installer.nsi` | NSIS 脚本，MUI2 向导 + 卸载器 |
| `make_installer.ps1` | 构建封装：校验载荷、算 `EstimatedSize`、注入宏、调 `makensis.exe`、自检产物 |

---

## 1. 怎么构建

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File tools\build\make_installer.ps1 -Version 1.0.0
```

常用参数：

- `-Version 1.0.0` 写进 `Name` / `DisplayVersion` / `VIProductVersion` / 卸载注册键名。
- `-SkipBuild` 不跑 `flutter build`，直接打包现有 Release 产物（本仓库当前用它，因为 release 已构建好）。
- `-ReleaseDir` / `-OutDir` / `-Makensis` / `-IconPath` 覆盖默认路径。
- `-WhatIf` 只做前置检查并打印将要执行的 `makensis` 命令行，不产出文件。

脚本自己去找 `C:\Program Files (x86)\NSIS\makensis.exe`（NSIS 不在 PATH）。
找不到 makensis、或 Release 目录缺 `practilog.exe` / `flutter_windows.dll` 时**立即失败退出**，不会做出一个空壳安装程序。

产物：`release\PractiLog-Setup-<版本>_<yyyyMMdd-HHmmss>.exe`，
同时把构建报告写到 `.superpowers\installer_build_report.txt`，makensis 全量日志写到 `.superpowers\makensis_out.txt`。

当前实测（2026-11-07，`-Version 1.0.0 -SkipBuild`）：

```
makensis_exit     = 0
payload           = 19 files, 33136610 bytes, 32360 KB
out_file          = release\PractiLog-Setup-1.0.0_20261107-130000.exe
out_bytes         = 10893914
sha256            = b64bb8e82492b510f35adf4c096b137328807c08b5f07299f53f292fc601eb3b
compression       = SOLID lzma, Total size 10893914 / 33636338 (32.3%)
sevenzip_probe    = 7z identifies this as an NSIS installer (not a plain archive)
sevenzip_details  = Type = Nsis; Method = LZMA:23; Solid = +; Headers Size = 30038;
                    Embedded Stub Size = 421376; SubType = NSIS-3 Unicode
makensis log      = 29 行，其中 warning / error 匹配 0 条
```

**本轮交付的安装程序 = `release\PractiLog-Setup-1.0.0_20261107-130000.exe`（10,893,914 字节）。**
同一份载荷还留下两个中间构建 `_125652.exe` 与 `_125925.exe`（字节数与 CRC 完全相同，
差异只是 `.nsi` 里的注释和一个自检行）。沙箱不允许我删除文件，请自行清掉这两个旧的。

---

## 2. 三条判别性证据（新 NSIS vs 旧 SFX）

完整原始输出落在 `.superpowers\installer_evidence.txt`（新旧对照）、
`.superpowers\7z_FINAL_nsis.txt`（最终产物的 7z 全量列表）与
`.superpowers\installer_build_report.txt`（构建自检）。

### 2.1 7z 能直接把两者分类型 —— 最强的一条

```
新 PractiLog-Setup-1.0.0_20261107-130000.exe
    Type = Nsis
    SubType = NSIS-3 Unicode
    Method = LZMA:23   Solid = +
    Embedded Stub Size = 421376
    listed-file-rows = 21        # 含 $PLUGINSDIR\* 与生成的 uninstall.exe

旧 PractiLog-Setup-1.0.0_20261107-110042.exe
    Type = 7z
    Method = LZMA2:25 BCJ2       # 纯压缩档案 + SFX stub，没有安装程序语义
    listed-file-rows = 32
```

旧产物在 7z 眼里只是一个 7z 压缩包，这正是「双击只解压」的根因；新产物被识别为
`NSIS-3 Unicode` 安装包。

### 2.2 PE 结构：两者都是真 PE，但布局不同

```
新：magic=4D-5A  e_lfanew=0x0D8  PE@0x0D8="PE"  DOS stub "This program cannot be run in DOS mode" 存在（0x100 内）
旧：magic=4D-5A  e_lfanew=0x108  PE@0x108="PE"  同样有 DOS stub
```

MZ/PE 不足以区分二者，所以这条只作辅助；区分力在 2.1 与 2.3。

### 2.3 NSIS 签名 + 中文版本资源回读

```
NSIS 头部签名：make_installer.ps1 自检报 nullsoft_signature found at offset 0x66A7C
中文串 'FluxLog' UTF-16LE 命中 4 次，first=0x66850（旧 SFX 命中 0 次）
```

比字节扫描更硬的一条证据是版本资源回读（`FileVersionInfo`）：

```
ProductName     = [知行日志]
FileDescription = [知行日志 安装程序]
FileVersion      = [1.0.0]
CompanyName     = [知行日志]
```

说明中文字面量确实进了 PE 资源表，而不是被编码问题吃掉。

### 2.4 载荷嵌套结构确认保留

新安装程序的 7z 列表里能看到完整相对路径树，证明 `File /r "${PAYLOAD_DIR}\*.*"`
保留了目录结构（Flutter 的 `data\flutter_assets\**` 必须原位存在，否则启动即崩）：

```
practilog.exe  flutter_windows.dll  cnativeapi.dll  dartjni.dll
sqlite3.dll    flutter_local_notifications_windows.dll  native_assets.json
data\app.so    data\icudtl.dat
data\flutter_assets\AssetManifest.bin
data\flutter_assets\FontManifest.json
data\flutter_assets\NOTICES.Z
data\flutter_assets\NativeAssetsManifest.json
data\flutter_assets\assets\icon.png
data\flutter_assets\fonts\MaterialIcons-Regular.otf
data\flutter_assets\packages\cupertino_icons\assets\CupertinoIcons.ttf
data\flutter_assets\packages\material_ui\shaders\ink_sparkle.frag
data\flutter_assets\shaders\ink_sparkle.frag
data\flutter_assets\shaders\stretch_effect.frag
uninstall.exe                       # NSIS 生成，旧 SFX 完全没有这个
```

---

## 3. 编码：为什么 `installer.nsi` 必须 UTF-8 **带 BOM**

三组最小样例实测（`.superpowers\enc_test\`，同一份中文串 `知行日志`）：

| 样例 | 写法 | makensis 退出码 | 产物里 `知行日志` |
| --- | --- | --- | --- |
| testA | UTF-8 **带 BOM**，中文字面量 | 0 | UTF-16LE 命中 @37452；GBK 命中 -1 |
| testB | UTF-8 无 BOM，同样内容 | **1** | `Error in script "testB.nsi" on line 9` |
| testC | 纯 ASCII + `\uXXXX` 转义 | 0 | UTF-16LE/GBK **都命中 -1**，中文静默丢失 |

结论：无 BOM 时 makensis 按系统 ANSI 码页（本机 cp936）解码，第一个中文行就语法错误；
`\uXXXX` 更危险——编译通过但文案消失。所以 `installer.nsi` 固定
**UTF-8 with BOM（`EF BB BF`）+ LF**，且只用短中文串。
当前文件实测：`bom=EF-BB-BF bytes=12071 CR=0 LF=278`。

注意这与本仓库 `tools/*.ps1`「纯 ASCII + UTF-8 no BOM」的约定**故意相反**：
`.ps1` 是给 PowerShell 读的，`.nsi` 是给 makensis 读的，两者编码要求不同。
`make_installer.ps1` 保持纯 ASCII（实测 nonASCII=0，CRLF）。

改动 `.nsi` 后必须复查 BOM 还在不在，用这个写法（第二个参数必须是 string 重载）：

```powershell
$p='F:\soft\00selfmade\fluxlog\tools\build\installer.nsi'
$t=[System.IO.File]::ReadAllText($p,[System.Text.Encoding]::UTF8)   # 读会吃掉 BOM
# ...对 $t 做 .Replace(...)， here-string 用 @'...'@ 保 $ 与反斜杠字面量...
$t=$t -replace "`r`n","`n"
[System.IO.File]::WriteAllText($p,$t,(New-Object System.Text.UTF8Encoding($true)))
$b=[System.IO.File]::ReadAllBytes($p); [System.BitConverter]::ToString($b[0..2])  # 期望 EF-BB-BF
```

坑：`WriteAllText($p, [Text.Encoding]::ASCII.GetBytes($t), $enc)` —— 第二参给成
`byte[]` 时 PowerShell 会把它转成**空格分隔的十进制字节文本**写进文件，文件直接报废。

---

## 4. 关键设计决定

- **注册表统一 `HKLM64` + `SetRegView 64`**。安装程序由 32 位 makensis 产出
  （NSIS 装在 `Program Files (x86)`），默认视图会落到 `WOW6432Node`，控制面板可能读不到。
- **`InstallDirRegKey` 拒绝 `HKLM64` 根**（实测），所以另建一条
  `HKLM\SOFTWARE\PractiLog\InstallDir`（`DIR_COMPAT_KEY`）：`SecMain` 用 `WriteRegStr HKLM32` 写、
  `InstallDirRegKey HKLM "${DIR_COMPAT_KEY}" "InstallDir"` 读。`.onInit` 先把 core 解析结果
  存进 `$R9`，再校验 `practilog.exe` 真的存在才采用，避免注册表残留指向空目录。
- **卸载键只写一份**（不额外往 `WOW6432Node` 复制），否则控制面板出现两条重复条目。
- **不用 `MultiUser.nsh`**：需求固定 HKLM + `RequestExecutionLevel admin`，
  MultiUser 的 per-user 分支只会和 HKLM 逻辑打架。
- **`SetShellVarContext all`**（在 `.onInit` 与 `un.onInit` 内，不能写在脚本顶层——它是运行期指令）：
  开始菜单/桌面取公共目录，卸载对称删除。
- **ACL 用 `icacls` + SID**，非本地化组名：本机 NSIS `Plugins\x86-unicode` 里
  **没有 nsAccess/AccessControl**，只有 `nsExec`。命令
  `icacls "$INSTDIR\userdata" /grant "*S-1-5-32-545:(OI)(CI)M" /t /c /q`，
  返回码非 0 只 `DetailPrint` + 非静默下弹一次警告，**不中止安装**。
- **开始菜单快捷方式放在必选的 `SecMain`**（满足「必选」），`MUI_PAGE_COMPONENTS`
  只让桌面快捷方式和开机自启可选且默认勾选（不用 `Section /o`，`/o` 会默认不勾）。
- **卸载的 userdata 询问在 `Section "Uninstall"` 开头**，不是 `un.onInit`：
  这样在 `MUI_UNPAGE_CONFIRM` 点取消时既不会被问、也不会删数据。静默卸载默认**保留数据**。
- **`taskkill /IM practilog.exe /F`** 在两个 Section 开头各跑一次：Flutter 的 dll 在运行时被锁，
  不结束进程就删不掉、覆盖不了。taskkill 在进程不存在时返回非 0，属正常，不做失败处理。

---

## 5. 已知局限（全部实测或本机取证得出，不是猜的）

1. **完成页「立即运行」是提权运行的。** MUI2 的 `Pages\Finish.nsh` L483 是
   `Exec "$\"${MUI_FINISHPAGE_RUN}$\""`，而本机 `Plugins\x86-unicode` **没有 StdUtils.dll**，
   所以拿不到 `ExecAsOriginalUser`；提权安装程序的 `Exec` 必然继承 elevated token。
   后果：从完成页直接拉起的那个实例是管理员身份（写注册表/计划任务的用户环境略有差异）。
   从桌面/开始菜单快捷方式正常启动不受影响。
   可用 `MUI_FINISHPAGE_RUN_FUNCTION` + `System::Call` 走 `TokenLinkedToken` +
   `CreateProcessAsUser` 自己降权，但在无法实机验证的前提下风险大于收益，**本轮不做**。
2. **`D:` 默认路径不再校验剩余空间。** 需求 1 只要求「存在 D: 盘则默认
   `D:\Program Files\practilog`」。NSIS 3.12 **没有 `DriveSpaceFree` 命令**
   （实测报 `Invalid command: "DriveSpaceFree"`），`FileFunc.nsh` 提供的 `${DriveSpace}`
   宏是另一种形态。为不引入未验证的运行期逻辑，这里删掉空间闸门：盘满会在 `File()` 阶段
   明确报错，不会静默装坏。
3. **`app_icon.ico` 不在 Release 根**，只在
   `apps\desktop\windows\runner\resources\app_icon.ico`。因此图标通过 `/DICON_PATH` 传给
   makensis，**不塞进载荷**；`DisplayIcon` 指 `$INSTDIR\practilog.exe`。
4. **旧 SFX 的残留目录不由本安装程序清理。** 老方案装在
   `%LOCALAPPDATA%\Programs\PractiLog`，新方案装 `Program Files\practilog`（HKLM）。
   升级时要手动删除旧目录（它不在任何卸载键里，控制面板看不到）。
5. **`%APPDATA%` 下的旧数据库不动**，由 Dart 侧负责迁移到 `userdata`。
6. **`OriginalFileName` 回读为空** —— NSIS 不写 `OriginalFilename` 键，无害。
7. **本沙箱无法验证运行期行为**（不执行安装，沙箱也拦 `Program Files` / `%APPDATA%` 写）。
   `icacls` 返回码分支、`taskkill` 实际效果、`HKLM64` 键落位、快捷方式 WorkingDirectory、
   公共开始菜单/桌面可见性，目前**只有静态与编译级证据**。见第 6 节清单。

---

## 6. 下一轮真机验证清单

装机实测请按顺序做，每条都能判定通过/失败：

1. 双击 `release\PractiLog-Setup-1.0.0_*.exe` → 出现中文 MUI2 向导
   （欢迎 → 选择组件 → 选择安装位置 → 安装 → 完成），**不是**解压窗口。
2. 安装位置默认值 = `D:\Program Files\practilog`（本机 D: 存在）。
3. 完成页勾「立即运行知行日志」→ 应用能起（注意它是提权实例，见局限 1）。
4. 控制面板「程序和功能」出现**唯一一条** `知行日志`，`发布者`/`大小` 正常
   （`EstimatedSize = 32360 KB`）。
5. 目录结构：`practilog.exe` + 5 个 dll + `native_assets.json` + `uninstall.exe`，
   `data\flutter_assets\**` 层级完整；`userdata\` 已创建。
6. ACL 落地：`icacls "D:\Program Files\practilog\userdata"` 里能看到
   `S-1-5-32-545`（Users）带 `(OI)(CI)M`。
7. **非管理员账户**登录，启动 `practilog.exe`，写一条日志/工作记录，确认落在
   安装目录 `userdata`（不是退回 `%APPDATA%`）。
8. 快捷方式：`%PROGRAMDATA%\Microsoft\Windows\Start Menu\Programs\知行日志\`
   两个 lnk，「知行日志」的起始位置 = `$INSTDIR`；桌面一个 lnk（勾选时）。
9. 开机自启：勾选后 `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run\PractiLog`
   存在且值为安装目录下的 exe；注销重登验证真的自启。
10. 重复升级：再跑一次安装包，确认 64 位视图下复用原安装目录、没有产生第二条卸载项。
11. 卸载（保留数据）：控制面板卸载 → 询问框选「否」→ 程序文件与快捷方式、注册项都没了，
    `userdata` 与空目录壳**故意留在磁盘**。
12. 卸载（删除数据）：再装一次并写数据 → 卸载选「是」→ `userdata` 整体消失。
13. 静默安装/卸载：`PractiLog-Setup-... /S` 与 `uninstall.exe /S` 全程无框，
    静默卸载默认保留数据。
14. 32 位系统闸门：`${RunningX64}` 不成立时弹框并 `Abort`（有条件再验）。
15. 旧 SFX 残留：确认 `%LOCALAPPDATA%\Programs\PractiLog` 需要手动清理，
    新安装程序不会去碰它。

---

## 7. 需求 1-14 → 脚本落实位置

| # | 需求 | 落实位置（`installer.nsi`） |
| --- | --- | --- |
| 1 | D: 存在则默认 `D:\Program Files\practilog` | `Function .onInit` 第 2/3 段 `${If} ${FileExists} "D:\*.*"`；`!define APP_DIR`；`InstallDir`；`!insertmacro MUI_PAGE_DIRECTORY` |
| 2 | 复用上次安装目录且要校验真的存在 | `.onInit` 第 1 段 `ReadRegStr $R0 HKLM64 "${UNINST_KEY}" "InstallLocation"` + `${FileExists} "$R0\${APP_EXE}"`；第 1b 段用 `$R9` 接 core 解析值再校验 |
| 3 | 注册表双保险（`InstallDirRegKey` 不认 HKLM64） | `!define DIR_COMPAT_KEY` + `InstallDirRegKey HKLM "${DIR_COMPAT_KEY}" "InstallDir"`；`SecMain` 里 `WriteRegStr HKLM32`；卸载里 `DeleteRegKey HKLM32` |
| 4 | 控制面板一条完整卸载项 | `Section "知行日志程序文件" SecMain` 的 `WriteRegStr/WriteRegDWORD HKLM64 "${UNINST_KEY}"`（DisplayName / UninstallDisplayName / DisplayVersion / Publisher / DisplayIcon / InstallLocation / EstimatedSize / NoModify / NoRepair / UninstallString / QuietUninstallString）+ `WriteUninstaller` |
| 5 | 开始菜单（必选）+ 桌面（可选），起始位置正确 | `SecMain` 的 `CreateDirectory "$SMPROGRAMS\${SM_FOLDER}"` + 两条 `CreateShortCut`（第 8 参 `"$INSTDIR"` 作 WorkingDirectory）；`Section "创建桌面快捷方式" SecDesktop`；`!insertmacro MUI_PAGE_COMPONENTS` + `MUI_FUNCTION_DESCRIPTION_BEGIN/END` |
| 6 | 开机自启（可开关） | `Section "开机自动启动" SecAutostart` 写 `HKLM64 "${RUN_KEY}" "${APP_NAME}"`；卸载 `DeleteRegValue HKLM64 "${RUN_KEY}" "${APP_NAME}"` |
| 7 | 完成页可立即启动 | `!define MUI_FINISHPAGE_RUN "$INSTDIR\${APP_EXE}"` + `MUI_FINISHPAGE_RUN_TEXT`（提权局限见 §5.1） |
| 8 | userdata 落在安装目录且普通用户可写 | `SecMain` 的 `CreateDirectory "$INSTDIR\${APP_DATA_DIR}"` + `nsExec::ExecToLog 'icacls ... /grant "${USERS_SID}:(OI)(CI)M" /t /c /q'` + `${If} $R0 != "0"` 警告分支；`!define USERS_SID "*S-1-5-32-545"` |
| 9 | 卸载时询问是否删数据 | `Section "Uninstall"` 开头 `MessageBox MB_YESNO ... IDYes PL_ask_yes` 设 `$DelUserData`，`${If} $DelUserData == "1"` 才 `RMDir /r "$INSTDIR\${APP_DATA_DIR}"`；文案另见 `!define MUI_UNCONFIRMPAGE_TEXT_TOP` |
| 10 | 仅 64 位 | `!include x64.nsh` + `.onInit` 首段 `${IfNot} ${RunningX64}` → MessageBox + `Abort` |
| 11 | Unicode / LZMA / 管理员权限 / 名称 | `Unicode true`、`RequestExecutionLevel admin`、`SetCompressor /SOLID lzma`、`Name "${APP_CN}" "${APP_CN} ${VERSION}"`、`OutFile "${OUTFILE}"` |
| 12 | 文件属性带版本与中文产品信息 | `VIProductVersion "${VERSION}.0"` + 6 条 `VIAddVersionKey`（含补的 `FileVersion`，用于消掉 warning 9100） |
| 13 | 安装/卸载前先结束运行中的进程 | `SecMain` 与 `Section "Uninstall"` 各自开头 `nsExec::ExecToLog 'taskkill /IM "${APP_EXE}" /F'` + `Pop $R0` + `Sleep 1200/1000` |
| 14 | 全静默可用（`/S` 不卡框） | 所有交互框都用 `${IfNot} ${Silent}` 包裹；卸载数据问题在 `${If} ${Silent}` 分支直接取「保留」 |
