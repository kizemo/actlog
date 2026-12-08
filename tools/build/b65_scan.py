# B65 rename scan: enumerate old-brand occurrences per file (read-only).
import os
import re
import sys

ROOT = r'F:\soft\00selfmade\fluxlog'
SCAN_DIRS = ['apps', 'packages', 'tools']
SKIP_PARTS = set([
    'build', '.dart_tool', '.gradle', 'ephemeral', '__pycache__', '.git',
    'node_modules', '.idea', 'plugins', 'output', 'obj', 'bin',
])
TEXT_EXT = set([
    '.dart', '.yaml', '.yml', '.kt', '.kts', '.xml', '.cmake', '.cpp', '.h',
    '.hpp', '.rc', '.ps1', '.nsi', '.json', '.md', '.txt', '.gradle',
    '.properties', '.bat', '.cmd', '.ini', '.cfg', '.html', '.css', '.js',
])
LITERALS = [
    'actlog', 'ActLog', 'ACTLOG', 'actLog', 'Actlog',
    '知行日志', 'PractiLog', 'practiclog', 'practilog', 'Practilog',
]
OWNER = [
    ('apps/', 'WORKER'),
    ('packages/', 'WORKER'),
    ('tools/build/', 'WORKER'),
    ('tools/', 'CONTROLLER'),
]


def owner_of(rel):
    for prefix, who in OWNER:
        if rel.replace('\\', '/').startswith(prefix):
            return who
    return 'CONTROLLER'


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'reports', 'b65-app', 'rename_scan.md')
    os.makedirs(os.path.dirname(out), exist_ok=True)
    rows = []
    totals = {}
    for d in SCAN_DIRS:
        base = os.path.join(ROOT, d)
        for dirpath, dirnames, filenames in os.walk(base):
            dirnames[:] = [n for n in dirnames if n not in SKIP_PARTS]
            for fn in filenames:
                ext = os.path.splitext(fn)[1].lower()
                if ext not in TEXT_EXT:
                    continue
                full = os.path.join(dirpath, fn)
                rel = os.path.relpath(full, ROOT).replace('\\', '/')
                try:
                    with open(full, 'rb') as fh:
                        raw = fh.read()
                except OSError:
                    continue
                try:
                    text = raw.decode('utf-8')
                except UnicodeDecodeError:
                    continue
                counts = {}
                for lit in LITERALS:
                    n = text.count(lit)
                    if n:
                        counts[lit] = n
                if not counts:
                    continue
                total = sum(counts.values())
                rows.append((rel, owner_of(rel), total, counts))
                for k, v in counts.items():
                    totals[k] = totals.get(k, 0) + v
    rows.sort(key=lambda r: (-r[2], r[0]))
    grand = sum(r[2] for r in rows)
    with open(out, 'w', encoding='utf-8', newline='\n') as fh:
        fh.write('# B65 rename scan (before rename)\n\n')
        fh.write('- root: `%s`\n' % ROOT.replace('\\', '/'))
        fh.write('- scanned dirs: %s\n' % ', '.join(SCAN_DIRS))
        fh.write('- total occurrences: **%d** in **%d** files\n\n' % (grand, len(rows)))
        fh.write('## Literal totals\n\n| literal | hits |\n|---|---|\n')
        for k in sorted(totals, key=lambda x: -totals[x]):
            fh.write('| `%s` | %d |\n' % (k, totals[k]))
        fh.write('\n## Per-file hits\n\n')
        fh.write('| file | owner | hits | breakdown |\n|---|---|---|---|\n')
        for rel, who, total, counts in rows:
            bd = ', '.join('`%s`=%d' % (k, v) for k, v in sorted(counts.items(), key=lambda x: -x[1]))
            fh.write('| `%s` | %s | %d | %s |\n' % (rel, who, total, bd))
    print('files=%d total=%d out=%s' % (len(rows), grand, out))


if __name__ == '__main__':
    main()
