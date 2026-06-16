import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'src/app_config.dart';
import 'src/auth_logic.dart';
import 'src/auth_service.dart';
import 'src/board_service.dart';
import 'src/models.dart';
import 'src/provisioning_bridge.dart';
import 'src/provisioning_logic.dart';

void main() {
  runApp(const TantalumMobileApp());
}

class TantalumMobileApp extends StatelessWidget {
  const TantalumMobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xff00856f),
      brightness: Brightness.light,
    );
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xfff6f7f4),
        cardTheme: const CardThemeData(
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
        ),
      ),
      home: const ProvisioningHomePage(),
    );
  }
}

class ProvisioningHomePage extends StatefulWidget {
  const ProvisioningHomePage({super.key});

  @override
  State<ProvisioningHomePage> createState() => _ProvisioningHomePageState();
}

class _ProvisioningHomePageState extends State<ProvisioningHomePage> {
  late final AuthService authService;
  late final BoardService boardService;
  final bridge = const ProvisioningBridge();
  final appLinks = AppLinks();
  final ssidController = TextEditingController();
  final wifiPasswordController = TextEditingController();
  StreamSubscription<Uri>? linkSubscription;
  UserSession? user;
  List<Board> boards = [];
  Board? selectedBoard;
  bool loading = true;
  bool busy = false;
  bool passwordVisible = false;
  String status = 'Checking session...';
  MessageTone tone = MessageTone.info;

  @override
  void initState() {
    super.initState();
    authService = AuthService();
    boardService = BoardService(authService.client);
    unawaited(_bootstrap());
  }

  @override
  void dispose() {
    linkSubscription?.cancel();
    ssidController.dispose();
    wifiPasswordController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    await _attachDeepLinks();
    await _loadSession();
  }

  Future<void> _attachDeepLinks() async {
    linkSubscription = appLinks.uriLinkStream.listen(
      (uri) => unawaited(_handleAuthCallback(uri)),
      onError: (Object error) => _show(error.toString(), MessageTone.error),
    );

    try {
      final initial = await appLinks.getInitialLink();
      if (initial != null) {
        await _handleAuthCallback(initial);
      }
    } catch (_) {
      // The stream still handles runtime links; initial-link failures are non-fatal.
    }
  }

  Future<void> _loadSession() async {
    setState(() {
      loading = true;
      status = 'Checking session...';
      tone = MessageTone.info;
    });

    final currentUser = await authService.currentUser();
    if (!mounted) return;
    if (currentUser == null) {
      setState(() {
        user = null;
        loading = false;
        status =
            'Sign in through the Tantalum web app to provision your boards.';
      });
      return;
    }

    setState(() {
      user = currentUser;
      loading = false;
      status = 'Signed in as ${currentUser.email}.';
      tone = MessageTone.success;
    });
    await _loadBoards();
  }

  Future<void> _loadBoards() async {
    if (user == null) return;
    setState(() {
      busy = true;
      status = 'Loading boards...';
      tone = MessageTone.info;
    });

    try {
      final loadedBoards = await boardService.listBoards();
      if (!mounted) return;
      setState(() {
        boards = loadedBoards;
        selectedBoard = retainSelectedBoard(loadedBoards, selectedBoard);
        status = loadedBoards.isEmpty
            ? 'No cloud boards are registered yet. Add and flash a board from Tantalum IDE first.'
            : 'Choose a board and send WiFi credentials directly from this phone.';
        tone = loadedBoards.isEmpty ? MessageTone.warning : MessageTone.info;
      });
    } catch (error) {
      _show(error.toString(), MessageTone.error);
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> _startWebLogin() async {
    setState(() {
      busy = true;
      status = 'Opening secure web login...';
      tone = MessageTone.info;
    });

    try {
      final loginUri = await authService.createWebLoginUri();
      final launched = await launchUrl(
        loginUri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw StateError('Could not open the web login page.');
      }
      _show(
        'Complete login in your browser, then return here automatically.',
        MessageTone.info,
      );
    } catch (error) {
      _show(error.toString(), MessageTone.error);
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> _handleAuthCallback(Uri uri) async {
    if (!isMobileAuthCallback(uri)) {
      return;
    }

    setState(() {
      busy = true;
      status = 'Completing secure login...';
      tone = MessageTone.info;
    });

    try {
      final session = await authService.completeWebLogin(uri);
      if (!mounted) return;
      setState(() {
        user = session;
        status = 'Signed in as ${session.email}.';
        tone = MessageTone.success;
      });
      await _loadBoards();
    } catch (error) {
      _show(error.toString(), MessageTone.error);
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> _signOut() async {
    setState(() => busy = true);
    try {
      await authService.signOut();
      setState(() {
        user = null;
        boards = [];
        selectedBoard = null;
        status = 'Signed out.';
        tone = MessageTone.info;
      });
    } catch (error) {
      _show(error.toString(), MessageTone.error);
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> _scanBle() async {
    setState(() {
      busy = true;
      status = 'Scanning for Tantalum BLE boards...';
      tone = MessageTone.info;
    });
    try {
      final names = await bridge.scanBle();
      _show(
        names.isEmpty
            ? 'No Tantalum BLE boards found nearby.'
            : 'Found: ${names.join(', ')}.',
        names.isEmpty ? MessageTone.warning : MessageTone.success,
      );
    } catch (error) {
      _show(error.toString(), MessageTone.error);
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> _provisionSelectedBoard() async {
    final board = selectedBoard;
    if (board == null) {
      _show('Choose a board first.', MessageTone.warning);
      return;
    }

    final wifiError = validateWifiCredentials(
      ssid: ssidController.text,
      password: wifiPasswordController.text,
    );
    if (wifiError != null) {
      _show(wifiError, MessageTone.warning);
      return;
    }

    final mode = provisioningModeForBoard(board);
    setState(() {
      busy = true;
      status = mode == ProvisioningMode.ble
          ? 'Opening BLE provisioning on ${board.name}...'
          : 'Opening SoftAP provisioning on ${board.name}...';
      tone = MessageTone.info;
    });

    try {
      final provisioning = await boardService.requestProvisioning(board, mode);
      if (mode == ProvisioningMode.ble) {
        await bridge.provisionBle(
          serviceName: provisioning.serviceName,
          pop: provisioning.pop,
          ssid: ssidController.text.trim(),
          password: wifiPasswordController.text,
        );
      } else {
        await bridge.provisionSoftAp(
          serviceName: provisioning.serviceName,
          pop: provisioning.pop,
          ssid: ssidController.text.trim(),
          password: wifiPasswordController.text,
        );
      }

      wifiPasswordController.clear();
      _show(
        'WiFi credentials were sent directly to ${board.name}.',
        MessageTone.success,
      );
      await _loadBoards();
    } catch (error) {
      _show(error.toString(), MessageTone.error);
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  void _show(String message, MessageTone messageTone) {
    if (!mounted) return;
    setState(() {
      status = cleanError(message);
      tone = messageTone;
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeUser = user;
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConfig.appName),
        actions: [
          if (activeUser != null)
            IconButton(
              tooltip: 'Refresh boards',
              onPressed: busy ? null : _loadBoards,
              icon: const Icon(Icons.refresh),
            ),
          if (activeUser != null)
            IconButton(
              tooltip: 'Sign out',
              onPressed: busy ? null : _signOut,
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _StatusBanner(message: status, tone: tone),
                const SizedBox(height: 16),
                if (loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (activeUser == null)
                  _LoginPanel(busy: busy, onLogin: _startWebLogin)
                else
                  _ProvisioningPanel(
                    boards: boards,
                    selectedBoard: selectedBoard,
                    busy: busy,
                    ssidController: ssidController,
                    wifiPasswordController: wifiPasswordController,
                    passwordVisible: passwordVisible,
                    onPasswordVisibilityChanged: () {
                      setState(() => passwordVisible = !passwordVisible);
                    },
                    onBoardChanged: (board) =>
                        setState(() => selectedBoard = board),
                    onProvision: _provisionSelectedBoard,
                    onScanBle: _scanBle,
                  ),
                SizedBox(height: constraints.maxHeight < 700 ? 20 : 32),
              ],
            );
          },
        ),
      ),
    );
  }
}

enum MessageTone { info, success, warning, error }

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.message, required this.tone});

  final String message;
  final MessageTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = switch (tone) {
      MessageTone.success => (
        bg: const Color(0xffe7f6ef),
        fg: const Color(0xff0c6245),
        icon: Icons.check_circle,
      ),
      MessageTone.warning => (
        bg: const Color(0xfffff7df),
        fg: const Color(0xff795100),
        icon: Icons.info,
      ),
      MessageTone.error => (
        bg: const Color(0xffffece8),
        fg: const Color(0xff963528),
        icon: Icons.error,
      ),
      MessageTone.info => (
        bg: const Color(0xffeaf2ff),
        fg: const Color(0xff164f86),
        icon: Icons.info,
      ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.fg.withValues(alpha: 0.18)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(colors.icon, color: colors.fg, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: colors.fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoginPanel extends StatelessWidget {
  const _LoginPanel({required this.busy, required this.onLogin});

  final bool busy;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Secure Web Login',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Use your existing Tantalum web session. The app receives a short-lived one-time grant, then creates its own Appwrite session.',
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: busy ? null : onLogin,
              icon: const Icon(Icons.open_in_browser),
              label: Text(busy ? 'Opening...' : 'Continue in browser'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProvisioningPanel extends StatelessWidget {
  const _ProvisioningPanel({
    required this.boards,
    required this.selectedBoard,
    required this.busy,
    required this.ssidController,
    required this.wifiPasswordController,
    required this.passwordVisible,
    required this.onPasswordVisibilityChanged,
    required this.onBoardChanged,
    required this.onProvision,
    required this.onScanBle,
  });

  final List<Board> boards;
  final Board? selectedBoard;
  final bool busy;
  final TextEditingController ssidController;
  final TextEditingController wifiPasswordController;
  final bool passwordVisible;
  final VoidCallback onPasswordVisibilityChanged;
  final ValueChanged<Board?> onBoardChanged;
  final VoidCallback onProvision;
  final VoidCallback onScanBle;

  @override
  Widget build(BuildContext context) {
    final board = selectedBoard;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'WiFi Provisioning',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Scan BLE',
                  onPressed: busy ? null : onScanBle,
                  icon: const Icon(Icons.bluetooth_searching),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<Board>(
              initialValue: board,
              isExpanded: true,
              items: boards
                  .map(
                    (entry) => DropdownMenuItem(
                      value: entry,
                      child: _BoardDropdownLabel(board: entry),
                    ),
                  )
                  .toList(),
              selectedItemBuilder: (context) => boards
                  .map((entry) => _BoardDropdownLabel(board: entry))
                  .toList(),
              onChanged: busy ? null : onBoardChanged,
              decoration: const InputDecoration(
                labelText: 'Board',
                prefixIcon: Icon(Icons.developer_board),
              ),
            ),
            const SizedBox(height: 12),
            if (board != null) _BoardSummary(board: board),
            const SizedBox(height: 12),
            TextField(
              controller: ssidController,
              enabled: !busy,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'WiFi name',
                prefixIcon: Icon(Icons.wifi),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: wifiPasswordController,
              enabled: !busy,
              obscureText: !passwordVisible,
              decoration: InputDecoration(
                labelText: 'WiFi password',
                prefixIcon: const Icon(Icons.lock),
                suffixIcon: IconButton(
                  tooltip: passwordVisible ? 'Hide password' : 'Show password',
                  onPressed: onPasswordVisibilityChanged,
                  icon: Icon(
                    passwordVisible ? Icons.visibility_off : Icons.visibility,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: busy || board == null ? null : onProvision,
              icon: const Icon(Icons.send),
              label: Text(busy ? 'Working...' : 'Send to board'),
            ),
          ],
        ),
      ),
    );
  }
}

class _BoardDropdownLabel extends StatelessWidget {
  const _BoardDropdownLabel({required this.board});

  final Board board;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        '${board.name} (${board.boardType})',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        softWrap: false,
      ),
    );
  }
}

class _BoardSummary extends StatelessWidget {
  const _BoardSummary({required this.board});

  final Board board;

  @override
  Widget build(BuildContext context) {
    final mode = provisioningModeForBoard(board);
    final status = effectiveBoardStatus(board);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xffffffff),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xffdfe5df)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Chip(icon: Icons.memory, label: board.boardType),
            _Chip(
              icon: mode == ProvisioningMode.ble
                  ? Icons.bluetooth
                  : Icons.wifi_tethering,
              label: mode.label,
            ),
            _Chip(icon: Icons.radio_button_checked, label: status),
            if (board.runtimeVersion.isNotEmpty)
              _Chip(icon: Icons.system_update_alt, label: board.runtimeVersion),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xffedf2ed),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: const Color(0xff36554b)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
        ],
      ),
    );
  }
}
