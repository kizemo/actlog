# B65 patcher for tools\build\installer.nsi and tools\build\make_sfx.ps1.
#
# Contract: every op is an exact-string replacement with a count assertion.
# All ops are applied in memory first; if ANY anchor does not match, the whole
# patch is aborted and every failure is reported at once (no partial write).
# ASCII-only source, LF, no BOM.  Run: python -B tools\build\b65_build_patch.py
import os
import sys

ROOT = r'F:\soft\00selfmade\fluxlog'
NSI = os.path.join(ROOT, 'tools', 'build', 'installer.nsi')
SFX = os.path.join(ROOT, 'tools', 'build', 'make_sfx.ps1')

CN = '\u77e5\u884c\u65e5\u5fd7'   # legacy Chinese brand
UN = '\u5378\u8f7d'                      # "uninstall" (Chinese)

# ---------------------------------------------------------------- NSI ops ---
# count semantics: int -> must appear exactly that many times.
#                  None -> replace every occurrence (no count assertion).
NSI_OPS = [
    # --- header / comments -------------------------------------------------
    ('; actlog (' + CN + ') - NSIS installer script',
     '; FluxLog - NSIS installer script', 1),
    ('; RENAME (Task 33, 2026-11-11): the product was renamed PractiLog -> actlog.\n'
     ';   APP_NAME / APP_BRAND / APP_DIR / APP_EXE / SM_FOLDER / DIR_COMPAT_KEY /\n'
     ';   UNINST_KEY / the Run value name all carry the new name now.  The Chinese\n'
     ';   display name ' + CN + ' is kept (the user only asked to replace the English\n'
     ';   name), except for the Start Menu / Desktop shortcuts, which show "actlog".',
     '; RENAME (Task 33, 2026-11-11 + B65, 2026-12-08): the product was renamed\n'
     ';   PractiLog -> FluxLog (renamed twice; the intermediate name is not used).\n'
     ';   APP_NAME / APP_BRAND / APP_DIR / APP_EXE / SM_FOLDER / DIR_COMPAT_KEY /\n'
     ';   UNINST_KEY / the Run value name all carry the new name now.  The display\n'
     ';   name is FluxLog in every language (there is no separate Chinese name).', 1),
    ('; LEGACY UPGRADE PATH (Task 33 + Task 34 Part C): the user\'s database lives in\n'
     ';   <install dir>\\userdata, so installing into a fresh directory would silently\n'
     ';   start with an empty ledger.  .onInit therefore looks the old install dir up\n'
     ';   (previous install -> versionless pointer -> legacy registry pointer ->\n'
     ';   legacy uninstall entry -> the two well-known legacy paths) and then\n'
     ';   MIGRATES that folder to the new folder name `actlog`:\n'
     ';     * <parent>\\actlog missing  -> Rename the whole folder (every byte,\n'
     ';       userdata included, stays in place).  This is the normal upgrade.\n'
     ';     * <parent>\\actlog present  -> copy the PROGRAM FILES only (userdata is\n'
     ';       excluded); the old folder and its userdata are left untouched.\n'
     ';     * both fail (db locked by a running actlog.exe) -> stay in the old\n'
     ';       folder, print + log ACTLOG_MIGRATE=RENAME_FAIL, never silently.',
     '; LEGACY UPGRADE PATH (Task 33 + Task 34 Part C, extended by B65): the user\'s\n'
     ';   database lives in <install dir>\\userdata, so installing into a fresh\n'
     ';   directory would silently start with an empty ledger.  .onInit therefore\n'
     ';   looks the old install dir up (previous install -> versionless pointer ->\n'
     ';   legacy registry pointer -> legacy uninstall entry -> the well-known legacy\n'
     ';   paths) and then MIGRATES that folder to the new folder name `fluxlog`:\n'
     ';     * <parent>\\fluxlog missing  -> Rename the whole folder (every byte,\n'
     ';       userdata included, stays in place).  This is the normal upgrade.\n'
     ';     * <parent>\\fluxlog present  -> copy the PROGRAM FILES only (userdata is\n'
     ';       excluded); the old folder and its userdata are left untouched.\n'
     ';     * both fail (db locked by a running exe) -> stay in the old folder,\n'
     ';       print + log ACTLOG_MIGRATE=RENAME_FAIL, never silently.', 1),
    ('!include FileFunc.nsh   ; ${GetParent} - used to derive <parent>\\actlog',
     '!include FileFunc.nsh   ; ${GetParent} - used to derive <parent>\\fluxlog', 1),
    ('!define OUTFILE "actlog-setup.exe"', '!define OUTFILE "fluxlog-setup.exe"', 1),
    ('; D:\\Program Files\\actlog". NSIS 3.12 has no DriveSpaceFree command, so there',
     '; D:\\Program Files\\fluxlog". NSIS 3.12 has no DriveSpaceFree command, so there', 1),
    ('; actlog.exe really exists.', '; fluxlog.exe really exists.', 1),
    ('; Flutter dlls are locked while actlog.exe runs -> kill it first.',
     '; Flutter dlls are locked while fluxlog.exe runs -> kill it first.', 1),
    (";   1. reuse a previous install's InstallLocation, but only if actlog.exe",
     ";   1. reuse a previous install's InstallLocation, but only if fluxlog.exe", 1),
    (';   1c. otherwise reuse a LEGACY PractiLog install dir (any of the 4 probes;\n'
     ';      the folder counts as a hit when it holds actlog.exe OR practilog.exe);\n'
     ';   1d. the folder found in 1..1c is MIGRATED to the new folder name `actlog`\n'
     ';      (rename when the target does not exist, program-file copy otherwise);\n'
     ';   2. otherwise default to D:\\Program Files\\actlog when D: exists;\n'
     ';   3. otherwise $PROGRAMFILES64\\actlog.',
     ';   1c. otherwise reuse a LEGACY install dir: tier 2 (the release this one\n'
     ';      replaces) is probed first, then tier 3 (PractiLog);\n'
     ';   1d. the folder found in 1..1c is MIGRATED to the new folder name `fluxlog`\n'
     ';      (rename when the target does not exist, program-file copy otherwise);\n'
     ';   2. otherwise default to D:\\Program Files\\fluxlog when D: exists;\n'
     ';   3. otherwise $PROGRAMFILES64\\fluxlog.', 1),
    ('  ; What the hit is used FOR changed: the folder is no longer installed into\n'
     '  ; as-is, it is migrated to <parent>\\actlog in 1d.\n'
     '  ; A folder counts as the old install when it holds actlog.exe OR\n'
     '  ; practilog.exe: a machine that already went through the Task 33 rename has\n'
     '  ; actlog.exe inside the still-named practilog folder, while a stale registry\n'
     '  ; pointer at a folder with no exe at all must be ignored.',
     '  ; What the hit is used FOR changed: the folder is no longer installed into\n'
     '  ;   as-is, it is migrated to <parent>\\fluxlog in 1d.\n'
     '  ; A folder counts as the old install when it holds practilog.exe (the tier-1\n'
     '  ;   exe) or fluxlog.exe (an in-place upgrade of that folder): a machine that\n'
     '  ;   already went through a rename keeps the old folder name, while a stale\n'
     '  ;   registry pointer at a folder with no exe at all must be ignored.\n'
     '  ; Tier 2 (the release this one replaces) is probed FIRST, in block 1c2\n'
     '  ;   below, because it is the newer of the two legacy generations.', 1),
    ('; --- 1d. migrate that folder to the `actlog` folder name ------------------',
     '; --- 1d. migrate that folder to the `fluxlog` folder name ------------------', 1),
    ('; into a fresh actlog folder next to a stale practilog folder would start',
     '; into a fresh fluxlog folder next to a stale legacy folder would start', 1),
    ('; already <...>\\actlog (plain version bump of an actlog install)',
     '; already <...>\\fluxlog (plain version bump of a fluxlog install)', 1),
    ('; Almost always actlog.exe still running',
     '; Almost always fluxlog.exe (or a legacy exe) still running', 1),
    ('; 1 = the folder found in .onInit is a legacy PractiLog folder: this install',
     '; 1 = the folder found in .onInit is a legacy folder (tier 2 or PractiLog):', 1),
    (';     migrated it to <parent>\\actlog, so the stale legacy pointers are removed.',
     ';     migrated it to <parent>\\fluxlog, so the stale legacy pointers are removed.', 1),
    (';   2. ALWAYS: one appended line in $APPDATA\\actlog\\setup.log, so the outcome',
     ';   2. ALWAYS: one appended line in $APPDATA\\fluxlog\\setup.log, so the outcome', 1),
    (';      %ProgramData%\\actlog\\setup.log; under the per-user context it would be',
     ';      %ProgramData%\\fluxlog\\setup.log; under the per-user context it would be', 1),
    (";      the installing user's %APPDATA%\\actlog\\setup.log.  Both are writable by",
     ";      the installing user's %APPDATA%\\fluxlog\\setup.log.  Both are writable by", 1),
    # --- identity macros ----------------------------------------------------
    ('!define APP_NAME      "actlog"             ; ascii, used for registry value names',
     '!define APP_NAME      "fluxlog"            ; ascii, used for registry value names', 1),
    ('!define APP_BRAND     "actlog"             ; shortcut file name / Start Menu folder',
     '!define APP_BRAND     "fluxlog"            ; shortcut file name / Start Menu folder', 1),
    ('!define APP_DIR       "actlog"             ; default folder leaf name',
     '!define APP_DIR       "fluxlog"            ; default folder leaf name', 1),
    ('!define APP_EXE       "actlog.exe"',
     '!define APP_EXE       "fluxlog.exe"', 1),
    ('!define SM_FOLDER     "actlog"',
     '!define SM_FOLDER     "fluxlog"', 1),
    ('!define APP_CN        "' + CN + '"     ; display name (Chinese product name, kept)',
     '!define APP_CN        "FluxLog"     ; display name (product brand)', 1),
    ('!define PUBLISHER     "' + CN + '"',
     '!define PUBLISHER     "FluxLog"', 1),
    # --- visible Chinese text ----------------------------------------------
    ('DirText "' + CN + '\u5c06\u5b89\u88c5\u5230\u4ee5\u4e0b\u6587\u4ef6\u5939\u3002',
     'DirText "FluxLog \u5c06\u5b89\u88c5\u5230\u4ee5\u4e0b\u6587\u4ef6\u5939\u3002', 1),
    ('\u5373\u5c06\u5378\u8f7d' + CN + '\u3002',
     '\u5373\u5c06\u5378\u8f7d FluxLog\u3002', 1),
    ('\u7acb\u5373\u8fd0\u884c' + CN + '"',
     '\u7acb\u5373\u8fd0\u884c FluxLog"', 1),
    ('Section "' + CN + '\u7a0b\u5e8f\u6587\u4ef6" SecMain',
     'Section "FluxLog \u7a0b\u5e8f\u6587\u4ef6" SecMain', 1),
    ('\u5728\u516c\u5171\u684c\u9762\u521b\u5efa\u300cactlog\u300d\u5feb\u6377\u65b9\u5f0f\u3002',
     '\u5728\u516c\u5171\u684c\u9762\u521b\u5efa\u300cFluxLog\u300d\u5feb\u6377\u65b9\u5f0f\u3002', 1),
    ('"' + CN + '\u53ea\u80fd\u5b89\u88c5\u5728 64 \u4f4d Windows \u4e0a\u3002',
     '"FluxLog \u53ea\u80fd\u5b89\u88c5\u5728 64 \u4f4d Windows \u4e0a\u3002', 1),
    ('\u6700\u5e38\u89c1\u7684\u539f\u56e0\u662f' + CN + '\u4ecd\u5728\u8fd0\u884c\u3001',
     '\u6700\u5e38\u89c1\u7684\u539f\u56e0\u662f FluxLog \u4ecd\u5728\u8fd0\u884c\u3001', 1),
    ('\u8bf7\u9000\u51fa' + CN + '\u540e\u91cd\u65b0\u8fd0\u884c\u5b89\u88c5\u7a0b\u5e8f\uff0c'
     '\u5b89\u88c5\u76ee\u5f55\u5c31\u4f1a\u6539\u540d\u4e3a actlog\u3002',
     '\u8bf7\u9000\u51fa FluxLog \u540e\u91cd\u65b0\u8fd0\u884c\u5b89\u88c5\u7a0b\u5e8f\uff0c'
     '\u5b89\u88c5\u76ee\u5f55\u5c31\u4f1a\u6539\u540d\u4e3a fluxlog\u3002', 1),
    ('\u7ed3\u675f\u6b63\u5728\u8fd0\u884c\u7684' + CN + '\u8fdb\u7a0b\uff08\u82e5\u5b58\u5728\uff09\u2026',
     '\u7ed3\u675f\u6b63\u5728\u8fd0\u884c\u7684 FluxLog \u8fdb\u7a0b\uff08\u82e5\u5b58\u5728\uff09\u2026', 2),
    ('\u65e5\u5fd7\u6570\u636e\uff08userdata\uff09\u548c\u7a0b\u5e8f\u88ab\u62c6\u6563\uff0c\u672c\u6b21\u5b89\u88c5\u5c31\u5730\u7559\u5728 $LegacyDir\u3002',
     '\u65e5\u5fd7\u6570\u636e\uff08userdata\uff09\u548c\u7a0b\u5e8f\u88ab\u62c6\u6563\uff0c\u672c\u6b21\u5b89\u88c5\u5c31\u5730\u7559\u5728 $LegacyDir\u3002', 1),
    ('\u65e0\u6cd5\u7ed9 Users \u7ec4\u6388\u4e88 $INSTDIR\\${APP_DATA_DIR} \u7684\u4fee\u6539\u6743\u9650'
     '\uff08icacls \u8fd4\u56de\u7801 $R0\uff09\u3002$\\n$\\n\u5b89\u88c5\u4ecd\u7136\u4f1a\u7ee7\u7eed\uff0c'
     '\u4f46\u6ca1\u6709\u7ba1\u7406\u5458\u6743\u9650\u7684\u8d26\u6237\u53ef\u80fd\u65e0\u6cd5\u5199\u5165\u65e5\u5fd7\u6570\u636e\uff1b'
     + CN + '\u5728\u8fd9\u79cd\u60c5\u51b5\u4e0b\u4f1a\u9000\u56de\u4f7f\u7528\u81ea\u5df1\u7684\u7528\u6237\u6570\u636e\u76ee\u5f55\u3002',
     '\u65e0\u6cd5\u7ed9 Users \u7ec4\u6388\u4e88 $INSTDIR\\${APP_DATA_DIR} \u7684\u4fee\u6539\u6743\u9650'
     '\uff08icacls \u8fd4\u56de\u7801 $R0\uff09\u3002$\\n$\\n\u5b89\u88c5\u4ecd\u7136\u4f1a\u7ee7\u7eed\uff0c'
     '\u4f46\u6ca1\u6709\u7ba1\u7406\u5458\u6743\u9650\u7684\u8d26\u6237\u53ef\u80fd\u65e0\u6cd5\u5199\u5165\u65e5\u5fd7\u6570\u636e\uff1b'
     'FluxLog \u5728\u8fd9\u79cd\u60c5\u51b5\u4e0b\u4f1a\u9000\u56de\u4f7f\u7528\u81ea\u5df1\u7684\u7528\u6237\u6570\u636e\u76ee\u5f55\u3002', 1),
    ('\u767b\u5f55 Windows \u540e\u81ea\u52a8\u542f\u52a8' + CN + '\uff08HKLM \u7684 Run \u952e\uff09\u3002',
     '\u767b\u5f55 Windows \u540e\u81ea\u52a8\u542f\u52a8 FluxLog\uff08HKLM \u7684 Run \u952e\uff09\u3002', 1),
    # --- legacy macro blocks ------------------------------------------------
    ('!define LEGACY_APP_NAME        "PractiLog"\n'
     '!define LEGACY_APP_DIR         "practilog"\n'
     '!define LEGACY_APP_EXE         "practilog.exe"\n'
     '!define LEGACY_DIR_COMPAT_KEY  "SOFTWARE\\${LEGACY_APP_NAME}"\n'
     '!define LEGACY_SM_FOLDER       "' + CN + '"',
     '!define LEGACY_APP_NAME        "PractiLog"\n'
     '!define LEGACY_APP_DIR         "practilog"\n'
     '!define LEGACY_APP_EXE         "practilog.exe"\n'
     '!define LEGACY_DIR_COMPAT_KEY  "SOFTWARE\\${LEGACY_APP_NAME}"\n'
     '!define LEGACY_SM_FOLDER       "' + CN + '"\n'
     '!define LEGACY_APP_CN          "' + CN + '"\n'
     '\n'
     '; --- tier 2: the release this one replaces -------------------------------\n'
     '; Same contract as the tier above: READ to find the old install dir, WRITE to\n'
     '; nothing; the legacy pointers are only DELETED (see SecMain) when this install\n'
     '; really takes the old install dir over.\n'
     '!define LEGACY2_APP_NAME       "actlog"\n'
     '!define LEGACY2_APP_DIR        "actlog"\n'
     '!define LEGACY2_APP_EXE        "actlog.exe"\n'
     '!define LEGACY2_DIR_COMPAT_KEY "SOFTWARE\\${LEGACY2_APP_NAME}"\n'
     '!define LEGACY2_SM_FOLDER      "actlog"', 1),
    ('!define LEGACY_UNINST_KEY "${UNINST_PARENT}\\${LEGACY_APP_NAME}_${VERSION}"',
     '!define LEGACY_UNINST_KEY "${UNINST_PARENT}\\${LEGACY_APP_NAME}_${VERSION}"\n'
     '!define LEGACY2_UNINST_KEY "${UNINST_PARENT}\\${LEGACY2_APP_NAME}_${VERSION}"', 1),
    # --- trace macro identifiers (internal names, no external contract) ------
    ('!define ACTLOG_TRACE_DIR  "$APPDATA\\${APP_NAME}"',
     '!define FLUXLOG_TRACE_DIR  "$APPDATA\\${APP_NAME}"', 1),
    ('!define ACTLOG_TRACE_FILE "${ACTLOG_TRACE_DIR}\\setup.log"',
     '!define FLUXLOG_TRACE_FILE "${FLUXLOG_TRACE_DIR}\\setup.log"', 1),
    ('!macro ActLogTrace TEXT', '!macro FluxLogTrace TEXT', 1),
    ('!define ActLogTrace "!insertmacro ActLogTrace"',
     '!define FluxLogTrace "!insertmacro FluxLogTrace"', 1),
    ('${ActLogTrace} ', '${FluxLogTrace} ', 6),
    ('  CreateDirectory "${ACTLOG_TRACE_DIR}"',
     '  CreateDirectory "${FLUXLOG_TRACE_DIR}"', 1),
    ('  FileOpen $R8 "${ACTLOG_TRACE_FILE}" a',
     '  FileOpen $R8 "${FLUXLOG_TRACE_FILE}" a', 1),
    # --- detection: tier 2 block inserted before the PractiLog block --------
    ('  ; --- 1c. LEGACY PractiLog install ----------------------------------------',
     '  ; --- 1c2. LEGACY tier-2 install (the release this one replaces) --------\n'
     '  ; Probed BEFORE the PractiLog tier: it is the newer of the two legacy\n'
     '  ; generations, so a machine that has that release must be upgraded from\n'
     '  ; THERE (its userdata is the live ledger), not from an even older folder.\n'
     '  ; A folder counts as the old install when it holds the legacy exe or\n'
     '  ; fluxlog.exe (an in-place upgrade of the legacy folder).\n'
     '  ${If} $LegacyDir == ""\n'
     '    ReadRegStr $R1 HKLM32 "${LEGACY2_DIR_COMPAT_KEY}" "InstallDir"\n'
     '    ${If} $R1 != ""\n'
     '      ${If} ${FileExists} "$R1\\${APP_EXE}"\n'
     '        StrCpy $LegacyDir "$R1"\n'
     '      ${Else}\n'
     '        ${If} ${FileExists} "$R1\\${LEGACY2_APP_EXE}"\n'
     '          StrCpy $LegacyDir "$R1"\n'
     '        ${EndIf}\n'
     '      ${EndIf}\n'
     '    ${EndIf}\n'
     '  ${EndIf}\n'
     '  ${If} $LegacyDir == ""\n'
     '    ReadRegStr $R1 HKLM64 "${LEGACY2_UNINST_KEY}" "InstallLocation"\n'
     '    ${If} $R1 != ""\n'
     '      ${If} ${FileExists} "$R1\\${APP_EXE}"\n'
     '        StrCpy $LegacyDir "$R1"\n'
     '      ${Else}\n'
     '        ${If} ${FileExists} "$R1\\${LEGACY2_APP_EXE}"\n'
     '          StrCpy $LegacyDir "$R1"\n'
     '        ${EndIf}\n'
     '      ${EndIf}\n'
     '    ${EndIf}\n'
     '  ${EndIf}\n'
     '  ${If} $LegacyDir == ""\n'
     '    ${If} ${FileExists} "$PROGRAMFILES64\\${LEGACY2_APP_DIR}\\${APP_EXE}"\n'
     '      StrCpy $LegacyDir "$PROGRAMFILES64\\${LEGACY2_APP_DIR}"\n'
     '    ${Else}\n'
     '      ${If} ${FileExists} "$PROGRAMFILES64\\${LEGACY2_APP_DIR}\\${LEGACY2_APP_EXE}"\n'
     '        StrCpy $LegacyDir "$PROGRAMFILES64\\${LEGACY2_APP_DIR}"\n'
     '      ${EndIf}\n'
     '    ${EndIf}\n'
     '  ${EndIf}\n'
     '  ${If} $LegacyDir == ""\n'
     '    ${If} ${FileExists} "D:\\Program Files\\${LEGACY2_APP_DIR}\\${APP_EXE}"\n'
     '      StrCpy $LegacyDir "D:\\Program Files\\${LEGACY2_APP_DIR}"\n'
     '    ${Else}\n'
     '      ${If} ${FileExists} "D:\\Program Files\\${LEGACY2_APP_DIR}\\${LEGACY2_APP_EXE}"\n'
     '        StrCpy $LegacyDir "D:\\Program Files\\${LEGACY2_APP_DIR}"\n'
     '      ${EndIf}\n'
     '    ${EndIf}\n'
     '  ${EndIf}\n'
     '\n'
     '  ; --- 1c. LEGACY PractiLog install ----------------------------------------', 1),
    # --- migration body ------------------------------------------------------
    ('    StrCpy $R2 "$LegacyDir" 6 -6', '    StrCpy $R2 "$LegacyDir" 7 -7', 1),
    ('/XF "${LEGACY_APP_EXE}" /R:1', '/XF "${LEGACY_APP_EXE}" "${LEGACY2_APP_EXE}" /R:1', 1),
    # --- SecMain: kill both legacy exes --------------------------------------
    ("  nsExec::ExecToLog 'taskkill /IM \"${LEGACY_APP_EXE}\" /F'\n"
     '  Pop $R0\n'
     '  Sleep 600',
     "  nsExec::ExecToLog 'taskkill /IM \"${LEGACY_APP_EXE}\" /F'\n"
     '  Pop $R0\n'
     '  Sleep 600\n'
     "  nsExec::ExecToLog 'taskkill /IM \"${LEGACY2_APP_EXE}\" /F'\n"
     '  Pop $R0\n'
     '  Sleep 600', 1),
    ("  nsExec::ExecToLog 'taskkill /IM \"${LEGACY_APP_EXE}\" /F'\n"
     '  Pop $R0\n'
     '  Sleep 400',
     "  nsExec::ExecToLog 'taskkill /IM \"${LEGACY_APP_EXE}\" /F'\n"
     '  Pop $R0\n'
     '  Sleep 400\n'
     "  nsExec::ExecToLog 'taskkill /IM \"${LEGACY2_APP_EXE}\" /F'\n"
     '  Pop $R0\n'
     '  Sleep 400', 1),
    ('  Delete "$INSTDIR\\${LEGACY_APP_EXE}"\n'
     '\n'
     '  ; Data lives inside the install dir',
     '  Delete "$INSTDIR\\${LEGACY_APP_EXE}"\n'
     '  Delete "$INSTDIR\\${LEGACY2_APP_EXE}"\n'
     '\n'
     '  ; Data lives inside the install dir', 1),
    ('  Delete "$INSTDIR\\${LEGACY_APP_EXE}"\n'
     '  Delete "$INSTDIR\\*.dll"',
     '  Delete "$INSTDIR\\${LEGACY_APP_EXE}"\n'
     '  Delete "$INSTDIR\\${LEGACY2_APP_EXE}"\n'
     '  Delete "$INSTDIR\\*.dll"', 1),
    # --- legacy cleanup: the Chinese-named shortcuts are the LEGACY ones ------
    ('    Delete "$SMPROGRAMS\\${LEGACY_SM_FOLDER}\\${APP_CN}.lnk"\n'
     '    Delete "$SMPROGRAMS\\${LEGACY_SM_FOLDER}\\' + UN + CN + '.lnk"\n'
     '    RMDir  "$SMPROGRAMS\\${LEGACY_SM_FOLDER}"\n'
     '    Delete "$DESKTOP\\${APP_CN}.lnk"',
     '    Delete "$SMPROGRAMS\\${LEGACY_SM_FOLDER}\\${LEGACY_APP_CN}.lnk"\n'
     '    Delete "$SMPROGRAMS\\${LEGACY_SM_FOLDER}\\' + UN + '${LEGACY_APP_CN}.lnk"\n'
     '    RMDir  "$SMPROGRAMS\\${LEGACY_SM_FOLDER}"\n'
     '    Delete "$DESKTOP\\${LEGACY_APP_CN}.lnk"\n'
     '    ; tier 2 (previous release) leftovers\n'
     '    Delete "$SMPROGRAMS\\${LEGACY2_SM_FOLDER}\\${LEGACY2_APP_NAME}.lnk"\n'
     '    Delete "$DESKTOP\\${LEGACY2_APP_NAME}.lnk"\n'
     '    RMDir  "$SMPROGRAMS\\${LEGACY2_SM_FOLDER}"', 1),
    ('  Delete "$SMPROGRAMS\\${LEGACY_SM_FOLDER}\\${APP_CN}.lnk"\n'
     '  Delete "$SMPROGRAMS\\${LEGACY_SM_FOLDER}\\' + UN + CN + '.lnk"\n'
     '  RMDir  "$SMPROGRAMS\\${LEGACY_SM_FOLDER}"\n'
     '  Delete "$DESKTOP\\${APP_CN}.lnk"',
     '  Delete "$SMPROGRAMS\\${LEGACY_SM_FOLDER}\\${LEGACY_APP_CN}.lnk"\n'
     '  Delete "$SMPROGRAMS\\${LEGACY_SM_FOLDER}\\' + UN + '${LEGACY_APP_CN}.lnk"\n'
     '  RMDir  "$SMPROGRAMS\\${LEGACY_SM_FOLDER}"\n'
     '  Delete "$DESKTOP\\${LEGACY_APP_CN}.lnk"', 1),
    # --- legacy cleanup: tier 2 registry pointers ----------------------------
    ('    DeleteRegKey HKLM32 "${LEGACY_DIR_COMPAT_KEY}"\n'
     '    ; old uninstall entries of ANY version',
     '    DeleteRegKey HKLM32 "${LEGACY_DIR_COMPAT_KEY}"\n'
     '    DeleteRegKey HKLM32 "${LEGACY2_DIR_COMPAT_KEY}"\n'
     '    ; old uninstall entries of ANY version', 1),
    ('    Goto EnumRegKeyLoop\n'
     '    EnumRegKeyDone:\n'
     '  ${EndIf}',
     '    Goto EnumRegKeyLoop\n'
     '    EnumRegKeyDone:\n'
     '  ${EndIf}\n'
     '  ; tier 2: the previous release\'s uninstall entries (any version)\n'
     '  ${If} $LegacyInstall == "1"\n'
     '    StrCpy $R7 0\n'
     '    EnumRegKeyLoop2:\n'
     '    EnumRegKey $R2 HKLM64 "${UNINST_PARENT}" $R7\n'
     '    ${If} $R2 == ""\n'
     '      Goto EnumRegKeyDone2\n'
     '    ${EndIf}\n'
     '    IntOp $R7 $R7 + 1\n'
     '    StrCpy $R3 $R2 6\n'
     '    ${If} $R3 == "${LEGACY2_APP_NAME}"\n'
     '      DeleteRegKey HKLM64 "${UNINST_PARENT}\\$R2"\n'
     '      StrCpy $R7 0\n'
     '    ${EndIf}\n'
     '    Goto EnumRegKeyLoop2\n'
     '    EnumRegKeyDone2:\n'
     '  ${EndIf}', 1),
    # --- uninstaller: registry + shortcuts -----------------------------------
    ('    DeleteRegValue HKLM64 "${RUN_KEY}" "${LEGACY_APP_NAME}"',
     '    DeleteRegValue HKLM64 "${RUN_KEY}" "${LEGACY_APP_NAME}"\n'
     '    DeleteRegValue HKLM64 "${RUN_KEY}" "${LEGACY2_APP_NAME}"', 1),
    ('  DeleteRegValue HKLM64 "${RUN_KEY}" "${APP_NAME}"\n'
     '  DeleteRegValue HKLM64 "${RUN_KEY}" "${LEGACY_APP_NAME}"',
     '  DeleteRegValue HKLM64 "${RUN_KEY}" "${APP_NAME}"\n'
     '  DeleteRegValue HKLM64 "${RUN_KEY}" "${LEGACY_APP_NAME}"\n'
     '  DeleteRegValue HKLM64 "${RUN_KEY}" "${LEGACY2_APP_NAME}"', 1),
    ('  ; best effort: the legacy compat pointer. It can only be removed when the\n'
     '  ; uninstaller runs elevated, exactly like the new one.\n'
     '  DeleteRegKey HKLM32 "${LEGACY_DIR_COMPAT_KEY}"',
     '  ; best effort: the legacy compat pointer. It can only be removed when the\n'
     '  ; uninstaller runs elevated, exactly like the new one.\n'
     '  DeleteRegKey HKLM32 "${LEGACY_DIR_COMPAT_KEY}"\n'
     '  DeleteRegKey HKLM32 "${LEGACY2_DIR_COMPAT_KEY}"', 1),
    # --- the new uninstall shortcut name -------------------------------------
    (UN + CN + '.lnk', UN + ' FluxLog.lnk', 2),
    # --- blanket Chinese brand replacement (legacy defines restored after) ---
    (CN, 'FluxLog', None),
]

# Legacy strings restored after the blanket Chinese brand replacement.
NSI_RESTORE = [
    ('!define LEGACY_SM_FOLDER       "FluxLog"',
     '!define LEGACY_SM_FOLDER       "' + CN + '"', 1),
    ('!define LEGACY_APP_CN          "FluxLog"',
     '!define LEGACY_APP_CN          "' + CN + '"', 1),
]

# ---------------------------------------------------------------- SFX ops ---
SFX_OPS = [
    ('# fluxlog SFX installer builder.', '# FluxLog SFX installer builder.', 1),
    ('Title="fluxlog Setup 1.0.0"', 'Title="FluxLog Setup 1.0.0"', 1),
    ('BeginPrompt="Install fluxlog (zhi-xing-ri-zhi) and create a desktop shortcut?"',
     'BeginPrompt="Install FluxLog and create a desktop shortcut?"', 1),
    ('ExtractDialogText="fluxlog will be copied to this folder, then started.',
     'ExtractDialogText="FluxLog will be copied to this folder, then started.', 1),
    ("param(\n"
     "  [string]$ReleaseDir = 'F:\\soft\\00selfmade\\practilog\\apps\\desktop\\build\\windows\\x64\\runner\\Release',\n"
     "  [string]$IconPath  = 'F:\\soft\\00selfmade\\practilog\\apps\\desktop\\windows\\runner\\resources\\app_icon.ico',\n"
     "  [string]$InstallScript = 'F:\\soft\\00selfmade\\practilog\\tools\\installer\\install_post.ps1',\n"
     "  [string]$StageRoot = 'F:\\soft\\00selfmade\\practilog\\.superpowers',\n"
     "  [string]$OutExe   = ''\n"
     ")\n"
     "\n"
     "$ErrorActionPreference = 'Stop'",
     "param(\n"
     "  [string]$ReleaseDir = '',\n"
     "  [string]$IconPath  = '',\n"
     "  [string]$InstallScript = '',\n"
     "  [string]$StageRoot = '',\n"
     "  [string]$OutExe   = ''\n"
     ")\n"
     "\n"
     "$ErrorActionPreference = 'Stop'\n"
     "\n"
     "# The repo root is derived from the script location, never hard-coded: the\n"
     "# project directory is renamed at the very end of the batch, and a hard-coded\n"
     "# absolute path would break every device that runs this script afterwards.\n"
     "$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)\n"
     "if ([string]::IsNullOrEmpty($ReleaseDir)) {\n"
     "  $ReleaseDir = Join-Path $RepoRoot 'apps\\desktop\\build\\windows\\x64\\runner\\Release'\n"
     "}\n"
     "if ([string]::IsNullOrEmpty($IconPath)) {\n"
     "  $IconPath = Join-Path $RepoRoot 'apps\\desktop\\windows\\runner\\resources\\app_icon.ico'\n"
     "}\n"
     "if ([string]::IsNullOrEmpty($InstallScript)) {\n"
     "  $InstallScript = Join-Path $RepoRoot 'tools\\installer\\install_post.ps1'\n"
     "}\n"
     "if ([string]::IsNullOrEmpty($StageRoot)) {\n"
     "  $StageRoot = Join-Path $RepoRoot '.superpowers'\n"
     "}", 1),
]


def read_text(path):
    with open(path, 'rb') as fh:
        raw = fh.read()
    bom = raw.startswith(b'\xef\xbb\xbf')
    text = raw[3:].decode('utf-8') if bom else raw.decode('utf-8')
    crlf = '\r\n' in text
    return bom, crlf, text.replace('\r\n', '\n')


def write_text(path, bom, crlf, text):
    data = text.replace('\n', '\r\n').encode('utf-8') if crlf else text.encode('utf-8')
    if bom:
        data = b'\xef\xbb\xbf' + data
    with open(path, 'wb') as fh:
        fh.write(data)


def hint(text, old):
    """Print the real lines that look like the wanted anchor."""
    first = old.split('\n')[0].strip()
    key = ' '.join(first.split())
    out = []
    for line in text.split('\n'):
        if key and key in ' '.join(line.split()):
            out.append(line)
    return out[:8]


def apply_ops(text, ops, label, failures):
    for i, (old, new, count) in enumerate(ops):
        found = text.count(old)
        if count is None:
            if found == 0:
                failures.append((label, i, old, found, 'replace-all'))
                continue
        elif found != count:
            failures.append((label, i, old, found, 'expected %d' % count))
            continue
        text = text.replace(old, new)
    return text


def verify_nsi(text):
    """Hard invariants on the patched installer.nsi."""
    problems = []
    lines = text.split('\n')
    for no, line in enumerate(lines, 1):
        low = line.lower()
        if 'actlog' in low:
            if 'LEGACY2' not in line and 'ACTLOG_MIGRATE' not in line:
                problems.append('line %d: residual actlog outside a legacy context: %s'
                                % (no, line.strip()))
    cn_count = text.count(CN)
    if cn_count != 2:
        problems.append('Chinese brand count is %d, expected 2' % cn_count)
    for no, line in enumerate(lines, 1):
        if CN in line and 'LEGACY_SM_FOLDER' not in line and 'LEGACY_APP_CN' not in line:
            problems.append('line %d: Chinese brand outside the two legacy defines: %s'
                            % (no, line.strip()))
    for needed in ('!define APP_NAME      "fluxlog"',
                   '!define APP_EXE       "fluxlog.exe"',
                   '!define APP_DIR       "fluxlog"',
                   '!define LEGACY2_APP_EXE        "actlog.exe"',
                   '!define LEGACY_APP_CN          "' + CN + '"',
                   'StrCpy $R2 "$LegacyDir" 7 -7'):
        if needed not in text:
            problems.append('missing expected fragment: %s' % needed)
    return problems


def main():
    failures = []

    bom, crlf, nsi = read_text(NSI)
    nsi = apply_ops(nsi, NSI_OPS, 'nsi', failures)
    nsi = apply_ops(nsi, NSI_RESTORE, 'nsi-restore', failures)

    bom2, crlf2, sfx = read_text(SFX)
    sfx = apply_ops(sfx, SFX_OPS, 'sfx', failures)

    if failures:
        print('ANCHOR FAILURES (%d) - nothing written:' % len(failures))
        for label, i, old, found, want in failures:
            print('--- %s op #%d: found %d, %s' % (label, i, found, want))
            print('WANT: %r' % old[:300])
            for h in hint(nsi if label.startswith('nsi') else sfx, old):
                print('  HAVE: %r' % h)
        return 1

    problems = verify_nsi(nsi)
    if problems:
        print('VERIFY FAILED - nothing written:')
        for p in problems:
            print('  ' + p)
        return 1

    write_text(NSI, bom, crlf, nsi)
    write_text(SFX, bom2, crlf2, sfx)
    print('installer.nsi and make_sfx.ps1 patched OK')
    print('nsi ops=%d restore=%d sfx ops=%d'
          % (len(NSI_OPS), len(NSI_RESTORE), len(SFX_OPS)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
