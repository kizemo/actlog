# B43 packaged-build pixel evidence (in-repo copy)

Source root: `reports\b43-closeout\` (that directory is gitignored). Full set: 9 runs / 91 frames / 0 blank frames.

| in-repo file | original path | bytes | sha256 first 16 |
|---|---|---|---|
| `b43-01-archery-week-chart.png` | `frames-run-c\b43-c-02-archery-week.png` | 97815 | `D096AA80EECBCFE6` |
| `b43-02-add-habit-dialog.png` | `frames-run-h\b43-h-22-habit-dialog.png` | 232483 | `1702CB6BF995782B` |
| `b43-03-add-todo-dialog.png` | `frames-run-h\b43-h-24-todo-dialog.png` | 224985 | `97340C3DBE0154F0` |
| `b43-04-mood-page.png` | `frames-run-a\b43-a-13-mood.png` | 109179 | `A94A4915BF3535D0` |
| `b43-05-learning-page.png` | `frames-run-a\b43-a-11-learning.png` | 121915 | `D06AFD3D08686BDF` |
| `b43-06-selected-backfill.png` | `frames-run-c\b43-c-04-morning-check.png` | 161670 | `6999B485E65C6BC1` |
| `b43-07-plan-selected.png` | `frames-run-c\b43-c-05-plan-select.png` | 156797 | `8CB85BD7D8CA0CEF` |
| `b43-08-dragout-soft-delete.png` | `frames-run-j\b43-j-04-drop-above.png` | 151166 | `6C13FDE12CC7B109` |
| `b43-09-rail-done-group.png` | `analysis-run-a\crop-rail.png` | 47133 | `47D47ED89A5DD8D4` |
| `b43-10-delete-proof.png` | `analysis-run-j\delete-proof.png` | 17588 | `4C75B5827AE39C8E` |
| `b43-11-entry-coords-calibration.png` | `analysis-run-g\ghost-zoom-up4.png` | 191910 | `6D4FB87543CE1EB2` |
| `b43-frame-audit.txt` | `frame-audit.txt` | 7433 | `F9CB0F021E9D0034` |

Blank-frame self-check: every frame listed in b43-frame-audit.txt has sampled color count >= 8 (actual range 155-295).
Window geometry of the frames: 2472x1551. run-e used the legacy 2496x1563 geometry - do not mix coordinate systems.
Destructive interactions (check-in, drag-out soft delete) were run against the sandbox DB only; the user live DB was never written.
