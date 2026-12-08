# B65 · FluxLog 站点改名与旧路径跳转 · 交付报告

- 生成时间：2026-12-08T01:30:09+0800
- 范围：网站 aiec.fun 侧改名（站点源目录、远端目录、站内链接、旧路径自动跳转）
- 证据流水：`F:\soft\00selfmade\practilog\reports\b65-site\site-rename-evidence.txt`（自包含全文）
- 结论一句话：站点已从 `/actlog/` 迁到 `/fluxlog/`，公网回读 16 / 16 全通过；旧路径跳转按**降级 1（桩）**落地，nginx 301 因账号被 sudoers 拒绝未能落地，留给有 root 权限者手工加。

## 1. 背景与目标

PractiLog 改名 FluxLog 后，网站 `aiec.fun` 上所有 `/actlog/...` 路径必须同步改名，且历史链接（旧安装包地址、
外部站点、文章里已发布的下载链接）不能断。本轮交付三件事：

1. 本地站点源目录 `E:\办公文件\L1网站\actlog` 改名为 `...\fluxlog`，目录内脚本/清单/页面里的 `actlog` 字样与 `/actlog/` 路径改为 FluxLog 与 `/fluxlog/`。
2. 远端新建 `/var/www/wordpress/fluxlog` 并发布改名后的站点文件。
3. 旧路径 `/actlog/...` 自动跳到 `/fluxlog/...`（三级降级：nginx 301 → 桩 → 如实记录）。

## 2. 口径与边界

| 项 | 处置 |
|---|---|
| 版本号 | 保持 `1.2.15`，本轮不改 |
| 安装包 sha256 / bytes | 本轮不改（现值与公网实测逐字一致，见 §6） |
| 新安装包上传 | 不做（本轮不产生新构建） |
| 旧名内容 | 一律改名归档保留，不删除（R4） |
| 别的项目（Alpha File Manager）URL | 不动 |
| 写集 | 仅站点目录、远端 fluxlog 目录、旧路径桩、本 `reports\b65-site\` 与本报告 |

## 3. 已完成

### 3.1 本地站点改名（实测）

| 指标 | 实测值 |
|---|---|
| 目录 | `E:\办公文件\L1网站\actlog` → `E:\办公文件\L1网站\fluxlog`（改名，未删） |
| 文件数 | 改名前 131 → 改名后 131 |
| 文本替换命中 | 194 处 |
| 残留 actlog 字样 | 0 行 |
| 文件名含 actlog | 0 个 |
| 文件改名 | `_upload_actlog_files.py` → `_upload_fluxlog_files.py`；`actlog-Setup_*` → `fluxlog-Setup_*` |

替换口径：`INSTALLER_PATTERN` 改 `fluxlog-Setup_...`（扫目录取最高版本 + 302 跳转逻辑、no-store 头、
`X-Latest-Version` 头、目录扫描范围全部保持原语义）；`version.json` 的 `release_url` /
`platforms.windows-x86_64.url` / `notes` 里的 `/actlog/study/` 全部指向 fluxlog 新路径；
`index.html`（顶层、`study\`、`study\software\`）与 `study\manifest.json` 的站内链接改 `/fluxlog/`。

保留不改：`download.php.bak-b47`、`__pycache__/_upload_actlog_files.cpython-314.pyc`（历史归档件，不删不改写）；
`study\服务器\` 下属于 Alpha File Manager 的 `aiec.fun/alpha-file-manager` URL 一律不动。

### 3.2 远端发布（实测）

服务器只收密码无私钥 ⇒ 全程 paramiko SFTP（scp 不可用）。为省流量，先在服务器端 `cp -a` 复制目录，
再用 md5 比对只上传内容不同的文件：

| 指标 | 实测值 |
|---|---|
| 服务器端 md5 | 128 个文件 |
| 内容一致沿用 | 113 个 |
| SFTP 上传 | 15 个 |
| 跳过（pycache / .py / .bak-b47） | 3 个 |
| 服务器端安装包改名 | 9 个 `actlog-Setup_*` → `fluxlog-Setup_*` |
| fluxlog 目录 | 131 个文件 / 1110314485 字节 |
| actlog 目录 | 140 个文件 / 1041229889 字节（含 12 个 `.bak-b65` 归档，未删任何文件） |

### 3.3 旧路径跳转：实际落地层级 = 降级 1（桩）

首选层 nginx 301 **本轮未落地**，实测原因：

```
whoami / id : kizemo  uid=1001  groups=kizemo, www-data(33), WWW(1002)
sudo -n true : sudo: unable to write to /run/sudo/ts/kizemo: No space left on device
                  sudo: a password is required
sudo -S -v（用 sftp.json 内真实密码单次合法尝试）: rc=1
                  Sorry, user kizemo may not run sudo on kizemo.   <= sudoers 显式拒绝该账号
/etc/nginx/sites-available/www.aiec.fun : root:root -rw-r--r--  => test -w = NOT_WRITABLE
tmpfs           161M  161M  156K 100% /run
```

结论：不是密码错，是账号不在 sudoers 允许列表，且 nginx 配置不可写 ⇒ 任何提权路径都不存在。
按派工书降级 1 落地桩方案，旧目录 `actlog` 保留为跳转桩（不删）：

| 旧路径文件 | 桩行为 |
|---|---|
| `actlog/index.html` | meta refresh + JS 跳 `/fluxlog/` |
| `actlog/download.php` | `302 Location: /fluxlog/download.php`（保留原 query string） |
| `actlog/version.json` | 内容全部指向 `/fluxlog/` |
| `actlog/study/index.html` | 跳 `/fluxlog/study/` |
| `actlog/study/manifest.json` | `base_url = https://www.aiec.fun/fluxlog/study/` |
| `actlog/study/software/index.html` | 跳 `/fluxlog/study/software/` |
| `actlog/study/software/download.php` | `302 Location: /fluxlog/study/software/download.php` |
| `actlog/study/software/version.json` | 内容全部指向 `/fluxlog/study/software/` |
| `actlog/study/{语言,诗词文学,管理营销,服务器}/index.html` | 分别跳对应 `/fluxlog/study/<分类>/` |

写桩前 12 个原文件全部先 `mv` 成 `*.bak-b65` 归档，一个都没删。

## 4. 公网回读验证（带 cache-busting）

判定：**16 / 16**（完整输出见 `reports\b65-site\b65-public-verify.txt`）

| 路径 | 状态 | Location | X-Latest-Version |
|---|---|---|---|
| 旧 顶层首页 /actlog/index.html | 200 | - | - |
| 旧 顶层下载 /actlog/download.php | 302 | /fluxlog/download.php?_=1796664256225 | - |
| 旧 顶层清单 /actlog/version.json | 200 | - | - |
| 旧 学习库 /actlog/study/index.html | 200 | - | - |
| 旧 学习库下载 /actlog/study/software/download.php | 302 | /fluxlog/study/software/download.php?_=1796664260776 | - |
| 旧 学习库清单 /actlog/study/software/version.json | 200 | - | - |
| 新 顶层首页 /fluxlog/index.html | 200 | - | - |
| 新 目录 /fluxlog/ | 200 | - | - |
| 新 顶层下载 /fluxlog/download.php | 302 | ./study/software/fluxlog-Setup_1.2.15_x64-setup.exe | 1.2.15 |
| 新 顶层清单 /fluxlog/version.json | 200 | - | - |
| 新 学习库 /fluxlog/study/index.html | 200 | - | - |
| 新 清单 /fluxlog/study/manifest.json | 200 | - | - |
| 新 学习库下载 /fluxlog/study/software/download.php | 302 | ./fluxlog-Setup_1.2.15_x64-setup.exe | 1.2.15 |
| 新 学习库清单 /fluxlog/study/software/version.json | 200 | - | - |
| 站点首页 / | 200 | - | - |

补充层级复核（实测）：`/actlog/`、`/actlog/study/`、`/actlog/study/software/`、
`/actlog/study/{语言,诗词文学,管理营销,服务器}/` 均 200 且带 meta refresh 指向 `/fluxlog/` 同级路径；
对应新路径均 200 且为真实页面（无 refresh）。

## 5. 新旧路径状态码表

| 旧路径 | 状态 | 跳转目标 | 新路径 | 状态 |
|---|---|---|---|---|
| `/actlog/` | 200（meta refresh） | `/fluxlog/` | `/fluxlog/` | 200 |
| `/actlog/download.php` | 302 | `/fluxlog/download.php` | `/fluxlog/download.php` | 302 → `./study/software/fluxlog-Setup_1.2.15_x64-setup.exe` |
| `/actlog/version.json` | 200 | 内容全指 `/fluxlog/` | `/fluxlog/version.json` | 200（JSON 可解析，含 actlog 字段 0 个） |
| `/actlog/study/` | 200（meta refresh） | `/fluxlog/study/` | `/fluxlog/study/` | 200 |
| `/actlog/study/manifest.json` | 200 | `base_url` 已改 | `/fluxlog/study/manifest.json` | 200 |
| `/actlog/study/software/download.php` | 302 | `/fluxlog/study/software/download.php` | `/fluxlog/study/software/download.php` | 302 → `./fluxlog-Setup_1.2.15_x64-setup.exe` |
| `/actlog/study/software/version.json` | 200 | 内容全指 `/fluxlog/study/software/` | `/fluxlog/study/software/version.json` | 200 |
| `/actlog/study/<分类>/` | 200（meta refresh） | `/fluxlog/study/<分类>/` | `/fluxlog/study/<分类>/` | 200 |
| `/`（站点首页） | — | — | — | 200 |

## 6. 安装包指纹（端到端）

| 项 | 值 |
|---|---|
| 公网下载 | `https://www.aiec.fun/fluxlog/study/software/fluxlog-Setup_1.2.15_x64-setup.exe` GET 200，23077075 字节 |
| 公网实测 sha256 | `7a953d5d1194cdc11669df232cadde1090638de64ef980971704220f7b65f60e` |
| version.json 声明 sha256 / bytes | `7a953d5d1194cdc11669df232cadde1090638de64ef980971704220f7b65f60e` / `23077075` |
| 服务器端 sha256 / md5 | `7a953d5d1194cdc11669df232cadde1090638de64ef980971704220f7b65f60e` / `a6e218ab8f36c3a69d82b14476cf778d` |
| 一致性 | sha256 一致 = True，bytes 一致 = True |

即：改名后的安装包就是原来那一份 1.2.15 同字节构建，version.json 的现值**无需回填**。

## 7. 待回填项

1. `version.json` 的 `sha256` / `bytes`：本轮未改且当前自洽（见 §6）。控制器出新包、版本号上调后需同步回填
   这两个值，以及 `platforms.windows-x86_64.url` 的文件名（须为 `fluxlog-Setup_<新版本>_x64-setup.exe`）、
   `release_url`、`notes` 里的「学习资料库：/fluxlog/study/」。
2. 版本号保持 `1.2.15`，需由控制器在新包产出时统一上调。
3. nginx 301 片段（需 root 权限者手工执行，**本轮未执行**）：

```nginx
# 备份 + 校验 + 重载，缺一不可
cp /etc/nginx/sites-available/www.aiec.fun /etc/nginx/sites-available/www.aiec.fun.bak-20261208

# 在 443 server 块内加入（与已有 location ^~ /aitools/ 的 301 先例同风格）：
location = /actlog {
    return 301 /fluxlog/;
}
location /actlog/ {
    return 301 /fluxlog$request_uri;
}
```

```bash
nginx -t && systemctl reload nginx
# 校验：curl -sSk -D- -o /dev/null "https://www.aiec.fun/actlog/download.php?_=$(date +%s)"
# 期望 301 + Location: https://www.aiec.fun/fluxlog/download.php
```

## 8. 剩余风险

1. **旧路径非 301**：meta refresh / JS / 302 的权重转移效果弱于 HTTP 301，搜索引擎侧需等 §7.3 片段落地才算彻底。
2. **磁盘**：旧目录 `actlog` 保留约 1041229889 字节（含 4 个 `actlog-Setup_*` 安装包，不删）；目录复制使根分区占用上升，现状 /dev/vda3        40G   33G  5.1G  87% /。
3. **缓存窗口**：服务器 nginx `fastcgi_cache` 对 302 缓存 60m、静态资源 30d。实测 `cf-cache-status=DYNAMIC`、`X-Cache-Status=BYPASS`，未见旧缓存干扰；若日后仍见旧 302，属缓存窗口而非发布失败。
4. **服务器 `/run` 满**：`tmpfs           161M  161M  156K 100% /run`，sudo 时间戳失败的直接诱因，本 worker 无权限处理，需服务器管理员清理。
5. **旧路径正文文件**：旧路径 `study/` 下的正文文件（md 等）仍可按旧 URL 直接访问，未逐文件重定向（只对 `index.html` 建桩），避免误伤内容直链。

## 9. 证据索引

全部在 `F:\soft\00selfmade\practilog\reports\b65-site\`：

| 文件 | 内容 |
|---|---|
| `site-rename-evidence.txt` | 本报告对应的自包含证据流水（数字均从盘上产物回读） |
| `b65-local-before.json / b65-local-after.json` | 本地改名前后快照（相对路径 + bytes + md5） |
| `b65-local-rename.log` | 本地改名全过程日志 |
| `b65-remote-publish.log` | 远端复制 / 改名 / 上传 / 建桩全过程日志 |
| `b65-remote-ls.txt` | 服务器 `ls -la` 最终清单 |
| `b65-remote-diag.txt / b65-remote-diag2.txt` | 回源排查记录（nginx location 块、443 原始响应头） |
| `b65-public-verify.txt` | 公网回读验证全过程输出 |
| `b65_remote_publish.py / b65_public_verify.py / b65_make_evidence.py` | 本轮使用的三个脚本（可重跑） |

## 10. 备注

- 凭证（sftp.json 密码）仅在脚本进程内读取使用，未打印、未落盘、未写入任何证据文件。
- 全程未删除任何文件：本地旧目录是改名不是删除，远端旧目录只增改桩文件与 `.bak-b65` 归档。
- 3 个本地独有的 superseded 安装包随站点上传（远端原无同名文件），不影响 `INSTALLER_PATTERN` 匹配（正则要求以 `_x64-setup.exe` 结尾）。

