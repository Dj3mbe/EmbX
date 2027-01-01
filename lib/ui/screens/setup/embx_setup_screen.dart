import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:embx_design/embx_design.dart';

import '../../../data/services/default_home.dart';
import '../../../data/services/media_server_client_factory.dart';
import '../../../playback/audio_capability_probe.dart';
import '../../../playback/audio_capability_profile.dart';
import '../../../playback/auto_bitrate_service.dart';
import '../../../playback/display_hdr_probe.dart';
import '../../../preference/accent_preset.dart';
import '../../../preference/preference_constants.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../../util/install_info.dart';
import '../../../util/platform_detection.dart';
import '../../navigation/destinations.dart';
import '../../widgets/bounded_network_image.dart';
import '../../widgets/embx_spinner.dart';
import '../../widgets/login_scaffold.dart' show SignInBackScope;
import '../../widgets/overlay_sheet.dart';
import '../../widgets/settings/embx_settings_style.dart';
import '../home/home_row_card_image.dart' show homeRowPlatformScale;
import '../settings/settings_side_panel.dart' show showThemeColorsPanel;

/// Whether the first-run setup is waiting. The router reads [due] on every
/// navigation, so it's settled once at launch.
abstract final class EmbxSetup {
  static bool _due = false;

  static bool get due => _due;

  /// Setup is for new installs: one updated from a build without it counts as
  /// set up.
  static Future<void> prepare(UserPreferences prefs) async {
    if (!PlatformDetection.isTV || prefs.get(UserPreferences.setupDone)) return;
    // The checks are a TV's, so Windows takes the default Home and colours
    // and goes straight on.
    if (PlatformDetection.isPc) {
      await DefaultHome.followFromNewInstall(prefs);
      await prefs.set(UserPreferences.setupDone, true);
      return;
    }
    if (await isUpdatedInstall()) {
      await prefs.set(UserPreferences.setupDone, true);
      return;
    }
    await DefaultHome.followFromNewInstall(prefs);
    _due = true;
  }

  static Future<void> finish() async {
    _due = false;
    await GetIt.instance<UserPreferences>().set(
      UserPreferences.setupDone,
      true,
    );
  }
}

/// EmbX's setup: checks picture, sound and speed, then asks for colours and
/// poster size. A check only reports what it found; settings change when the
/// viewer picks something and continues.
class EmbxSetupScreen extends StatefulWidget {
  const EmbxSetupScreen({super.key, this.rerun = false});

  /// Opened from Settings, so it closes back to there.
  final bool rerun;

  static Future<void> runAgain(BuildContext context) =>
      Navigator.of(context, rootNavigator: true).push<void>(
        PageRouteBuilder(
          pageBuilder: (_, _, _) => const EmbxSetupScreen(rerun: true),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );

  @override
  State<EmbxSetupScreen> createState() => _EmbxSetupScreenState();
}

enum _Step { check, colors, posters }

class _EmbxSetupScreenState extends State<EmbxSetupScreen> {
  static const _fullQualityMbps = 120;
  static const _limits = [80, 40, 20, 10, 5, 2, 1];

  final _prefs = GetIt.instance<UserPreferences>();
  final _primaryFocus = FocusNode(debugLabel: 'setupPrimary');
  final _skipFocus = FocusNode(debugLabel: 'setupSkip');
  final _startFocus = FocusNode(debugLabel: 'setupStart');

  _Step _step = _Step.check;

  /// Tells a check that was started over from the one now running.
  int _run = 0;
  bool _displayDone = false;
  bool _audioDone = false;
  bool _speedDone = false;
  DisplayHdrSnapshot? _display;
  AudioCapabilityProfile? _audio;
  int? _speedBps;

  late bool _notHdr = DisplayHdrProbe.userSaysSdr;
  late AudioPassthroughMode _sound = _prefs.get(
    UserPreferences.audioPassthroughMode,
  );
  late String _bitrate = _prefs.get(UserPreferences.maxBitrate);

  ThemeLook? _previewLook;
  PosterSize? _previewSize;
  List<String> _posters = const [];

  bool get _checked => _displayDone && _audioDone && _speedDone;

  @override
  void initState() {
    super.initState();
    unawaited(_check());
    // Before the colour step, so the default look is the one already chosen.
    if (!widget.rerun) {
      unawaited(
        DefaultHome.sync(_prefs).then((_) {
          if (mounted) setState(() {});
        }),
      );
    }
  }

  @override
  void dispose() {
    _primaryFocus.dispose();
    _skipFocus.dispose();
    _startFocus.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- Checks

  Future<void> _check() async {
    final run = ++_run;
    setState(() => _displayDone = _audioDone = _speedDone = false);
    _focusNext(_skipFocus);
    await Future.wait([_checkDisplay(run), _checkAudio(run), _checkSpeed(run)]);
    if (!mounted || run != _run) return;
    if (_step == _Step.check && ModalRoute.of(context)?.isCurrent != false) {
      _focusNext(_primaryFocus);
    }
    if (_posters.isEmpty) unawaited(_loadPosters());
  }

  Future<void> _checkDisplay(int run) async {
    DisplayHdrSnapshot? found;
    if (DisplayHdrProbe.isSupported) {
      found = await DisplayHdrProbe.query(trigger: 'setup');
      if (found == null || found.verdict == DisplayHdrVerdict.cannotAnswer) {
        found = await DisplayHdrProbe.queryWithRetry(
          attempts: 2,
          trigger: 'setup',
        );
      }
    }
    if (!mounted || run != _run) return;
    DisplayHdrProbe.apply(found);
    setState(() {
      _display = found;
      _displayDone = true;
    });
  }

  Future<void> _checkAudio(int run) async {
    final found = await AudioCapabilityProbe.queryWithRetry(attempts: 4);
    if (!mounted || run != _run) return;
    AudioCapabilityProbe.apply(found);
    setState(() {
      _audio = found == null || AudioCapabilityProbe.looksEmpty(found)
          ? null
          : found;
      _audioDone = true;
    });
  }

  Future<void> _checkSpeed(int run) async {
    ({int bps, DateTime measuredAt})? found;
    try {
      found = await GetIt.instance<AutoBitrateService>().testNow(
        compare: false,
      );
    } catch (_) {}
    if (!mounted || run != _run) return;
    setState(() {
      _speedBps = found?.bps;
      _speedDone = true;
    });
  }

  Future<void> _testSpeedAgain() async {
    final run = _run;
    setState(() => _speedDone = false);
    _focusNext(_skipFocus);
    await _checkSpeed(run);
    if (mounted && run == _run && _step == _Step.check) {
      _focusNext(_primaryFocus);
    }
  }

  /// A row of the newest films for the previews. Without one they draw plain
  /// cards.
  Future<void> _loadPosters() async {
    try {
      final client = GetIt.instance<MediaServerClientFactory>()
          .clientForServerOrActive(null);
      final data = await client.itemsApi.getItems(
        recursive: true,
        includeItemTypes: const ['Movie'],
        sortBy: 'DateCreated',
        sortOrder: 'Descending',
        limit: 14,
        enableImageTypes: 'Primary',
        imageTypeLimit: 1,
        enableTotalRecordCount: false,
        enableUserData: false,
      );
      final urls = <String>[];
      for (final item in (data['Items'] as List?) ?? const []) {
        if (item is! Map) continue;
        final id = item['Id']?.toString();
        final tags = item['ImageTags'];
        final tag = tags is Map ? tags['Primary']?.toString() : null;
        if (id == null || tag == null) continue;
        urls.add(
          client.imageApi.getPrimaryImageUrl(id, maxHeight: 360, tag: tag),
        );
      }
      if (mounted) setState(() => _posters = urls);
    } catch (_) {}
  }

  // --------------------------------------------------------------- Moving on

  void _focusNext(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && node.context != null) node.requestFocus();
    });
  }

  void _goTo(_Step step) {
    setState(() {
      _step = step;
      _previewLook = null;
      _previewSize = null;
    });
    _focusNext(_primaryFocus);
  }

  Future<void> _acceptChecks() async {
    _goTo(_Step.colors);
    if (_notHdr != DisplayHdrProbe.userSaysSdr) {
      if (_notHdr) {
        await DisplayHdrProbe.recordUserAssertedSdr();
      } else {
        await DisplayHdrProbe.clearUserAssertedSdr();
        DisplayHdrProbe.apply(_display);
      }
    }
    if (_sound != _prefs.get(UserPreferences.audioPassthroughMode)) {
      await _prefs.setAudioPassthroughMode(_sound);
    }
    if (_bitrate != _prefs.get(UserPreferences.maxBitrate)) {
      await _prefs.set(UserPreferences.maxBitrate, _bitrate);
    }
  }

  Future<void> _finish() async {
    await EmbxSetup.finish();
    if (!mounted) return;
    if (widget.rerun) {
      Navigator.of(context).pop();
    } else {
      context.go(Destinations.home);
    }
  }

  void _back() {
    switch (_step) {
      case _Step.posters:
        _goTo(_Step.colors);
      case _Step.colors:
        _goTo(_Step.check);
      case _Step.check:
        if (widget.rerun) {
          Navigator.of(context).pop();
        } else {
          _skipFocus.requestFocus();
        }
    }
  }

  // ------------------------------------------------------------- What it says

  static const _hdrNames = {
    'DOLBY_VISION': 'Dolby Vision',
    'HDR10_PLUS': 'HDR10+',
    'HDR10': 'HDR10',
    'HLG': 'HLG',
  };

  List<String> get _tvFormats => _display?.types ?? const [];

  /// The TV takes Dolby Vision but this device has no decoder for it.
  bool get _dolbyVisionPlaysAsHdr10 =>
      _tvFormats.contains('DOLBY_VISION') &&
      !PlatformDetection.supportsHevcDolbyVision;

  String get _pictureFound {
    final names = [
      for (final MapEntry(:key, :value) in _hdrNames.entries)
        if (_tvFormats.contains(key) &&
            !(key == 'DOLBY_VISION' && _dolbyVisionPlaysAsHdr10))
          value,
    ];
    if (names.isNotEmpty) return names.join(', ');
    return _display?.verdict == DisplayHdrVerdict.provenSdr
        ? 'No HDR'
        : "Couldn't tell";
  }

  List<String> get _soundFormats {
    final audio = _audio;
    if (audio == null) return const [];
    return [
      if (audio.canPassthroughTrueHd) 'TrueHD',
      if (audio.canPassthroughEac3) 'DD+',
      if (audio.canPassthroughAc3) 'DD',
      if (audio.canPassthroughDtsHd) 'DTS-HD',
      if (audio.canPassthroughDts) 'DTS',
    ];
  }

  String get _soundFound {
    final audio = _audio;
    if (audio == null) return "Couldn't tell";
    final formats = _soundFormats;
    if (formats.isNotEmpty) return formats.join(' · ');
    return audio.maxPcmChannels > 2 ? 'Surround' : 'Stereo';
  }

  String get _pictureSetting {
    if (_notHdr) return 'HDR off';
    if (_tvFormats.isNotEmpty) return 'HDR on';
    return _display?.verdict == DisplayHdrVerdict.provenSdr
        ? 'No HDR on this TV'
        : 'Automatic';
  }

  String get _soundSetting => switch (_sound) {
    AudioPassthroughMode.manual => 'Your formats',
    AudioPassthroughMode.auto when _soundFormats.isNotEmpty =>
      'Passthrough',
    _ => 'EmbX decodes it',
  };

  static String _mbps(int bps) {
    final value = bps / 1000000;
    return value >= 10 ? '${value.round()}' : value.toStringAsFixed(1);
  }

  String get _speedFound {
    final bps = _speedBps;
    return bps == null ? "Couldn't measure" : '${_mbps(bps)} Mbps';
  }

  bool get _slow => (_speedBps ?? _fullQualityMbps * 1000000) < 25000000;

  int? get _limitMbps => int.tryParse(_bitrate);

  bool get _fullQuality => (_limitMbps ?? 0) >= _fullQualityMbps;

  String get _qualityLabel => _fullQuality
      ? 'Full quality'
      : _limitMbps == null
      ? 'Auto'
      : 'Up to $_bitrate Mbps';

  /// The largest limit that leaves the measured speed some room, or null when
  /// a limit would gain nothing.
  int? get _suggestedLimit {
    final bps = _speedBps;
    if (bps == null) return null;
    final room = bps * 0.8 / 1000000;
    if (room >= _fullQualityMbps) return null;
    return _limits.firstWhere((limit) => limit <= room, orElse: () => 1);
  }

  List<(String, String)> get _whatWillBeSet => [
    (
      'Picture',
      _notHdr
          ? 'your TV is treated as not HDR. 4K Dolby Vision films may not play.'
          : _tvFormats.isEmpty
          ? _display?.verdict == DisplayHdrVerdict.provenSdr
                ? 'your TV reports no HDR.'
                : "your TV didn't answer. EmbX keeps checking."
          : _dolbyVisionPlaysAsHdr10
          ? "HDR films play as they are. This device can't play Dolby Vision, so those play in HDR10."
          : 'HDR films play as they are.',
    ),
    (
      'Sound',
      switch (_sound) {
        AudioPassthroughMode.disabled => 'EmbX decodes everything itself.',
        AudioPassthroughMode.manual => 'the formats you chose in Settings.',
        AudioPassthroughMode.auto when _soundFormats.isEmpty =>
          'EmbX decodes the sound itself.',
        AudioPassthroughMode.auto =>
          'those formats go untouched to your TV or soundbar. EmbX decodes the rest.',
      },
    ),
    (
      'Quality',
      _limitMbps == null
          ? 'follows the measured speed, so it can drop on a slow connection.'
          : !_fullQuality
          ? 'limited to $_bitrate Mbps. 4K films may not play.'
          : _speedBps == null
          ? 'stays at full.'
          : _slow
          ? 'not lowered. Your connection is slow right now, so big films may pause to load. Press OK on Speed to choose.'
          : _speedBps! < 80000000
          ? 'stays at full. The largest 4K films may pause to load.'
          : 'stays at full. Your speed is plenty for 4K.',
    ),
  ];

  // ----------------------------------------------------------------- Pickers

  Future<T?> _pick<T>({
    required String title,
    required String subtitle,
    required T current,
    required List<(T, String, String?)> options,
  }) => showFocusRestoringDialog<T>(
    context: context,
    builder: (dialogContext) => EmbxPickerCard(
      title: title,
      subtitle: subtitle,
      children: [
        for (final (i, (value, label, detail)) in options.indexed)
          EmbxPickerOption(
            label: label,
            subtitle: detail,
            selected: value == current,
            autofocus: options.any((option) => option.$1 == current)
                ? value == current
                : i == 0,
            onTap: () => Navigator.pop(dialogContext, value),
          ),
      ],
    ),
  );

  Future<void> _pickPicture() async {
    final picked = await _pick<bool>(
      title: 'Picture',
      subtitle: 'Found: $_pictureFound',
      current: _notHdr,
      options: const [
        (false, 'Auto', 'Recommended. Goes by what your TV reports.'),
        (
          true,
          'My TV is not HDR',
          'If HDR looks dim or washed out. 4K Dolby Vision films may not play.',
        ),
      ],
    );
    if (picked != null && mounted) setState(() => _notHdr = picked);
  }

  Future<void> _pickSound() async {
    final picked = await _pick<AudioPassthroughMode>(
      title: 'Sound',
      subtitle: 'Found: $_soundFound',
      current: _sound,
      options: [
        (
          AudioPassthroughMode.auto,
          'Auto',
          'Recommended. Surround goes untouched when your system takes it.',
        ),
        (
          AudioPassthroughMode.disabled,
          'Decode in EmbX',
          'If you get silence or noise.',
        ),
        if (_prefs.get(UserPreferences.audioPassthroughMode) ==
            AudioPassthroughMode.manual)
          (AudioPassthroughMode.manual, 'Manual', 'Your choices in Settings.'),
      ],
    );
    if (picked != null && mounted) setState(() => _sound = picked);
  }

  Future<void> _pickQuality() async {
    const again = 'again';
    final saved = _prefs.get(UserPreferences.maxBitrate);
    final savedFull = (int.tryParse(saved) ?? 0) >= _fullQualityMbps;
    final full = savedFull ? saved : '$_fullQualityMbps';
    final limit = _suggestedLimit;
    final picked = await _pick<String>(
      title: 'Video quality',
      subtitle: _speedBps == null
          ? "The speed couldn't be measured."
          : 'Measured $_speedFound. Only you can change this.',
      current: _bitrate,
      options: [
        (
          full,
          'Full quality',
          _slow
              ? 'Recommended. Large films may pause to load.'
              : 'Recommended.',
        ),
        if (limit != null)
          (
            '$limit',
            'Limit to $limit Mbps',
            'Fewer pauses, softer picture. 4K films may not play.',
          ),
        if (!savedFull && saved != '$limit')
          (
            saved,
            saved == 'auto' ? 'Auto' : 'Limit to $saved Mbps',
            'Your setting now.',
          ),
        (again, 'Test again', null),
      ],
    );
    if (picked == null || !mounted) return;
    if (picked == again) {
      await _testSpeedAgain();
    } else {
      setState(() => _bitrate = picked);
    }
  }

  // ------------------------------------------------------------------ Drawing

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _prefs,
    builder: (context, _) => SignInBackScope(
      onBack: _back,
      pcArrow: false,
      child: Scaffold(
        backgroundColor: EmbxSettingsMetrics.background,
        body: EmbxSettingsCanvas(
          accent: _accent,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(58, 32, 58, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(),
                const SizedBox(height: 32),
                Expanded(
                  child: switch (_step) {
                    _Step.check => _checkPage(),
                    _Step.colors => _colorsPage(),
                    _Step.posters => _postersPage(),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Color get _accent => _previewLook?.accent.color ?? AppColorScheme.accent;

  Widget _header() => Row(
    children: [
      if (PlatformDetection.isPc &&
          (widget.rerun || _step != _Step.check)) ...[
        EmbxPcBack(onPressed: _back),
        const SizedBox(width: 16),
      ],
      Image.asset('assets/icons/embx_crown.png', height: 34),
      const Spacer(),
      for (final step in _Step.values)
        Container(
          width: 26,
          height: 5,
          margin: const EdgeInsets.only(left: 8),
          decoration: BoxDecoration(
            color: step.index <= _step.index
                ? _accent
                : const Color(0x24FFFFFF),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
    ],
  );

  Widget _title(String title, String line) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(
          fontSize: 34,
          height: 1.2,
          fontWeight: FontWeight.w700,
          color: EmbxSettingsMetrics.text,
        ),
      ),
      const SizedBox(height: 6),
      Text(line, style: _bodyStyle),
      const SizedBox(height: 20),
    ],
  );

  static const _bodyStyle = TextStyle(
    fontSize: EmbxSettingsMetrics.textSize,
    height: 1.35,
    color: EmbxSettingsMetrics.secondaryText,
  );

  Widget _button(String label, VoidCallback onTap, {FocusNode? node}) =>
      _SetupTile(
        focusNode: node,
        onTap: onTap,
        height: 48,
        radius: 24,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        builder: (foreground, _) => Center(
          widthFactor: 1,
          child: Text(
            label,
            style: TextStyle(
              fontSize: EmbxSettingsMetrics.textSize,
              fontWeight: FontWeight.w500,
              color: foreground,
            ),
          ),
        ),
      );

  Widget _skipButton() => _button('Skip setup', _finish, node: _skipFocus);

  Widget _checkPage() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        flex: 3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _checked
                ? _title(
                    'Your setup',
                    'This is what EmbX will use. Press OK on a line to change it.',
                  )
                : _title(
                    'Checking your setup',
                    'About ten seconds. Nothing changes until you continue.',
                  ),
            _checkRow(
              'Picture',
              done: _displayDone,
              found: _pictureFound,
              setting: _pictureSetting,
              onTap: _pickPicture,
            ),
            _checkRow(
              'Sound',
              done: _audioDone,
              found: _soundFound,
              setting: _soundSetting,
              onTap: _pickSound,
            ),
            _checkRow(
              'Speed',
              done: _speedDone,
              found: _speedFound,
              setting: _qualityLabel,
              warn: _slow,
              onTap: _pickQuality,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (_checked) ...[
                  _button('Continue', _acceptChecks, node: _primaryFocus),
                  const SizedBox(width: 12),
                  _button('Check again', _check),
                  const SizedBox(width: 12),
                ],
                _skipButton(),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(width: 36),
      Expanded(flex: 2, child: _checked ? _setCard() : _aboutCard()),
    ],
  );

  /// One check: its name, what was found, and the setting it leads to. It can
  /// be opened once every check is in.
  Widget _checkRow(
    String name, {
    required bool done,
    required String found,
    required String setting,
    required VoidCallback onTap,
    bool warn = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: _SetupTile(
      enabled: _checked,
      onTap: onTap,
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      builder: (foreground, focused) {
        final style = TextStyle(
          fontSize: EmbxSettingsMetrics.textSize,
          color: foreground,
        );
        return Row(
          children: [
            SizedBox(width: 92, child: Text(name, style: style)),
            Expanded(
              child: Text(
                done ? found : 'Checking…',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style.copyWith(
                  color: foreground.withValues(alpha: 0.72),
                ),
              ),
            ),
            const SizedBox(width: 12),
            if (!done)
              SizedBox.square(
                dimension: 22,
                child: EmbxSpinner(
                  strokeWidth: 3,
                  color: _accent,
                ),
              )
            else if (_checked)
              Text(
                setting,
                style: style.copyWith(
                  fontWeight: FontWeight.w600,
                  color: focused
                      ? foreground
                      : warn
                      ? const Color(0xFFFFB340)
                      : EmbxSettingsMetrics.switchOn,
                ),
              )
            else
              const Icon(
                Icons.check,
                size: 22,
                color: EmbxSettingsMetrics.switchOn,
              ),
          ],
        );
      },
    ),
  );

  Widget _card(String title, List<Widget> children) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(24, 22, 24, 12),
    decoration: BoxDecoration(
      color: EmbxSettingsMetrics.elevated,
      borderRadius: BorderRadius.circular(EmbxPanel.radius),
      border: Border.all(color: EmbxPanel.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title.toUpperCase(),
          style: const TextStyle(
            fontSize: 16.8,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w600,
            color: EmbxSettingsMetrics.secondaryText,
          ),
        ),
        const SizedBox(height: 12),
        for (final child in children)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: child),
      ],
    ),
  );

  Widget _aboutCard() => _card('What this does', const [
    Text(
      'Reads what your TV says it can play, then times one download from '
      'your server.',
      style: _bodyStyle,
    ),
    Text(
      'You can run this again from Settings, General.',
      style: _bodyStyle,
    ),
  ]);

  Widget _setCard() => _card('What will be set', [
    for (final (name, text) in _whatWillBeSet)
      Text.rich(
        TextSpan(
          text: '$name: ',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: EmbxSettingsMetrics.text,
          ),
          children: [
            TextSpan(
              text: text,
              style: const TextStyle(
                fontWeight: FontWeight.w400,
                color: EmbxSettingsMetrics.secondaryText,
              ),
            ),
          ],
        ),
        style: _bodyStyle,
      ),
  ]);

  ThemeLook? get _currentLook {
    final accent = _prefs.get(UserPreferences.accentPreset);
    final selected = _prefs.get(UserPreferences.selectedPreset);
    for (final look in ThemeLook.values) {
      if (look.accent == accent &&
          (look.selected ?? AccentPreset.match) == selected) {
        return look;
      }
    }
    return null;
  }

  Widget _colorsPage() {
    final current = _currentLook;
    final first = ThemeLook.setup.contains(current)
        ? current
        : ThemeLook.setup.first;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _title('Pick a color', 'The preview changes as you move.'),
              for (var row = 0; row < ThemeLook.setup.length; row += 3)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      for (final (i, look)
                          in ThemeLook.setup.skip(row).take(3).indexed) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(
                          child: _lookTile(
                            look,
                            current: look == current,
                            node: look == first ? _primaryFocus : null,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: _wideTile(
                      'More colors',
                      () => unawaited(showThemeColorsPanel(context)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _wideTile(
                      'Glass: ${_prefs.get(UserPreferences.selectedGlass) ? 'On' : 'Off'}',
                      () => unawaited(
                        _prefs.set(
                          UserPreferences.selectedGlass,
                          !_prefs.get(UserPreferences.selectedGlass),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  _button('Back', _back),
                  const SizedBox(width: 12),
                  _button('Keep current colors', () => _goTo(_Step.posters)),
                  const SizedBox(width: 12),
                  _skipButton(),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 36),
        Expanded(flex: 4, child: _colorPreview()),
      ],
    );
  }

  Widget _wideTile(String label, VoidCallback onTap) => _SetupTile(
    onTap: onTap,
    height: 48,
    builder: (foreground, _) => Center(
      child: Text(
        label,
        style: TextStyle(
          fontSize: EmbxSettingsMetrics.textSize,
          color: foreground,
        ),
      ),
    ),
  );

  Widget _lookTile(ThemeLook look, {required bool current, FocusNode? node}) =>
      _SetupTile(
        focusNode: node,
        accent: look.accent.color,
        current: current,
        height: 80,
        onFocusChange: (focused) {
          if (focused) {
            setState(() => _previewLook = look);
          } else if (_previewLook == look) {
            setState(() => _previewLook = null);
          }
        },
        onTap: () async {
          await _prefs.applyThemeLook(look);
          if (mounted) _goTo(_Step.posters);
        },
        builder: (foreground, _) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _dot((look.selected ?? look.accent).color!),
                const SizedBox(width: 6),
                _dot(look.accent.color!),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              look.label,
              style: TextStyle(
                fontSize: EmbxSettingsMetrics.textSize,
                color: foreground,
              ),
            ),
          ],
        ),
      );

  static Widget _dot(Color color) => Container(
    width: 20,
    height: 20,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: const Color(0x4DFFFFFF)),
    ),
  );

  Widget _colorPreview() {
    final look = _previewLook;
    final selected = look == null
        ? AppColorScheme.selected
        : (look.selected ?? look.accent).color!;
    final fill = _prefs.get(UserPreferences.selectedGlass)
        ? AppColorScheme.glassFill(selected)
        : selected;
    return _previewFrame(
      height: 340,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (final (i, label) in const ['Home', 'Movies', 'Shows'].indexed)
                Container(
                  margin: const EdgeInsets.only(right: 7),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: i == 0 ? fill : EmbxSettingsMetrics.glass,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: EmbxSettingsMetrics.specular),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 16,
                      color: i == 0 ? Colors.white : const Color(0x9EFFFFFF),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          _previewTitle('Continue Watching'),
          _posterRow(180, _accent),
          const SizedBox(height: 12),
          Container(
            width: 120,
            height: 5,
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: const Color(0x2AFFFFFF),
              borderRadius: BorderRadius.circular(3),
            ),
            child: FractionallySizedBox(
              widthFactor: 0.62,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _accent,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const _sizes = [
    (PosterSize.medium, 'Compact'),
    (PosterSize.large, 'Standard'),
    (PosterSize.extraLarge, 'Large'),
    (PosterSize.grandparents, 'Extra Large'),
  ];

  PosterSize get _currentSize =>
      switch (_prefs.get(UserPreferences.posterSize)) {
        PosterSize.small || PosterSize.medium => PosterSize.medium,
        PosterSize.large => PosterSize.large,
        PosterSize.extraLarge => PosterSize.extraLarge,
        PosterSize.grandparents => PosterSize.grandparents,
      };

  Widget _postersPage() {
    final size = _previewSize ?? _currentSize;
    final posterHeight = size.portraitHeight * homeRowPlatformScale(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('Poster size', 'For Home and your libraries.'),
        Row(
          children: [
            for (final (value, label) in _sizes) ...[
              _SetupTile(
                focusNode: value == _currentSize ? _primaryFocus : null,
                current: value == _currentSize,
                height: 48,
                radius: 24,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                onFocusChange: (focused) {
                  if (focused) {
                    setState(() => _previewSize = value);
                  } else if (_previewSize == value) {
                    setState(() => _previewSize = null);
                  }
                },
                onTap: () async {
                  await _prefs.set(UserPreferences.posterSize, value);
                  if (mounted) _startFocus.requestFocus();
                },
                builder: (foreground, _) => Center(
                  widthFactor: 1,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: EmbxSettingsMetrics.textSize,
                      fontWeight: FontWeight.w500,
                      color: foreground,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
          ],
        ),
        const SizedBox(height: 18),
        Expanded(
          child: _previewFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _previewTitle('Recently Added'),
                Expanded(
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minHeight: posterHeight,
                    maxHeight: posterHeight,
                    child: _posterRow(posterHeight, _accent),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            _button('Back', _back),
            const SizedBox(width: 12),
            _button(
              widget.rerun ? 'Done' : 'Start watching',
              _finish,
              node: _startFocus,
            ),
          ],
        ),
      ],
    );
  }

  Widget _previewFrame({double? height, required Widget child}) =>
      Container(
        width: double.infinity,
        height: height,
        padding: const EdgeInsets.fromLTRB(22, 20, 0, 0),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFF0B0B0E),
          borderRadius: BorderRadius.circular(EmbxPanel.radius),
          border: Border.all(color: EmbxPanel.border),
        ),
        child: child,
      );

  Widget _previewTitle(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: EmbxSettingsMetrics.text,
      ),
    ),
  );

  /// Posters cut off at the edge, as a Home row runs, the first one focused.
  Widget _posterRow(double height, Color accent) => SizedBox(
    height: height,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      clipBehavior: Clip.none,
      itemCount: math.max(_posters.length, 14),
      separatorBuilder: (_, _) => const SizedBox(width: 13),
      itemBuilder: (_, i) => Container(
        width: height * 2 / 3,
        foregroundDecoration: i == 0
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: AccentRing.all(color: accent, width: 3),
              )
            : null,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFF23262D),
          borderRadius: BorderRadius.circular(8),
        ),
        child: i < _posters.length
            ? BoundedNetworkImage(
                imageUrl: _posters[i],
                memCacheWidth: 240,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              )
            : null,
      ),
    ),
  );
}

/// A focusable piece of the setup pages in Settings' look: faint at rest,
/// lighter when current, the white platter with the accent outline when
/// focused.
class _SetupTile extends StatefulWidget {
  const _SetupTile({
    required this.onTap,
    required this.height,
    required this.builder,
    this.focusNode,
    this.onFocusChange,
    this.accent,
    this.current = false,
    this.enabled = true,
    this.radius = EmbxSettingsMetrics.rowRadius,
    this.padding = EdgeInsets.zero,
  });

  final VoidCallback onTap;
  final double height;
  final Widget Function(Color foreground, bool focused) builder;
  final FocusNode? focusNode;
  final ValueChanged<bool>? onFocusChange;
  final Color? accent;
  final bool current;
  final bool enabled;
  final double radius;
  final EdgeInsets padding;

  @override
  State<_SetupTile> createState() => _SetupTileState();
}

class _SetupTileState extends State<_SetupTile> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: widget.focusNode,
    canRequestFocus: widget.enabled,
    onFocusChange: (focused) {
      setState(() => _focused = focused);
      widget.onFocusChange?.call(focused);
    },
    onKeyEvent: (_, event) {
      if (!widget.enabled ||
          event is! KeyDownEvent ||
          !event.logicalKey.isSelectKey) {
        return KeyEventResult.ignored;
      }
      widget.onTap();
      return KeyEventResult.handled;
    },
    child: GestureDetector(
      onTap: widget.enabled ? widget.onTap : null,
      child: Container(
        height: widget.height,
        padding: widget.padding,
        decoration: BoxDecoration(
          color: _focused
              ? EmbxSettingsMetrics.focusedFill
              : widget.current
              ? const Color(0x1FFFFFFF)
              : EmbxSettingsMetrics.restingFill,
          borderRadius: BorderRadius.circular(widget.radius),
          border: AccentRing.all(
            color: _focused
                ? widget.accent ?? AppColorScheme.accent
                : EmbxSettingsMetrics.hairline,
            width: 2,
          ),
        ),
        child: widget.builder(
          _focused ? EmbxSettingsMetrics.focusedText : EmbxSettingsMetrics.text,
          _focused,
        ),
      ),
    ),
  );
}
