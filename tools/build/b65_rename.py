# B65 rename applier: actlog -> FluxLog inside the worker write set.
# ASCII only, LF, no BOM. Run with: python -B tools\build\b65_rename.py
import os
import sys

# HISTORICAL one-shot: executed on 2026-12-08 before the repository root was
# renamed to fluxlog. ROOT still points at the removed old tree on purpose --
# a re-run against the new root would rewrite the legacy strings that
# apps/desktop/lib/src/app_paths.dart keeps on purpose. Do not reuse.
ROOT = r'F:\soft\00selfmade\practilog'
WORKER_DIRS = ['apps', 'packages', 'tools/build']
SKIP_PARTS = set([
    'build', '.dart_tool', '.gradle', 'ephemeral', '__pycache__', '.git',
    'node_modules', '.idea', 'plugins', 'output', 'obj', 'bin',
])
TEXT_EXT = set([
    '.dart', '.yaml', '.yml', '.kt', '.kts', '.xml', '.cmake', '.cpp', '.h',
    '.hpp', '.rc', '.ps1', '.nsi', '.json', '.md', '.txt', '.gradle',
    '.properties', '.bat', '.cmd', '.ini', '.cfg', '.html', '.css', '.js',
])

# Files that are edited by hand instead of by this script.
EXCLUDE = set([
    'apps/desktop/lib/src/app_paths.dart',
    'apps/desktop/test/legacy_compat_test.dart',
    'apps/desktop/test/app_paths_test.dart',
    'tools/build/installer.nsi',
    'apps/desktop/assets/learning/actlog_guide.md',
    'packages/core_db/lib/src/connection.g.dart',
])

# Literals that must survive verbatim (legacy contract / content binding).
PROTECT = [
    'actlog_guide.md',
    'lcat-seed-actlog',
    'lmat-seed-actlog-guide',
    '\u7528\u65e5\u5fd7\u5e2e\u52a9\u7cbe\u8fdb \u2014\u2014 actlog\u5fc5\u8bfb',
    'ACTLOG_DATA_DIR',
    'ACTLOG_TEXT_SCALE',
    'ACTLOG_SELFTEST',
    'ACTLOG_TOAST_PROBE',
    'PRACTILOG_DATA_DIR',
    'PRACTILOG_TEXT_SCALE',
    'PRACTILOG_SELFTEST',
    'PRACTILOG_TOAST_PROBE',
]

# Ordered rules: (needle, replacement).
RULES = [
    ('com.practilog.actlog', 'com.fluxlog.app'),
    ('com.actlog.actlog', 'com.fluxlog.app'),
    ('com/practilog/actlog', 'com/fluxlog/app'),
    ('kizemo/actlog', 'kizemo/fluxlog'),
    ('aiec.fun/actlog/', 'aiec.fun/fluxlog/'),
    ('/actlog/study/', '/fluxlog/study/'),
    ('actlog_workspace', 'fluxlog_workspace'),
    ('ProductName="actlog"', 'ProductName="FluxLog"'),
    ('FileDescription="actlog"', 'FileDescription="FluxLog"'),
    ('InternalName="actlog"', 'InternalName="fluxlog"'),
    ("'\u77e5\u884c\u65e5\u5fd7 actlog'", "'FluxLog'"),
    ("'\u77e5\u884c\u65e5\u5fd7 ACTLOG'", "'FluxLog'"),
    ("'ACTLOG \u00b7 ZhiXing Journal'", "'FluxLog'"),
    ("String get appTitle => 'actlog';", "String get appTitle => 'FluxLog';"),
    ("String get appName => 'actlog';", "String get appName => 'FluxLog';"),
    ("'\u77e5\u884c\u65e5\u5fd7'", "'FluxLog'"),
    ("appName: 'actlog'", "appName: 'FluxLog'"),
    ("'actlog toast probe'", "'FluxLog toast probe'"),
    ("'actlog selftest ", "'FluxLog selftest "),
    ("['app_icon.ico', 'actlog.ico']", "['app_icon.ico', 'fluxlog.ico']"),
    ('ActLog', 'FluxLog'),
    ('Actlog', 'FluxLog'),
    ('ACTLOG', 'FLUXLOG'),
    ('actlog', 'fluxlog'),
]


def collect():
    files = []
    for d in WORKER_DIRS:
        base = os.path.join(ROOT, d)
        for dirpath, dirnames, filenames in os.walk(base):
            dirnames[:] = [n for n in dirnames if n not in SKIP_PARTS]
            for fn in filenames:
                ext = os.path.splitext(fn)[1].lower()
                if ext not in TEXT_EXT:
                    continue
                full = os.path.join(dirpath, fn)
                rel = os.path.relpath(full, ROOT).replace('\\', '/')
                if rel in EXCLUDE:
                    continue
                files.append(rel)
    return sorted(files)


def apply_text(text):
    """Return (new_text, [(needle, count), ...])."""
    sentinels = {}
    for i, lit in enumerate(PROTECT):
        tok = '\x00P%d\x00' % i
        if lit in text:
            sentinels[tok] = lit
            text = text.replace(lit, tok)
    hits = []
    for needle, repl in RULES:
        n = text.count(needle)
        if n:
            text = text.replace(needle, repl)
            hits.append((needle, n))
    for tok, lit in sentinels.items():
        text = text.replace(tok, lit)
    return text, hits


def main():
    log_path = os.path.join(ROOT, 'reports', 'b65-app', 'rename_apply_log.md')
    os.makedirs(os.path.dirname(log_path), exist_ok=True)
    changed = []
    total_hits = 0
    for rel in collect():
        full = os.path.join(ROOT, rel.replace('/', os.sep))
        with open(full, 'rb') as fh:
            raw = fh.read()
        if raw.startswith(b'\xef\xbb\xbf'):
            bom = True
            text = raw[3:].decode('utf-8')
        else:
            bom = False
            text = raw.decode('utf-8')
        new_text, hits = apply_text(text)
        if new_text == text:
            continue
        total_hits += sum(n for _, n in hits)
        data = new_text.encode('utf-8')
        if bom:
            data = b'\xef\xbb\xbf' + data
        with open(full, 'wb') as fh:
            fh.write(data)
        changed.append((rel, hits))
    changed.sort(key=lambda x: x[0])
    with open(log_path, 'w', encoding='utf-8', newline='\n') as fh:
        fh.write('# B65 rename apply log\n\n')
        fh.write('- files changed: **%d**\n' % len(changed))
        fh.write('- literal replacements: **%d**\n\n' % total_hits)
        fh.write('| file | replacements |\n|---|---|\n')
        for rel, hits in changed:
            bd = ', '.join('`%s`=%d' % (k, v) for k, v in hits)
            fh.write('| `%s` | %s |\n' % (rel, bd))
    print('changed_files=%d replacements=%d log=%s' % (len(changed), total_hits, log_path))


if __name__ == '__main__':
    main()
