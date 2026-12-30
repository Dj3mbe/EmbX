import 'dart:async';

import 'package:custom_tv_text_field/custom_tv_text_field.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:embx_design/embx_design.dart';
import 'package:server_core/server_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../l10n/app_localizations.dart';
import '../../util/error_message.dart';
import '../../../auth/models/login_state.dart';
import '../../../auth/models/server.dart';
import '../../../auth/repositories/auth_repository.dart';
import '../../../auth/repositories/server_repository.dart';
import '../../../auth/repositories/server_user_repository.dart';
import '../../../auth/repositories/session_repository.dart';
import '../../../auth/store/authentication_store.dart';
import '../../../auth/store/client_certificate_store.dart';
import '../../../data/services/media_server_client_factory.dart';
import '../../../data/services/pin_guard.dart';
import '../../../data/services/server_pin_service.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../../util/pin_code_util.dart';
import '../../../util/platform_detection.dart';
import '../../../util/server_url.dart';
import '../../../util/web_diagnostics_failure.dart';
import '../../navigation/destinations.dart';
import '../../widgets/allow_self_signed_dialog.dart';
import '../../widgets/client_certificate_dialog.dart';
import '../../widgets/embx_spinner.dart';
import '../../widgets/login_scaffold.dart';
import '../../widgets/pin_entry_dialog.dart';

final _kAccent = AppColorScheme.accent;

/// Asks for the PIN after a sign in when the user set one. A sign in that
/// proved who this is clears a forgotten PIN instead of asking for it again,
/// otherwise Forgot PIN would lead right back to the same prompt.
@visibleForTesting
Future<bool> passesPinCheckAfterSignIn({
  required PinCodeUtil pinUtil,
  required bool forgotPin,
  required bool canResetPin,
  required Future<bool> Function(VoidCallback onForgotPin) askForPin,
  Future<bool> Function()? resetPin,
}) async {
  if (!pinUtil.isPinEnabled) return true;
  var forgot = forgotPin;
  if (!forgot || !canResetPin) {
    if (await askForPin(() => forgot = true)) return true;
    if (!forgot || !canResetPin) return false;
  }
  if (resetPin != null) return resetPin();
  await pinUtil.removePin();
  return true;
}

class LoginScreen extends StatefulWidget {
  final String serverId;
  final String? prefillUsername;
  final bool hasPassword;

  /// Set when the user list had nobody to show and sent us straight here, so
  /// going back to it would only bounce back to this screen.
  final bool backToServerList;

  /// Set when Forgot PIN sent us here, so signing in clears the PIN instead of
  /// asking for it again.
  final bool resetPin;

  const LoginScreen({
    super.key,
    required this.serverId,
    this.prefillUsername,
    this.hasPassword = true,
    this.backToServerList = false,
    this.resetPin = false,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _serverRepo = GetIt.instance<ServerRepository>();
  final _authRepo = GetIt.instance<AuthRepository>();
  final _sessionRepo = GetIt.instance<SessionRepository>();
  final _clientFactory = GetIt.instance<MediaServerClientFactory>();
  final _userPreferences = GetIt.instance<UserPreferences>();

  final _usernameFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _usernameTvFieldKey = GlobalKey<CustomTVTextFieldState>();
  final _passwordTvFieldKey = GlobalKey<CustomTVTextFieldState>();
  final _signInFocus = FocusNode();
  final _backFocus = FocusNode();
  final _allowCertFocus = FocusNode();
  final _clientCertFocus = FocusNode();

  Server? _server;
  MediaServerClient? _client;
  bool _isLoading = false;
  String? _errorMessage;

  /// Set when Forgot PIN could not clear the PIN on the server, which is not
  /// the same as having typed it wrong.
  bool _pinResetRefused = false;
  bool _untrustedCertificate = false;
  bool _clientCertificateRequired = false;
  List<String> _recentUsernames = const [];

  bool _tvKeyboardVisible = false;

  bool get _hasUsername => widget.prefillUsername != null;
  bool get _hasPassword => widget.hasPassword;
  bool get _isEmbx => ThemeRegistry.active.id == ThemeRegistry.embxId;

  Color _loginForeground(double alpha) {
    return (_isEmbx ? Colors.white : AppColorScheme.onSurface).withValues(
      alpha: alpha,
    );
  }

  Color get _loginForegroundSolid {
    return _isEmbx ? Colors.white : AppColorScheme.onSurface;
  }

  Color get _loginErrorColor {
    return _isEmbx
        ? const Color(0xFFef4444)
        : AppColorScheme.statusRequested;
  }

  @override
  void initState() {
    super.initState();
    if (widget.prefillUsername != null) {
      _usernameController.text = widget.prefillUsername!;
    }
    _setupFocusHandlers();
    _loadRecentUsernames();
    _initServer();
  }

  /// Names that signed in on this server before, freshest first, offered as
  /// keyboard chips so a returning user never types theirs again.
  void _loadRecentUsernames() {
    final users = GetIt.instance<AuthenticationStore>()
        .getUsers(widget.serverId)
      ..sort((a, b) => b.lastUsed.compareTo(a.lastUsed));
    _recentUsernames = [for (final user in users) user.name];
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    _signInFocus.dispose();
    _backFocus.dispose();
    _allowCertFocus.dispose();
    _clientCertFocus.dispose();
    super.dispose();
  }

  void _setupFocusHandlers() {
    _usernameFocus.onKeyEvent = (node, event) {
      if (_handleTvFieldOpen(event, _usernameFocus)) {
        return KeyEventResult.handled;
      }
      return _verticalNav(
        event,
        down: _hasPassword ? _passwordFocus : _signInFocus,
      );
    };
    _passwordFocus.onKeyEvent = (node, event) {
      if (_handleTvFieldOpen(event, _passwordFocus)) {
        return KeyEventResult.handled;
      }
      return _verticalNav(
        event,
        up: _hasUsername ? null : _usernameFocus,
        down: _signInFocus,
      );
    };
  }

  bool _handleTvFieldOpen(KeyEvent event, FocusNode focusNode) {
    if (!PlatformDetection.isTV || _isLoading) return false;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (event.logicalKey.isBackKey) {
      final tvFieldKey = focusNode == _usernameFocus
          ? _usernameTvFieldKey
          : _passwordTvFieldKey;
      if (event is KeyDownEvent &&
          (tvFieldKey.currentState?.isKeyboardVisible ?? false)) {
        tvFieldKey.currentState?.closeKeyboard();
        focusNode.requestFocus();
        return true;
      }
      return false;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.select) {
      if (!focusNode.hasFocus) focusNode.requestFocus();
      if (focusNode == _usernameFocus) {
        _usernameTvFieldKey.currentState?.openKeyboard();
      } else if (focusNode == _passwordFocus) {
        _passwordTvFieldKey.currentState?.openKeyboard();
      }
      return true;
    }
    return false;
  }

  void _handleTvKeyboardVisibility(
    bool visible,
    GlobalKey<CustomTVTextFieldState> fieldKey,
  ) {
    if (_tvKeyboardVisible != visible) {
      setState(() {
        _tvKeyboardVisible = visible;
      });
    }
    if (!visible) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final fieldContext = fieldKey.currentContext;
      if (fieldContext == null || !mounted) return;
      Scrollable.ensureVisible(
        fieldContext,
        alignment: 0.12,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  KeyEventResult _verticalNav(
    KeyEvent event, {
    FocusNode? up,
    FocusNode? down,
  }) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp && up != null) {
      up.requestFocus();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown && down != null) {
      down.requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _initServer() async {
    await _serverRepo.loadStoredServers();
    final stored = _serverRepo.getServer(widget.serverId);
    if (stored == null) {
      if (mounted) context.go(Destinations.serverSelect);
      return;
    }
    final server = stored;
    final client = _clientFactory.getClient(
      serverId: server.id,
      serverType: server.serverType,
      baseUrl: server.address,
    );

    if (mounted) {
      setState(() {
        _server = server;
        _client = client;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusCredentialEntry();
      });
    }
  }

  void _focusCredentialEntry() {
    if (_hasUsername) {
      (_hasPassword ? _passwordFocus : _signInFocus).requestFocus();
      return;
    }
    _usernameFocus.requestFocus();
  }

  void _navigateBack() {
    final server = _server;
    if (server == null || widget.backToServerList) {
      context.go(Destinations.serverSelect);
      return;
    }
    context.go('${Destinations.server}?serverId=${server.id}');
  }

  void _showUntrustedCertificate() {
    setState(() {
      _isLoading = false;
      _untrustedCertificate = true;
      _errorMessage = AppLocalizations.of(context).untrustedServerCertificate;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _allowCertFocus.requestFocus();
    });
  }

  Future<void> _allowSelfSignedAndRetry() async {
    if (!await confirmAllowSelfSignedCertificates(context) || !mounted) return;
    await _retrySignIn();
  }

  Future<void> _retrySignIn() async {
    setState(() {
      _errorMessage = null;
      _untrustedCertificate = false;
      _clientCertificateRequired = false;
    });
    await _login();
  }

  Future<void> _showClientCertificateRequired() async {
    final l10n = AppLocalizations.of(context);
    final host = Uri.tryParse(_server?.address ?? '')?.host ?? '';
    final stored = await GetIt.instance<ClientCertificateStore>().get(host);
    if (!mounted) return;
    final expired = stored != null && stored.notAfter.isBefore(DateTime.now());
    setState(() {
      _isLoading = false;
      _clientCertificateRequired = true;
      _errorMessage = expired
          ? l10n.clientCertExpired(
              MaterialLocalizations.of(
                context,
              ).formatMediumDate(stored.notAfter.toLocal()),
            )
          : l10n.clientCertRequired;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _clientCertFocus.requestFocus();
    });
  }

  Future<void> _importClientCertAndLogin() async {
    final server = _server;
    if (server == null) return;
    final saved = await showClientCertificateDialog(
      context: context,
      host: Uri.tryParse(server.address)?.host ?? server.address,
    );
    if (saved == null || !mounted) return;
    await _retrySignIn();
  }

  void _finishLoginWithError(String message) {
    setState(() {
      _isLoading = false;
      _errorMessage = message;
    });

    if (!PlatformDetection.isTV) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      (_hasPassword ? _passwordFocus : _signInFocus).requestFocus();
    });
  }

  bool _maybeOpenWebDiagnosticsForFailure({
    required String? targetUrl,
    String? errorType,
    int? statusCode,
    String? message,
  }) {
    if (!PlatformDetection.isWeb || !mounted) {
      return false;
    }

    final reason = inferWebDiagnosticsFailureReason(
      pageUri: Uri.base,
      targetUrl: targetUrl,
      errorType: errorType,
      statusCode: statusCode,
      message: message,
    );
    if (reason == null) {
      return false;
    }

    context.go(
      Destinations.webDiagnosticsRoute(
        reason: webDiagnosticsFailureReasonToQuery(reason),
        targetUrl: targetUrl,
        detail: message,
      ),
    );
    return true;
  }

  Future<bool> _passesPinCheck(
    String userId, {
    required bool canResetPin,
  }) async {
    final serverId = _server?.id;
    final guard = PinGuard.forAccount(
      store: GetIt.instance<PreferenceStore>(),
      service: GetIt.instance<ServerPinService>(),
      userId: userId,
      server: _server,
      accessToken: serverId == null
          ? null
          : GetIt.instance<ServerUserRepository>()
                .getStoredServerUsers(serverId)
                .where((stored) => stored.id == userId)
                .map((stored) => stored.accessToken)
                .firstOrNull,
    );
    _pinResetRefused = false;
    // A device that has not seen this user's PIN learns of it here.
    await guard.refresh();
    if (!mounted) return false;
    return passesPinCheckAfterSignIn(
      pinUtil: guard.pin,
      forgotPin: widget.resetPin,
      canResetPin: canResetPin,
      resetPin: () async {
        final cleared = await guard.resetForgotten(userId);
        if (!cleared) _pinResetRefused = true;
        return cleared;
      },
      askForPin: (onForgotPin) => PinEntryDialog.show(
        context,
        mode: PinEntryMode.verify,
        onVerifyAsync: guard.verify,
        onForgotPin: onForgotPin,
      ),
    );
  }

  Future<void> _login() async {
    // The sign in button goes dead once this is running, but the flag only
    // reaches it on the next build, and the password field submits straight
    // here, so one remote select can sign in twice.
    if (_isLoading) return;
    final username = _usernameController.text.trim();
    if (username.isEmpty || _client == null || _server == null) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _untrustedCertificate = false;
      _clientCertificateRequired = false;
    });

    try {
      final result = await _authRepo.authenticate(
        client: _client!,
        serverId: _server!.id,
        username: username,
        password: _passwordController.text,
      );

      if (!mounted) return;

      final l10n = AppLocalizations.of(context);
      switch (result) {
        case Authenticated():
          final switched = await _sessionRepo.switchCurrentSession(
            serverId: result.serverId,
            userId: result.userId,
          );
          if (!mounted) return;
          if (switched) {
            final passed = await _passesPinCheck(
              result.userId,
              canResetPin: _passwordController.text.isNotEmpty,
            );
            if (!passed) {
              if (mounted && _pinResetRefused) {
                _finishLoginWithError(l10n.pinResetFailed);
                return;
              }
              // Lands back on a screen that has to take another attempt.
              if (mounted) {
                setState(() => _isLoading = false);
                context.go('${Destinations.login}?serverId=${_server!.id}');
              }
              return;
            }

            if (mounted) context.go(Destinations.home);
            return;
          }
          _finishLoginWithError(l10n.loginFailed);
        case ApiClientError(:final error, :final errorType, :final statusCode):
          if (_maybeOpenWebDiagnosticsForFailure(
            targetUrl: _server?.address,
            errorType: errorType,
            statusCode: statusCode,
            message: error,
          )) {
            // Returns without reporting an error, so nothing else clears this.
            setState(() => _isLoading = false);
            return;
          }
          _finishLoginWithError(error);
        case SignInForbidden():
          _finishLoginWithError(l10n.loginForbidden);
        case ServerUnavailable():
          _finishLoginWithError(l10n.serverUnavailable);
        case UntrustedCertificate():
          _showUntrustedCertificate();
        case ClientCertificateRequired():
          unawaited(_showClientCertificateRequired());
        default:
          _finishLoginWithError(l10n.loginFailed);
      }
    } catch (_) {
      if (!mounted) return;
      _finishLoginWithError(AppLocalizations.of(context).loginFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_server == null) {
      return SignInBackScope(
        onBack: _navigateBack,
        child: const Scaffold(body: Center(child: EmbxSpinner())),
      );
    }

    final l10n = AppLocalizations.of(context);
    if (PlatformDetection.useMobileUi) return _buildPhone(l10n, _server!);

    return SignInBackScope(
      onBack: _navigateBack,
      child: LoginScaffold(
        maxWidth: 600,
        header: Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Image.asset('assets/images/logo_and_text.png', height: 64),
        ),
        footer: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: PlatformDetection.isTV && _tvKeyboardVisible ? 280 : 0,
        ),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.signIn,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.connectingToServer(_server!.name),
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: _loginForeground(0.5)),
              ),
              const SizedBox(height: 24),
              _buildCredentialsContent(),
            ],
          ),
      ),
    );
  }

  Widget _buildPhone(AppLocalizations l10n, Server server) {
    return SignInBackScope(
      onBack: _navigateBack,
      child: LoginPhonePage(
        logoHeight: 96,
        onBack: _navigateBack,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.signIn,
                    style: TextStyle(
                      color: _loginForegroundSolid,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      ?widget.prefillUsername,
                      server.name,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _loginForeground(0.6),
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
            if (!_hasUsername)
              _PhoneField(
                controller: _usernameController,
                focusNode: _usernameFocus,
                label: l10n.username,
                enabled: !_isLoading,
                textInputAction: _hasPassword
                    ? TextInputAction.next
                    : TextInputAction.done,
                onSubmitted: (_) =>
                    _hasPassword ? _passwordFocus.requestFocus() : _login(),
              ),
            if (_hasPassword)
              _PhoneField(
                controller: _passwordController,
                focusNode: _passwordFocus,
                label: l10n.password,
                enabled: !_isLoading,
                password: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _login(),
              ),
            ..._buildProblem(l10n),
            const SizedBox(height: 4),
            LoginPhoneButton(
              label: l10n.signIn,
              focusNode: _signInFocus,
              onPressed: _isLoading ? null : _login,
              busy: _isLoading,
            ),
          ],
        ),
      ),
    );
  }

  /// What went wrong, and the button that puts it right where there is one.
  List<Widget> _buildProblem(AppLocalizations l10n) => [
    if (_errorMessage case final message?)
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
        child: Text(message, style: TextStyle(color: _loginErrorColor)),
      ),
    if (_untrustedCertificate)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _buildActionButton(
          label: l10n.settingsAllowSelfSignedCerts,
          focusNode: _allowCertFocus,
          onPressed: _allowSelfSignedAndRetry,
        ),
      ),
    if (_clientCertificateRequired)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _buildActionButton(
          label: l10n.clientCertAddButton,
          focusNode: _clientCertFocus,
          onPressed: _importClientCertAndLogin,
        ),
      ),
  ];

  ButtonStyle _outlinedFocusStyle({required EdgeInsetsGeometry padding}) {
    return OutlinedButton.styleFrom(
      foregroundColor: _loginForeground(0.8),
      padding: padding,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.circular(24)),
    ).copyWith(
      side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(color: _kAccent, width: 2);
        }
        return BorderSide(color: _loginForeground(0.2));
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) return _kAccent;
        return _loginForeground(0.8);
      }),
    );
  }

  Widget _buildCredentialsContent() {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_hasUsername) ...[
          _buildTextField(
            controller: _usernameController,
            focusNode: _usernameFocus,
            label: l10n.username,
            recentSuggestions: _recentUsernames,
            textInputAction: _hasPassword
                ? TextInputAction.next
                : TextInputAction.done,
            onSubmitted: (_) {
              (_hasPassword ? _passwordFocus : _signInFocus).requestFocus();
            },
          ),
          const SizedBox(height: 16),
        ],
        if (_hasPassword)
          _buildTextField(
            controller: _passwordController,
            focusNode: _passwordFocus,
            label: l10n.password,
            obscureText: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _login(),
          ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          Text(_errorMessage!, style: TextStyle(color: _loginErrorColor)),
        ],
        if (_untrustedCertificate) ...[
          const SizedBox(height: 12),
          _buildActionButton(
            label: l10n.settingsAllowSelfSignedCerts,
            focusNode: _allowCertFocus,
            onPressed: _allowSelfSignedAndRetry,
          ),
        ],
        if (_clientCertificateRequired) ...[
          const SizedBox(height: 12),
          _buildActionButton(
            label: l10n.clientCertAddButton,
            focusNode: _clientCertFocus,
            onPressed: _importClientCertAndLogin,
          ),
        ],
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildActionButton(
              label: l10n.back,
              focusNode: _backFocus,
              onPressed: _navigateBack,
            ),
            _buildActionButton(
              label: l10n.signIn,
              focusNode: _signInFocus,
              onPressed: _isLoading ? null : _login,
              isLoading: _isLoading,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
    bool obscureText = false,
    List<String> recentSuggestions = const [],
    TextInputAction? textInputAction,
    ValueChanged<String>? onSubmitted,
  }) {
    if (PlatformDetection.isTV) {
      final tvFieldKey = identical(controller, _usernameController)
          ? _usernameTvFieldKey
          : _passwordTvFieldKey;
      return Focus(
        focusNode: focusNode,
        child: ListenableBuilder(
          listenable: focusNode,
          builder: (_, _) {
            final focused = focusNode.hasFocus;
            return CustomTVTextField(
              key: tvFieldKey,
              controller: controller,
              isFocused: focused,
              inputPurpose: obscureText
                  ? InputPurpose.password
                  : InputPurpose.username,
              recentSuggestions: recentSuggestions,
              keyboardStyle: _userPreferences.get(
                UserPreferences.keyboardStyle,
              ),
              hint: label,
              filled: true,
              fillColor: focused
                  ? _loginForegroundSolid
                  : _loginForeground(0.08),
              borderRadius: 12,
              borderColor: _loginForeground(0.1),
              focusedBorderColor: _kAccent,
              hintStyle: TextStyle(
                color: focused
                    ? AppColors.black.withValues(alpha: 0.5)
                    : _loginForeground(0.5),
              ),
              textStyle: TextStyle(
                color: focused ? AppColors.black : _loginForegroundSolid,
              ),
              textFieldType: obscureText
                  ? TextFieldType.password
                  : TextFieldType.other,
              popParentOnKeyboardClose: false,
              onFieldSubmitted: onSubmitted,
              onVisibilityChanged: (visible) =>
                  _handleTvKeyboardVisibility(visible, tvFieldKey),
            );
          },
        ),
      );
    }

    return TextField(
      controller: controller,
      focusNode: focusNode,
      obscureText: obscureText,
      textInputAction: textInputAction,
      enabled: !_isLoading,
      onSubmitted: onSubmitted,
      style: TextStyle(color: _loginForegroundSolid),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: _loginForeground(0.5)),
        filled: true,
        fillColor: _loginForeground(0.08),
        border: OutlineInputBorder(
          borderRadius: AppRadius.circular(12),
          borderSide: BorderSide(color: _loginForeground(0.1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.circular(12),
          borderSide: BorderSide(color: _loginForeground(0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.circular(12),
          borderSide: BorderSide(color: _kAccent, width: 2),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required FocusNode focusNode,
    required VoidCallback? onPressed,
    bool isLoading = false,
  }) {
    return OutlinedButton(
      focusNode: focusNode,
      onPressed: onPressed,
      style: _outlinedFocusStyle(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
      ),
      child: isLoading
          ? SizedBox(
              height: 20,
              width: 20,
              child: EmbxSpinner(
                strokeWidth: 2,
                color: _loginForegroundSolid,
              ),
            )
          : Text(label),
    );
  }
}

/// A labelled box to type in. A password can be shown while typing it.
class _PhoneField extends StatefulWidget {
  const _PhoneField({
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.enabled,
    required this.textInputAction,
    required this.onSubmitted,
    this.password = false,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;
  final bool enabled;
  final bool password;
  final TextInputAction textInputAction;
  final ValueChanged<String> onSubmitted;

  @override
  State<_PhoneField> createState() => _PhoneFieldState();
}

class _PhoneFieldState extends State<_PhoneField> {
  late bool _hidden = widget.password;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ink = LoginPhoneCard.ink;
    OutlineInputBorder edge(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color, width: width),
        );
    final resting = edge(ink.withValues(alpha: 0.12));
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 7),
            child: ExcludeSemantics(
              child: Text(
                widget.label,
                style: TextStyle(
                  color: ink.withValues(alpha: 0.78),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Semantics(
            label: widget.label,
            child: TextField(
              controller: widget.controller,
              focusNode: widget.focusNode,
              enabled: widget.enabled,
              obscureText: _hidden,
              autocorrect: false,
              enableSuggestions: !widget.password,
              textInputAction: widget.textInputAction,
              onSubmitted: widget.onSubmitted,
              cursorColor: _kAccent,
              style: TextStyle(color: ink, fontSize: 16),
              decoration: InputDecoration(
                filled: true,
                fillColor: ink.withValues(alpha: 0.06),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                border: resting,
                enabledBorder: resting,
                disabledBorder: resting,
                focusedBorder: edge(_kAccent, 1.5),
                suffixIcon: widget.password
                    ? IconButton(
                        tooltip: _hidden
                            ? l10n.showPassword
                            : l10n.hidePassword,
                        onPressed: () => setState(() => _hidden = !_hidden),
                        icon: Icon(
                          _hidden ? Icons.visibility : Icons.visibility_off,
                          size: 21,
                          color: ink.withValues(alpha: 0.9),
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
