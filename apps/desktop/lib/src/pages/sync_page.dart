import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core_sync/core_sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../providers.dart';
import '../theme/app_tokens.dart';

/// 单次局域网扫描的**硬上限**。
///
/// `discoverLanDevices` 自己也有超时（默认 1500ms），这里再套一层是为了
/// 兑现 F3 / T7：「扫描不能无限转圈」必须由本页兜住，而不是指望下层。
const Duration kSyncScanTimeout = Duration(seconds: 4);

/// 机器码的展示格式（4 位一组、连字符连接、总长 19）。
final RegExp kMachineCodePattern = RegExp(r'^[A-Z0-9]{4}(-[A-Z0-9]{4}){3}$');

/// 把配对 / 同步链路上抛出的错误翻译成**可读**的提示（F4 / T8）。
///
/// 协议错误码 **穷尽显式枚举**：6 个对外协议码每一个都有自己的 `case`，
/// 不再被 `default:` 静默吞掉。其中机器码 / 口令各有专属文案，其余 4 个
/// （版本不一致 / 签名失败 / nonce 重放 / 请求体不合法）统一回落到「配对失败」——
/// 这几类把口令或机器码的文案套上去会误导用户，而本页不新增文案。
/// `default:` 仅兜底**未知码**（未来新增的协议码）。
///
/// 只做映射，不读写任何状态，也没有副作用：测试可以直接喂异常对象断言文案。
String syncPairErrorText(AppLocalizations t, Object error) {
  if (error is PairingException) {
    switch (error.code) {
      case SyncErrorCodes.badMachineCode:
        return t.syncPairBadMachineCode;
      case SyncErrorCodes.badPassword:
        return t.syncPairBadPassword;
      case SyncErrorCodes.badVersion:
        return t.syncPairFailed;
      case SyncErrorCodes.badSignature:
        return t.syncPairFailed;
      case SyncErrorCodes.replayNonce:
        return t.syncPairFailed;
      case SyncErrorCodes.badRequest:
        return t.syncPairFailed;
      default:
        return t.syncPairFailed;
    }
  }
  if (error is TimeoutException ||
      error is SyncTimeoutException ||
      error is SocketException) {
    return t.syncPairUnreachable;
  }
  if (error is SyncTransportException) {
    return error.statusCode == null ? t.syncPairUnreachable : t.syncPairFailed;
  }
  return t.syncPairFailed;
}

/// 冲突箱列表（F8 / T12）。
///
/// 单独抽成公开组件，是为了让空态与「有冲突时的表 / 行 / 字段」两条渲染路径
/// 都能被测试直接驱动，而不必先造出一场真同步。
class SyncConflictList extends ConsumerWidget {
  /// 创建冲突箱列表。
  const SyncConflictList({super.key, required this.rows});

  /// 待展示的冲突行。
  final List<SyncConflictRow> rows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations t = ref.watch(appLocalizationsProvider);
    if (rows.isEmpty) {
      return Text(t.syncConflictEmpty);
    }
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final SyncConflictRow row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${t.syncConflictTable}: ${row.entityTable} · ${row.entityId}',
                  style: theme.textTheme.bodyMedium,
                ),
                Text('${t.syncConflictField}: ${row.fieldName}'),
                Text('${t.syncConflictLocal}: ${_describe(row.localValue)}'),
                Text('${t.syncConflictRemote}: ${_describe(row.remoteValue)}'),
              ],
            ),
          ),
      ],
    );
  }

  /// 冲突值是 `Object?`：空值要显示成空串而不是 `null`。
  static String _describe(Object? value) => value?.toString() ?? '';
}

/// 局域网同步页（B69 · F1–F9）。
///
/// 设计取舍：
/// * **所有网络动作都包 try/catch**，失败只落成一句可读提示（F9 / T11）——
///   同步页在断网时必须照常打开、照常浏览已配对对端与冲突箱。
/// * 明文口令只在 `_setPassword` 的实参里存在一瞬，随后清空输入框；
///   落库的是 `PairingService` 派生的会话密钥（F2 / T9）。
/// * 本机服务端用**持久化的会话密钥**启动（`sessionKey` + `saltBase64`），
///   因此重启后不必再问一次口令（F7）。
class SyncPage extends ConsumerStatefulWidget {
  /// 创建同步页。
  const SyncPage({super.key});

  @override
  ConsumerState<SyncPage> createState() => _SyncPageState();
}

class _SyncPageState extends ConsumerState<SyncPage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _portController = TextEditingController(
    text: '$defaultHttpPort',
  );

  String _deviceId = '';
  String _machineCode = '';
  bool _hasCredential = false;
  bool _loading = true;
  String? _loadError;

  List<SyncPeerRow> _peers = const <SyncPeerRow>[];
  List<SyncConflictRow> _conflicts = const <SyncConflictRow>[];

  List<DiscoveredDevice> _discovered = const <DiscoveredDevice>[];
  bool _scanning = false;
  String? _scanNotice;
  String? _pairNotice;

  final Map<String, String> _peerNotices = <String, String>{};
  String _syncingPeerId = '';

  SyncServer? _server;
  bool _serverRunning = false;
  int _serverPort = 0;
  String? _serverNotice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    final SyncServer? server = _server;
    if (server != null) {
      unawaited(server.stop());
    }
    _nameController.dispose();
    _passwordController.dispose();
    _portController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final AppLocalizations t = ref.read(appLocalizationsProvider);
    try {
      final String deviceId = await ref.read(syncEngineProvider).localDeviceId();
      final SyncLocalCredential? credential =
          await ref.read(pairingServiceProvider).loadLocalCredential();
      final String? savedName =
          await ref.read(syncLocalSettingsProvider).readDisplayName();
      final List<SyncPeerRow> peers =
          await ref.read(peerStoreProvider).listPeers();
      final List<SyncConflictRow> conflicts =
          await ref.read(syncEngineProvider).listConflicts();
      if (!mounted) {
        return;
      }
      setState(() {
        _deviceId = deviceId;
        _machineCode = generateMachineCode(deviceId, utf8.encode(deviceId));
        _hasCredential = credential != null;
        _peers = peers;
        _conflicts = conflicts;
        _loading = false;
        _loadError = null;
        if (savedName != null && _nameController.text.isEmpty) {
          _nameController.text = savedName;
        }
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _loadError = t.syncLoadFailed;
      });
    }
  }

  Future<void> _reloadPeers() async {
    try {
      final List<SyncPeerRow> peers =
          await ref.read(peerStoreProvider).listPeers();
      final List<SyncConflictRow> conflicts =
          await ref.read(syncEngineProvider).listConflicts();
      if (!mounted) {
        return;
      }
      setState(() {
        _peers = peers;
        _conflicts = conflicts;
      });
    } catch (_) {
      // 刷新失败不清空已有列表：宁可显示旧数据，也不要让页面变空。
    }
  }

  Future<void> _saveDisplayName() async {
    final AppLocalizations t = ref.read(appLocalizationsProvider);
    final String name = _nameController.text.trim();
    if (name.isEmpty) {
      return;
    }
    try {
      await ref.read(syncLocalSettingsProvider).writeDisplayName(
            value: name,
            deviceId: _deviceId,
          );
      if (!mounted) {
        return;
      }
      setState(() => _peerNotices['__saved__'] = t.syncSaved);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _peerNotices['__saved__'] = t.syncLoadFailed);
    }
  }

  Future<void> _setPassword({bool replace = false}) async {
    final AppLocalizations t = ref.read(appLocalizationsProvider);
    final String password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _peerNotices['__password__'] = t.syncPasswordEmpty);
      return;
    }
    try {
      if (replace) {
        // 「修改口令」= 丢弃旧的盐 / 会话密钥重新派生。
        // 上游 `ensureLocalCredential` 只做「有则返回」，改口令必须由调用方先清。
        await ref.read(syncLocalSettingsProvider).clearCredential();
      }
      await ref.read(pairingServiceProvider).ensureLocalCredential(
            password: password,
          );
      if (!mounted) {
        return;
      }
      _passwordController.clear();
      setState(() {
        _hasCredential = true;
        _peerNotices['__password__'] = t.syncPasswordDone;
      });
      // 机器码只由 deviceId 派生，改口令不会让它变，这里顺带刷新对端与冲突箱。
      await _reloadPeers();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _peerNotices['__password__'] = syncPairErrorText(t, error);
      });
    }
  }

  Future<void> _scan() async {
    final AppLocalizations t = ref.read(appLocalizationsProvider);
    setState(() {
      _scanning = true;
      _scanNotice = null;
      _discovered = const <DiscoveredDevice>[];
    });
    try {
      final List<DiscoveredDevice> found =
          await ref.read(syncDeviceScannerProvider)(
        timeout: kSyncScanTimeout,
      ).timeout(kSyncScanTimeout);
      if (!mounted) {
        return;
      }
      setState(() {
        _scanning = false;
        _discovered = found;
        _scanNotice = found.isEmpty ? t.syncScanEmpty : null;
      });
    } on TimeoutException {
      if (!mounted) {
        return;
      }
      setState(() {
        _scanning = false;
        _scanNotice = t.syncScanTimeout;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _scanning = false;
        _scanNotice = t.syncScanFailed;
      });
    }
  }

  Future<void> _openPairDialog({DiscoveredDevice? device}) async {
    final AppLocalizations t = ref.read(appLocalizationsProvider);
    final _PairRequest? request = await showDialog<_PairRequest>(
      context: context,
      builder: (BuildContext dialogContext) => _PairDialog(
        t: t,
        machineCode: device?.machineCode ?? '',
        address: device == null ? '' : '${device.address}:${device.httpPort}',
      ),
    );
    if (request == null || !mounted) {
      return;
    }
    await _pair(t, request);
  }

  Future<void> _pair(AppLocalizations t, _PairRequest request) async {
    if (!kMachineCodePattern.hasMatch(request.machineCode)) {
      setState(() => _pairNotice = t.syncPairBadMachineCode);
      return;
    }
    final String name = _nameController.text.trim();
    setState(() => _pairNotice = null);
    try {
      await ref.read(pairingServiceProvider).pairWithPeer(
            host: request.host,
            port: request.port,
            machineCode: request.machineCode,
            password: request.password,
            displayName: name.isEmpty ? 'FluxLog' : name,
          );
      if (!mounted) {
        return;
      }
      setState(() => _pairNotice = t.syncPairSuccess);
      await _reloadPeers();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _pairNotice = syncPairErrorText(t, error));
    }
  }

  Future<void> _syncPeer(AppLocalizations t, SyncPeerRow peer) async {
    setState(() {
      _syncingPeerId = peer.id;
      _peerNotices.remove(peer.id);
    });
    try {
      final SyncRunResult result =
          await ref.read(syncEngineProvider).syncWithPeer(peer);
      if (!mounted) {
        return;
      }
      setState(() {
        _syncingPeerId = '';
        _peerNotices[peer.id] = '${t.syncSyncOk} · ${t.syncAppliedLabel} '
            '${result.applied} · ${t.syncConflictsLabel} ${result.conflicts}';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _syncingPeerId = '';
        _peerNotices[peer.id] = syncPairErrorText(t, error);
      });
    }
    await _reloadPeers();
  }

  Future<void> _removePeer(SyncPeerRow peer) async {
    try {
      await ref.read(peerStoreProvider).removePeer(peer.id);
    } catch (_) {
      // 移除失败保持原状；下一次进页面会重新读库。
    }
    await _reloadPeers();
  }

  Future<void> _startServer() async {
    final AppLocalizations t = ref.read(appLocalizationsProvider);
    final SyncLocalCredential? credential =
        await ref.read(pairingServiceProvider).loadLocalCredential();
    if (credential == null) {
      if (!mounted) {
        return;
      }
      setState(() => _serverNotice = t.syncServerNeedPassword);
      return;
    }
    final int preferredPort =
        int.tryParse(_portController.text.trim()) ?? defaultHttpPort;
    final String name = _nameController.text.trim();
    final SyncServer server = SyncServer(
      sessionKey: credential.sessionKey,
      saltBase64: credential.saltBase64,
      deviceId: _deviceId,
      displayName: name.isEmpty ? 'FluxLog' : name,
      machineCode: _machineCode,
      preferredPort: preferredPort,
      handler: (SyncRequest request) => ref.read(syncEngineProvider).handleIncoming(
        request,
        // 线上协议不带「调用者 deviceId」，但它必然体现在推上来的 op 上：
        // 一批 op 只可能来自同一台设备。空批次时留空，引擎会跳过游标推进。
        callerDeviceId: request.ops.isEmpty ? '' : request.ops.first.deviceId,
      ),
    );
    try {
      await server.start();
      if (!mounted) {
        await server.stop();
        return;
      }
      setState(() {
        _server = server;
        _serverRunning = true;
        _serverPort = server.port;
        _serverNotice =
            server.port == preferredPort ? null : t.syncServerPortInUse;
      });
    } catch (_) {
      await server.stop();
      if (!mounted) {
        return;
      }
      setState(() => _serverNotice = t.syncServerPortInUse);
    }
  }

  Future<void> _stopServer() async {
    final SyncServer? server = _server;
    setState(() {
      _server = null;
      _serverRunning = false;
      _serverPort = 0;
    });
    if (server == null) {
      return;
    }
    try {
      await server.stop();
    } catch (_) {
      // 关闭失败也不能把页面卡住；端口由下层 `close(force: true)` 释放。
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = ref.watch(appLocalizationsProvider);
    final ThemeData theme = Theme.of(context);

    if (_loading) {
      // B80：加载态也要有内容 —— 标题 / 副标题 / 进度条 / 概览条占位，
      // 而不是一个孤零零的转圈（否则用户看不到这是哪一页、在等什么）。
      //
      // 根节点用 `mainAxisSize: min` 的 `Column` 而不是 `ListView`：壳的
      // `LedgerPaper` 把正文塞进 `SingleChildScrollView`，正文拿到的是
      // **无界高度**；垂直 `ListView` 拿到无界高度后 viewport 布局异常，
      // 整棵子树一个像素都不画（与 `settings_page.dart` 同一个坑、同一个解法）。
      // `CrossAxisAlignment.stretch` 复刻原 `ListView` 给子节点的「撑满列宽」
      // 约束，保证留白与左对齐跟现在一致。
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(t.syncTitle, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(t.syncSubtitle, style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            const LinearProgressIndicator(
              key: ValueKey<String>('sync-loading'),
            ),
            const SizedBox(height: 8),
            Text(t.syncOverviewLoading, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            _overview(t, theme, loading: true),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(t.syncTitle, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(t.syncSubtitle, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          _overview(t, theme),
          if (_loadError != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(_loadError!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          _card(theme, t.syncSectionIdentity, <Widget>[
            Text('${t.syncDeviceIdLabel}: $_deviceId'),
            const SizedBox(height: 4),
            Text(
              '${t.syncMachineCodeLabel}: '
              '${_machineCode.isEmpty ? t.syncMachineCodeUnset : _machineCode}',
              key: const ValueKey<String>('sync-machine-code'),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey<String>('sync-display-name'),
              controller: _nameController,
              decoration: InputDecoration(labelText: t.syncDisplayNameLabel),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                FilledButton(
                  onPressed: _saveDisplayName,
                  child: Text(t.syncSave),
                ),
                if (_peerNotices['__saved__'] != null)
                  Text(_peerNotices['__saved__']!),
              ],
            ),
          ]),
          _card(theme, t.syncSectionPassword, <Widget>[
            TextField(
              key: const ValueKey<String>('sync-password'),
              controller: _passwordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: t.syncPasswordLabel,
                helperText: t.syncPasswordHint,
              ),
            ),
            const SizedBox(height: 8),
            Text(t.syncPasswordNote, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                FilledButton(
                  onPressed: () => _hasCredential
                      ? _setPassword(replace: true)
                      : _setPassword(),
                  child: Text(
                    _hasCredential ? t.syncPasswordUpdate : t.syncPasswordSet,
                  ),
                ),
                if (_peerNotices['__password__'] != null)
                  Text(_peerNotices['__password__']!),
              ],
            ),
          ]),
          _card(theme, t.syncSectionDiscover, <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton(
                  key: const ValueKey<String>('sync-scan'),
                  onPressed: _scanning ? null : _scan,
                  child: Text(_scanning ? t.syncScanning : t.syncScan),
                ),
                OutlinedButton(
                  onPressed: () => _openPairDialog(),
                  child: Text(t.syncPairTitle),
                ),
              ],
            ),
            if (_scanNotice != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _scanNotice!,
                key: const ValueKey<String>('sync-scan-notice'),
              ),
            ],
            if (_pairNotice != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _pairNotice!,
                key: const ValueKey<String>('sync-pair-notice'),
              ),
            ],
            for (final DiscoveredDevice device in _discovered) ...<Widget>[
              const Divider(height: 20),
              Text(device.displayName.isEmpty
                  ? device.deviceId
                  : device.displayName),
              Text('${t.syncMachineCodeLabel}: ${device.machineCode}'),
              Text('${t.syncAddressLabel}: ${device.address}:${device.httpPort}'),
              const SizedBox(height: 4),
              FilledButton(
                onPressed: () => _openPairDialog(device: device),
                child: Text(t.syncPairAction),
              ),
            ],
          ]),
          _card(theme, t.syncSectionPeers, <Widget>[
            if (_peers.isEmpty)
              Text(t.syncPeersEmpty)
            else
              for (final SyncPeerRow peer in _peers) ...<Widget>[
                Text(
                  peer.displayName.isEmpty ? peer.id : peer.displayName,
                  style: theme.textTheme.titleSmall,
                ),
                Text('${t.syncMachineCodeLabel}: ${peer.machineCode}'),
                Text(
                  peer.lastSyncAt == 0
                      ? t.syncNeverSynced
                      : _formatTime(peer.lastSyncAt),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    FilledButton(
                      key: ValueKey<String>('sync-now-${peer.id}'),
                      onPressed: _syncingPeerId.isEmpty
                          ? () => _syncPeer(t, peer)
                          : null,
                      child: Text(
                        _syncingPeerId == peer.id
                            ? t.syncSyncing
                            : t.syncSyncNow,
                      ),
                    ),
                    OutlinedButton(
                      key: ValueKey<String>('sync-remove-${peer.id}'),
                      onPressed: () => _removePeer(peer),
                      child: Text(t.syncRemove),
                    ),
                  ],
                ),
                if (_peerNotices[peer.id] != null)
                  Text(
                    _peerNotices[peer.id]!,
                    key: ValueKey<String>('sync-peer-notice-${peer.id}'),
                  ),
                const Divider(height: 24),
              ],
          ]),
          _card(theme, t.syncSectionServer, <Widget>[
            Text(
              _serverRunning ? t.syncServerRunning : t.syncServerStopped,
              key: const ValueKey<String>('sync-server-state'),
            ),
            if (_serverRunning)
              Text('${t.syncServerPort}: $_serverPort'),
            const SizedBox(height: 8),
            SizedBox(
              width: 140,
              child: TextField(
                key: const ValueKey<String>('sync-server-port'),
                controller: _portController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: t.syncServerPort),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                FilledButton(
                  key: const ValueKey<String>('sync-server-toggle'),
                  onPressed: _serverRunning ? _stopServer : _startServer,
                  child: Text(
                    _serverRunning ? t.syncServerOff : t.syncServerOn,
                  ),
                ),
                if (_serverNotice != null)
                  Text(
                    _serverNotice!,
                    key: const ValueKey<String>('sync-server-notice'),
                  ),
              ],
            ),
          ]),
          _card(theme, t.syncSectionConflicts, <Widget>[
            SyncConflictList(rows: _conflicts),
          ]),
        ],
      ),
    );
  }

  /// 顶部概览条：设备 / 口令 / 服务端 / 对端 / 冲突 五项一眼可见。
  ///
  /// 取值**全部来自本页已有 state** —— 不新开 provider、不额外查库，
  /// 所以概览条不会和下面的卡片说出两个不同的数。
  ///
  /// [loading] 时所有取值都显示占位符：此时 `_hasCredential` 等还是初值
  /// `false`，照直渲染会把「还没读到」说成「未设置」。
  Widget _overview(
    AppLocalizations t,
    ThemeData theme, {
    bool loading = false,
  }) {
    final String device = loading || _deviceId.isEmpty ? '—' : _deviceId;
    final String credential = loading
        ? '—'
        : (_hasCredential ? t.syncOverviewReady : t.syncOverviewNotSet);
    final String server = loading
        ? '—'
        : (_serverRunning ? t.syncServerRunning : t.syncServerStopped);
    final String peers = loading ? '—' : '${_peers.length}';
    final String conflicts = loading ? '—' : '${_conflicts.length}';
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: <Widget>[
        _overviewItem(
          keyName: 'sync-overview-device',
          label: t.syncOverviewDevice,
          value: device,
          theme: theme,
        ),
        _overviewItem(
          keyName: 'sync-overview-credential',
          label: t.syncOverviewCredential,
          value: credential,
          theme: theme,
        ),
        _overviewItem(
          keyName: 'sync-overview-server',
          label: t.syncOverviewServer,
          value: server,
          theme: theme,
        ),
        _overviewItem(
          keyName: 'sync-overview-peers',
          label: t.syncOverviewPeers,
          value: peers,
          theme: theme,
        ),
        _overviewItem(
          keyName: 'sync-overview-conflicts',
          label: t.syncOverviewConflicts,
          value: conflicts,
          theme: theme,
        ),
      ],
    );
  }

  /// 概览条的一项：`标签 值`，细边框、圆角走 token。
  Widget _overviewItem({
    required String keyName,
    required String label,
    required String value,
    required ThemeData theme,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(AppTokens.radius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text('$label ', style: theme.textTheme.bodySmall),
          Text(
            value,
            key: ValueKey<String>(keyName),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _card(ThemeData theme, String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }

  /// 同步时刻只做「本地时间、到分钟」的稳定展示，不引 intl 依赖。
  static String _formatTime(int millis) {
    final DateTime time = DateTime.fromMillisecondsSinceEpoch(millis);
    final String two = time.minute.toString().padLeft(2, '0');
    return '${time.year}-${time.month.toString().padLeft(2, '0')}-'
        '${time.day.toString().padLeft(2, '0')} '
        '${time.hour.toString().padLeft(2, '0')}:$two';
  }
}

/// 配对对话框的返回值：校验通过后由页面去调 `PairingService`。
class _PairRequest {
  const _PairRequest({
    required this.host,
    required this.port,
    required this.machineCode,
    required this.password,
  });

  final String host;
  final int port;
  final String machineCode;
  final String password;
}

/// 配对输入框（F4）：对端机器码 + 口令 + 地址。
class _PairDialog extends StatefulWidget {
  const _PairDialog({
    required this.t,
    required this.machineCode,
    required this.address,
  });

  final AppLocalizations t;
  final String machineCode;
  final String address;

  @override
  State<_PairDialog> createState() => _PairDialogState();
}

class _PairDialogState extends State<_PairDialog> {
  late final TextEditingController _machineCodeController =
      TextEditingController(text: widget.machineCode);
  late final TextEditingController _addressController =
      TextEditingController(text: widget.address);
  final TextEditingController _passwordController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _machineCodeController.dispose();
    _addressController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    final AppLocalizations t = widget.t;
    final String machineCode =
        _machineCodeController.text.trim().toUpperCase();
    final String address = _addressController.text.trim();
    if (!kMachineCodePattern.hasMatch(machineCode)) {
      setState(() => _error = t.syncPairBadMachineCode);
      return;
    }
    final int split = address.lastIndexOf(':');
    final String host = split <= 0 ? '' : address.substring(0, split);
    final int port = split <= 0 ? 0 : (int.tryParse(address.substring(split + 1)) ?? 0);
    if (host.isEmpty || port <= 0 || port > 65535) {
      setState(() => _error = t.syncPairUnreachable);
      return;
    }
    Navigator.of(context).pop(
      _PairRequest(
        host: host,
        port: port,
        machineCode: machineCode,
        password: _passwordController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = widget.t;
    return AlertDialog(
      title: Text(t.syncPairTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              key: const ValueKey<String>('sync-pair-code-field'),
              controller: _machineCodeController,
              decoration: InputDecoration(labelText: t.syncPairMachineCode),
            ),
            TextField(
              key: const ValueKey<String>('sync-pair-password-field'),
              controller: _passwordController,
              obscureText: true,
              decoration: InputDecoration(labelText: t.syncPairPassword),
            ),
            TextField(
              key: const ValueKey<String>('sync-pair-address-field'),
              controller: _addressController,
              decoration: InputDecoration(labelText: t.syncAddressLabel),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _error!,
                key: const ValueKey<String>('sync-pair-dialog-error'),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.syncCancel),
        ),
        FilledButton(
          key: const ValueKey<String>('sync-pair-submit'),
          onPressed: _submit,
          child: Text(t.syncPairConfirm),
        ),
      ],
    );
  }
}