// =============================================================================
// 移动端「同步」tab（B69 W3-C2）
// =============================================================================
// 三件事：扫描局域网里的电脑 / 用机器码 + 口令配对 / 立即做一次双向增量同步。
//
// 三件事全部经构造函数注入：扫描函数、配对函数、同步函数、已配对设备读取。
// 生产默认走 `providers.dart` 里的真实实现（`syncDeviceScannerProvider` /
// `pairingServiceProvider` / `syncEngineProvider` / `peerStoreProvider`）；
// 测试注入假实现 ⇒ 不真的发 UDP 广播、不真的连 41338（派工书 §7 硬要求）。
//
// 状态全部留在本 State：不往 `providers.dart` 加 provider（那是 C1 的写集），
// 也不 import 桌面端的 `pages/sync_page.dart`（同样是 C1 的写集）。
//
// 布局纪律：整页一个 ListView，卡片与按钮都用内在高度，不写死高度
// ⇒ 411 dp × 200% 字号下不出 `RenderFlex overflowed`。
//
// 失败文案纪律：任何异常都不把 `toString()` 怼到界面上，先归类成
// `_PairFailure` 之类的枚举，再在 build 里换成 `mobile_strings.dart` 的中/英文案。
// =============================================================================

import 'dart:async';

import 'package:core_sync/core_sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_scope.dart';
import '../providers.dart';
import 'mobile_strings.dart';

/// 扫描注入点（形状与 `SyncDeviceScanner` 逐字相同，测试可直接传闭包）。
typedef MobileSyncScanner = Future<List<DiscoveredDevice>> Function({
  Duration? timeout,
});

/// 配对注入点。
typedef MobileSyncPairer = Future<PairOutcome> Function({
  required String host,
  required int port,
  required String machineCode,
  required String password,
  required String displayName,
});

/// 同步注入点。
typedef MobileSyncRunner = Future<SyncRunResult> Function(SyncPeerRow peer);

/// 已配对设备读取注入点。
typedef MobilePeerReader = Future<List<SyncPeerRow>> Function();

/// 机器码规范化：去掉分组符与空白，转大写。
String normalizeMobileMachineCode(String raw) =>
    raw.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();

/// 机器码格式校验：16 位 base32（`A-Z` + `2-7`），分组符可有可无。
bool isValidMobileMachineCode(String raw) =>
    RegExp(r'^[A-Z2-7]{16}$').hasMatch(normalizeMobileMachineCode(raw));

/// 状态行用的时钟文案（`HH:mm`）。
String mobileSyncClock(DateTime time) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(time.hour)}:${two(time.minute)}';
}

/// 配对失败的归类；界面文案由 [MobileSyncStrings] 决定（中英各一套）。
enum _PairFailure { noDevice, format, machineCode, password, version, offline, other }

/// 移动端「同步」tab。
class MobileSyncTab extends ConsumerStatefulWidget {
  /// 构造。四个注入点默认 `null` ⇒ 走 `providers.dart` 的真实实现。
  const MobileSyncTab({
    super.key,
    this.scan,
    this.pair,
    this.runSync,
    this.listPeers,
  });

  /// 局域网扫描（默认 `discoverLanDevices`）。
  final MobileSyncScanner? scan;

  /// 配对（默认 `PairingService.pairWithPeer`）。
  final MobileSyncPairer? pair;

  /// 立即同步（默认 `SyncEngine.syncWithPeer`）。
  final MobileSyncRunner? runSync;

  /// 已配对设备（默认 `PeerStore.listPeers`）。
  final MobilePeerReader? listPeers;

  @override
  ConsumerState<MobileSyncTab> createState() => _MobileSyncTabState();
}

class _MobileSyncTabState extends ConsumerState<MobileSyncTab> {
  final TextEditingController _machineCode = TextEditingController();
  final TextEditingController _password = TextEditingController();

  List<SyncPeerRow> _peers = const <SyncPeerRow>[];
  List<DiscoveredDevice> _devices = const <DiscoveredDevice>[];
  DiscoveredDevice? _selectedDevice;
  String? _selectedPeerId;

  bool _scanning = false;
  bool _scanDone = false;
  bool _scanFailed = false;
  bool _pairing = false;
  bool _syncing = false;
  bool _syncFailed = false;

  _PairFailure? _pairFailure;

  DateTime? _lastSyncAt;
  int _lastApplied = 0;

  @override
  void initState() {
    super.initState();
    // provider 读取放在首帧之后：initState 里同步读 provider 会在
    // `ProviderScope` 尚未挂好时抛错。
    Future<void>.microtask(_loadPeers);
  }

  @override
  void dispose() {
    _machineCode.dispose();
    _password.dispose();
    super.dispose();
  }

  // --- 数据 -----------------------------------------------------------------

  Future<List<SyncPeerRow>> _readPeers() {
    final MobilePeerReader? injected = widget.listPeers;
    if (injected != null) {
      return injected();
    }
    return ref.read(peerStoreProvider).listPeers();
  }

  Future<void> _loadPeers() async {
    try {
      final List<SyncPeerRow> peers = await _readPeers();
      if (!mounted) {
        return;
      }
      setState(() {
        _peers = peers;
        if (_selectedPeerId == null && peers.isNotEmpty) {
          _selectedPeerId = peers.first.id;
        }
      });
    } on Object {
      // 读不到已配对设备（断网 / 库还没准备好）不能让页面炸：按空列表渲染，
      // 用户仍然可以扫描与配对（F8 离线可用）。
      if (!mounted) {
        return;
      }
      setState(() => _peers = const <SyncPeerRow>[]);
    }
  }

  SyncPeerRow? get _selectedPeer {
    for (final SyncPeerRow peer in _peers) {
      if (peer.id == _selectedPeerId) {
        return peer;
      }
    }
    return _peers.isEmpty ? null : _peers.first;
  }

  // --- 扫描 -----------------------------------------------------------------

  Future<void> _scanLan() async {
    if (_scanning) {
      return;
    }
    final MobileSyncScanner scanner =
        widget.scan ?? ref.read(syncDeviceScannerProvider);
    setState(() {
      _scanning = true;
      _scanDone = false;
      _scanFailed = false;
    });
    try {
      final List<DiscoveredDevice> found = await scanner(
        timeout: const Duration(milliseconds: defaultDiscoveryTimeoutMs),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _scanning = false;
        _scanDone = true;
        _devices = found;
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _scanning = false;
        _scanDone = true;
        _scanFailed = true;
        _devices = const <DiscoveredDevice>[];
      });
    }
  }

  // --- 配对 -----------------------------------------------------------------

  Future<PairOutcome> _defaultPair({
    required String host,
    required int port,
    required String machineCode,
    required String password,
    required String displayName,
  }) {
    return ref.read(pairingServiceProvider).pairWithPeer(
          host: host,
          port: port,
          machineCode: machineCode,
          password: password,
          displayName: displayName,
        );
  }

  _PairFailure _mapPairError(Object error) {
    if (error is PairingException) {
      switch (error.code) {
        case SyncErrorCodes.badMachineCode:
          return _PairFailure.machineCode;
        case SyncErrorCodes.badPassword:
          return _PairFailure.password;
        case SyncErrorCodes.badVersion:
          return _PairFailure.version;
      }
      return _PairFailure.other;
    }
    if (error is SyncTimeoutException || error is SyncTransportException) {
      return _PairFailure.offline;
    }
    return _PairFailure.other;
  }

  Future<void> _pair() async {
    if (_pairing) {
      return;
    }
    // 格式校验先于「有没有选设备」：机器码本身非法时，用户看到的应该是
    // 「机器码应为 16 位」而不是「先选一台设备」。
    if (!isValidMobileMachineCode(_machineCode.text)) {
      setState(() => _pairFailure = _PairFailure.format);
      return;
    }
    final DiscoveredDevice? device = _selectedDevice;
    if (device == null) {
      setState(() => _pairFailure = _PairFailure.noDevice);
      return;
    }
    final MobileSyncPairer pairer = widget.pair ?? _defaultPair;
    setState(() {
      _pairing = true;
      _pairFailure = null;
    });
    try {
      final PairOutcome outcome = await pairer(
        host: device.address,
        port: device.httpPort,
        machineCode: normalizeMobileMachineCode(_machineCode.text),
        password: _password.text,
        displayName: device.displayName.isEmpty
            ? device.machineCode
            : device.displayName,
      );
      await _loadPeers();
      if (!mounted) {
        return;
      }
      setState(() {
        _pairing = false;
        _selectedPeerId = outcome.peer.id;
      });
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _pairing = false;
        _pairFailure = _mapPairError(error);
      });
    }
  }

  // --- 同步 -----------------------------------------------------------------

  Future<SyncRunResult> _defaultSync(SyncPeerRow peer) {
    return ref.read(syncEngineProvider).syncWithPeer(peer);
  }

  Future<void> _syncNow() async {
    final SyncPeerRow? peer = _selectedPeer;
    if (_syncing || peer == null) {
      return;
    }
    final MobileSyncRunner runner = widget.runSync ?? _defaultSync;
    setState(() {
      _syncing = true;
      _syncFailed = false;
    });
    try {
      final SyncRunResult result = await runner(peer);
      if (!mounted) {
        return;
      }
      setState(() {
        _syncing = false;
        _lastSyncAt = DateTime.now();
        _lastApplied = result.applied;
      });
      await _loadPeers();
    } on Object {
      // 对端离线 / 传输失败：只标失败，页面结构不变（F8）。
      if (!mounted) {
        return;
      }
      setState(() {
        _syncing = false;
        _syncFailed = true;
      });
    }
  }

  // --- 渲染 -----------------------------------------------------------------

  String _pairFailureText(AppLocalizations t, _PairFailure failure) {
    return switch (failure) {
      _PairFailure.noDevice => t.mobileSyncPickDevice,
      _PairFailure.format => t.mobileSyncBadMachineCode,
      _PairFailure.machineCode => t.mobileSyncPairBadMachineCode,
      _PairFailure.password => t.mobileSyncPairBadPassword,
      _PairFailure.version => t.mobileSyncPairBadVersion,
      _PairFailure.offline => t.mobileSyncPairOffline,
      _PairFailure.other => t.mobileSyncPairFailed,
    };
  }

  String _lastSyncText(AppLocalizations t, SyncPeerRow peer) {
    final DateTime? local = _lastSyncAt;
    if (local != null) {
      return t.mobileSyncLastSync(mobileSyncClock(local));
    }
    if (peer.lastSyncAt > 0) {
      return t.mobileSyncLastSync(
        mobileSyncClock(DateTime.fromMillisecondsSinceEpoch(peer.lastSyncAt)),
      );
    }
    return t.mobileSyncNeverSynced;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    final SyncPeerRow? peer = _selectedPeer;
    final _PairFailure? pairFailure = _pairFailure;

    return ListView(
      key: const ValueKey<String>('mobile-sync-page'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: <Widget>[
        Text(t.mobileSyncTitle, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(t.mobileSyncSubtitle, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            key: const ValueKey<String>('mobile-sync-scan'),
            onPressed: _scanning ? null : _scanLan,
            icon: const Icon(Icons.wifi_find),
            label: Text(_scanning ? t.mobileSyncScanning : t.mobileSyncScan),
          ),
        ),
        if (_scanning) ...<Widget>[
          const SizedBox(height: 12),
          const LinearProgressIndicator(
            key: ValueKey<String>('mobile-sync-scan-progress'),
          ),
        ],
        if (_scanFailed) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            t.mobileSyncScanFailed,
            key: const ValueKey<String>('mobile-sync-scan-error'),
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.error),
          ),
        ],
        if (_scanDone && !_scanFailed && _devices.isEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            t.mobileSyncScanEmpty,
            key: const ValueKey<String>('mobile-sync-empty'),
            style: theme.textTheme.bodyMedium,
          ),
        ],
        for (final DiscoveredDevice device in _devices)
          Card(
            key: ValueKey<String>('mobile-sync-device-${device.deviceId}'),
            margin: const EdgeInsets.only(top: 8),
            child: ListTile(
              onTap: () => setState(() {
                _selectedDevice = device;
                _machineCode.text = device.machineCode;
              }),
              title: Text(
                device.displayName.isEmpty
                    ? device.machineCode
                    : device.displayName,
              ),
              subtitle: Text(
                t.mobileSyncDeviceLine(
                  device.machineCode,
                  '${device.address}:${device.httpPort}',
                ),
              ),
              trailing: Icon(
                _selectedDevice?.deviceId == device.deviceId
                    ? Icons.check_circle
                    : Icons.chevron_right,
              ),
            ),
          ),
        const Divider(height: 28),
        Text(t.mobileSyncPairTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey<String>('mobile-sync-machine-code'),
          controller: _machineCode,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: t.mobileSyncMachineCodeLabel,
            hintText: 'ABCD-EFGH-IJKL-MNOP',
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey<String>('mobile-sync-password'),
          controller: _password,
          obscureText: true,
          decoration: InputDecoration(
            labelText: t.mobileSyncPasswordLabel,
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            key: const ValueKey<String>('mobile-sync-pair'),
            onPressed: _pairing ? null : _pair,
            child: Text(_pairing ? t.mobileSyncPairing : t.mobileSyncPair),
          ),
        ),
        if (pairFailure != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _pairFailureText(t, pairFailure),
            key: const ValueKey<String>('mobile-sync-pair-error'),
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.error),
          ),
        ],
        const Divider(height: 28),
        Text(t.mobileSyncPeersTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        if (_peers.isEmpty)
          Text(
            t.mobileSyncPeersEmpty,
            key: const ValueKey<String>('mobile-sync-peers-empty'),
            style: theme.textTheme.bodyMedium,
          )
        else
          for (final SyncPeerRow row in _peers)
            Card(
              key: ValueKey<String>('mobile-sync-peer-${row.id}'),
              margin: const EdgeInsets.only(top: 8),
              child: ListTile(
                onTap: () => setState(() => _selectedPeerId = row.id),
                leading: Icon(
                  row.id == peer?.id
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                title: Text(
                  row.displayName.isEmpty
                      ? t.mobileSyncUnnamedPeer
                      : row.displayName,
                ),
                subtitle: Text(
                  t.mobileSyncPeerLine(
                    row.machineCode,
                    _lastSyncText(t, row),
                  ),
                ),
              ),
            ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            key: const ValueKey<String>('mobile-sync-now'),
            onPressed: (_syncing || peer == null) ? null : _syncNow,
            icon: const Icon(Icons.sync),
            label: Text(_syncing ? t.mobileSyncSyncing : t.mobileSyncSyncNow),
          ),
        ),
        if (peer != null) ...<Widget>[
          const SizedBox(height: 12),
          Card(
            key: const ValueKey<String>('mobile-sync-status'),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    t.mobileSyncPeerLine(
                      peer.displayName.isEmpty
                          ? t.mobileSyncUnnamedPeer
                          : peer.displayName,
                      peer.machineCode,
                    ),
                    key: const ValueKey<String>('mobile-sync-status-peer'),
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _lastSyncText(t, peer),
                    key: const ValueKey<String>('mobile-sync-status-last'),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.mobileSyncApplied(_lastApplied),
                    key: const ValueKey<String>('mobile-sync-status-applied'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_syncFailed) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            t.mobileSyncSyncFailed,
            key: const ValueKey<String>('mobile-sync-error'),
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.error),
          ),
        ],
      ],
    );
  }
}