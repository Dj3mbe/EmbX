import 'dart:async';
import 'dart:convert';

import 'package:custom_tv_text_field/custom_tv_text_field.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart' show CupertinoSlider;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:embx_design/embx_design.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:server_core/server_core.dart' hide ImageType;
import 'package:url_launcher/url_launcher.dart';

import '../../../data/repositories/poster_badge_repository.dart';
import '../../../data/services/auto_download_service.dart';
import '../../../data/services/moonbase_endpoint.dart';
import '../../../data/services/kids_ask.dart';
import '../../../data/services/plugin_sync_service.dart';
import '../../../data/services/custom_external_lists_service.dart';
import '../../../data/services/topshelf_service.dart';
import '../../../data/services/app_icon_service.dart';
import '../../../data/services/app_update_service.dart';
import '../../../data/models/media_segment.dart';
import '../../../data/utils/media_segment_actions.dart';
import '../../../data/repositories/user_views_repository.dart';
import '../../../di/providers.dart';
import '../../../util/idiom/app_ui_idiom.dart';
import '../../../platform/web_runtime_config.dart';
import '../../../playback/apple_player_ui.dart';
import '../../../playback/display_hdr_probe.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../../util/focus/input_mode_tracker.dart';
import '../../../util/focus/gamepad/gamepad_navigation_scope.dart';
import '../../../util/language_codes.dart';
import '../../../util/live_tv_library.dart';
import '../../../util/locale_names.dart';
import '../../../util/original_title.dart';
import '../../util/home_row_title_localizer.dart';
import '../../../util/overlay_color_palette.dart';
import '../../../util/pc_words.dart';
import '../../../util/trace.dart';
import '../../../util/device_hinge.dart';
import '../../../util/platform_detection.dart';
import '../../../util/app_beta.dart';
import '../../../util/app_distribution.dart';
import '../../../util/embx_build.dart';
import '../../../util/user_image_url.dart';
import '../../widgets/embx_spinner.dart';
import 'avatar_pack_page.dart';
import '../../widgets/local_avatar_image.dart';
import '../../widgets/profile_dropdown.dart' show confirmSignOut;
import '../../../util/pin_code_util.dart';
import '../../../util/personal_rating_intervals.dart';
import '../../../util/signed_in_server_features.dart';
import '../../widgets/pin_entry_dialog.dart';
import '../../widgets/kids_ask_dialog.dart';
import '../../widgets/app_update_dialog.dart';

import '../../../auth/store/authentication_preferences.dart';
import '../../../auth/store/client_certificate_store.dart';
import '../../../auth/repositories/server_repository.dart';
import '../../../data/services/client_certificate_service.dart';
import '../../../util/server_url.dart';
import '../../../auth/repositories/session_repository.dart';
import '../../../auth/repositories/server_user_repository.dart';
import '../../../auth/repositories/user_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../util/error_message.dart';
import '../../../playback/audio_capability_profile.dart';
import '../../../playback/audio_capability_probe.dart';
import '../../../playback/auto_bitrate_service.dart';
import '../../../playback/device_profile_builder.dart';
import '../../../playback/subtitle_style.dart';
import '../../../playback/subtitle_appearance_options.dart';
import '../../../playback/system_caption_style.dart';
import '../../../util/remote_subtitle_labels.dart'
    show maxSubtitleDownloadLanguages;
import '../../../playback/external_player_service.dart';
import '../../../playback/known_defects.dart';
import '../../../playback/letterbox_croppers.dart';
import '../../../preference/bottom_nav_tabs.dart';
import '../../../preference/accent_preset.dart';
import '../../../preference/preference_constants.dart';
import '../../../preference/user_preferences.dart';
import '../../../preference/home_section_config.dart';
import '../../../preference/home_rows.dart';
import '../../navigation/destinations.dart';
import '../admin/admin_nav.dart';
import '../setup/embx_setup_screen.dart';
import '../setup/setup_wizard_previews.dart' show SetupPreviewData;
import '../../widgets/adaptive/adaptive_dialog.dart';
import '../../widgets/adaptive/adaptive_list_section.dart';
import '../../widgets/keyboard_shortcuts/keyboard_shortcut_reference.dart';
import '../../widgets/overlay_sheet.dart';
import '../../widgets/client_certificate_dialog.dart';
import '../../widgets/settings/preference_binding.dart';
import '../../widgets/settings/clean_settings_typography.dart';
import '../../widgets/settings/clock_display_tile.dart';
import '../../widgets/settings/button_layout_list.dart';
import '../../widgets/settings/embx_row_help.dart';
import '../../widgets/settings/embx_settings_style.dart';
import '../../widgets/settings/preference_tiles.dart';
import '../../widgets/settings/settings_panel.dart';
import '../../widgets/settings/settings_preview_scope.dart';
import '../../widgets/sliding_pill_tabs.dart';
import 'live_preview/settings_live_preview.dart';
import '../../widgets/settings/settings_section_header.dart';
import '../../widgets/bottom_nav/bottom_nav_destinations.dart';
import '../../widgets/navigation_layout.dart';
import '../../widgets/pc_pointed.dart';
import '../../widgets/pc_scrollbar.dart';
import '../../widgets/pc_update_dialog.dart';
import '../../widgets/nav_styles/nav_style_labels.dart';
import '../../widgets/downloads_nav_slot.dart';
import '../../widgets/support_dialog.dart';
import '../../widgets/focus/request_initial_focus.dart';
import '../detail/phone/phone_detail_parts.dart';
import '../home/home_row_look.dart';
import '../home/home_view_model.dart';
import 'appearance_theme_screen.dart';
import 'download_settings_screen.dart';
import 'home_layout_screen.dart';
import 'home_sections_screen.dart';
import 'home_row_toggles_screen.dart';
import 'library_order_screen.dart';
import 'library_settings_screen.dart';
import 'media_bar_settings_screen.dart';
import 'notification_settings_screen.dart';
import 'parental_settings_screen.dart';
import 'pin_code_settings_screen.dart';
import 'plugin_settings_screen.dart';
import 'ratings_config_screen.dart';
import 'settings_app_bar.dart';
import 'subtitle_customization_screen.dart';
import 'subtitle_settings_screen.dart';
import '../../../preference/detail_metadata_layout.dart';
import '../../../preference/detail_section_layout.dart';
import '../detail/detail_buttons.dart';
import '../detail/layout/detail_layout.dart';
import '../detail/playlist_sort_filter_bar.dart';
import '../playback/osd_buttons.dart';
import '../../widgets/focus/dpad_list_tile.dart';

part 'panel/settings_panel_infra.dart';
part 'panel/settings_search_field.dart';
part 'panel/settings_search_index.dart';
part 'panel/account_screen.dart';
part 'panel/theme_colors_screen.dart';
part 'panel/general_screen.dart';
part 'panel/appearance_screen.dart';
part 'panel/details_screen_settings_screen.dart';
part 'panel/navigation_category_screen.dart';
part 'panel/bottom_nav_tabs_screen.dart';
part 'panel/home_screen_category_screen.dart';
part 'panel/libraries_category_screen.dart';
part 'panel/seasonal_effects_screen.dart';
part 'panel/loading_animation_screen.dart';
part 'panel/services_screen.dart';
part 'panel/calendar_settings_screen.dart';
part 'panel/external_lists_screen.dart';
part 'panel/plugin_screen.dart';
part 'panel/about_category_screen.dart';
part 'panel/keyboard_shortcuts_screen.dart';
part 'panel/playback_category_screen.dart';
part 'panel/video_playback_screen.dart';
part 'panel/quality_decoding_screen.dart';
part 'panel/playback_time_layout_screen.dart';
part 'panel/osd_buttons_screen.dart';
part 'panel/detail_buttons_screen.dart';
part 'panel/detail_metadata_screen.dart';
part 'panel/detail_sections_screen.dart';
part 'panel/media_description_visibility_screen.dart';
part 'panel/audio_preferences_screen.dart';
part 'panel/automation_queue_screen.dart';
part 'panel/advanced_options_screen.dart';
part 'panel/settings_panel_tiles.dart';
part 'panel/embx_settings_rail.dart';
part 'panel/phone_settings_home.dart';
part 'panel/embx_settings_pages.dart';
part 'panel/embx_advanced_help.dart';

/// The Navigation Bar screen on its own, which the panel otherwise only opens
/// from inside its private navigator.
@visibleForTesting
Widget navigationSettingsScreenForTesting() =>
    const _NavigationCategoryScreen();

@visibleForTesting
Widget playerSettingsScreenForTesting() => const _VideoPlaybackScreen();

bool get _showThemeEditorEntry =>
    PlatformDetection.isWeb && webRuntimeConfig.pluginMode;

/// Whether Integrations has anything to show: the calendar and notifications,
/// which the active server's plugin answered for.
bool get _integrationsOffered =>
    GetIt.instance.isRegistered<PluginSyncService>() &&
    (GetIt.instance<PluginSyncService>().calendarAvailable ||
        GetIt.instance<PluginSyncService>().notificationsOffered);

Uri _resolveThemeEditorUri() {
  final base = Uri.base;
  final path = base.path;
  final markerIndex = path.toLowerCase().indexOf('/moonfin/web');

  final prefix = markerIndex >= 0 ? path.substring(0, markerIndex) : '';

  return Uri(
    scheme: base.scheme,
    userInfo: base.userInfo,
    host: base.host,
    port: base.hasPort ? base.port : null,
    path: '$prefix/Moonfin/Web/theme/index.html',
  );
}

Future<void> _openThemeEditor(BuildContext context) async {
  final uri = _resolveThemeEditorUri();
  final ok = await launchUrl(
    uri,
    mode: PlatformDetection.isWeb
        ? LaunchMode.platformDefault
        : LaunchMode.externalApplication,
    webOnlyWindowName: '_blank',
  );

  if (!ok && context.mounted) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.adminCouldNotOpenUrl('$uri'))),
    );
  }
}

/// The largest text scale the category labels fit the strip's fixed height
/// at. Past Large their descenders get cut off.
final _pillMaxTextScale = DesktopUiScale.large.scaleFactor;

/// The inspector's height at the default scale, split into the share its text
/// takes, which grows with the user's scale, and its padding and gaps.
const _inspectorTextHeight = 90.0;
const _inspectorFixedHeight = 90.0;

/// One pill segment of Settings and the page it opens in the list column.
class _SettingsCategory {
  final String title;
  final String subtitle;
  final Widget Function() screen;

  /// The glyph beside the title in EmbX's rail.
  final IconData icon;

  /// Off for a category whose settings never change the live preview, so the
  /// phone gives that room to the list.
  final bool preview;

  const _SettingsCategory(
    this.title,
    this.subtitle,
    this.screen, {
    this.preview = true,
    this.icon = Icons.settings_outlined,
  });
}

/// A category page that is a short list of entries rather than settings:
/// Administration, and the way out of Kids Mode.
class _SettingsEntryListScreen extends StatelessWidget {
  final String title;
  final List<_PanelEntry> entries;

  const _SettingsEntryListScreen({required this.title, required this.entries});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: buildSettingsAppBar(context, Text(title)),
      body: ListView(
        children: [
          adaptiveListSection(
            children: [for (final entry in entries) _PanelEntryTile(entry: entry)],
          ),
        ],
      ),
    );
  }
}

/// Settings with its live preview. The categories sit in the app's pill tabs,
/// the chosen category's screens run in their own navigator in a list column,
/// and the preview beside it (above it on a phone) redraws the screen the
/// focused setting changes.
class SettingsSidePanel extends ConsumerStatefulWidget
    with FullScreenSettingsContent {
  const SettingsSidePanel({super.key});

  @override
  ConsumerState<SettingsSidePanel> createState() => _SettingsSidePanelState();
}

class _SettingsSidePanelState extends ConsumerState<SettingsSidePanel>
    with HingeAware {
  final _preview = SettingsPreviewController();
  final _caption = EmbxCaptionController();
  final _listNavKey = GlobalKey<NavigatorState>();
  final _listScope = FocusScopeNode(debugLabel: 'SettingsListColumn');
  final _pillFocus = FocusNode(debugLabel: 'SettingsCategoryPill');
  final _searchController = TextEditingController();
  final _searchFieldFocus = FocusNode(debugLabel: 'SettingsSearchField');
  final _searchTvFieldKey = GlobalKey<CustomTVTextFieldState>();
  final _scenesFocus = FocusNode(debugLabel: 'SettingsPreviewScenes');
  final _railFocus = <FocusNode>[];

  /// The setting Right crossed to the scenes from, for Left and Back to
  /// return to.
  FocusNode? _scenesReturnFocus;
  String _query = '';
  List<_SettingsCategory> _categories = const [];
  int _categoryIndex = 0;
  String? _shownCategory;

  /// On a TV the list can't take focus while the pill or search has it, so a
  /// category screen's own initial focus doesn't pull the D-pad off the pill
  /// while categories are being browsed.
  bool _topBarFocused = PlatformDetection.useLeanbackUi;

  /// Whether a phone shows a section in place of the list of them, and
  /// whether it shows the search.
  bool _sectionOpen = false;
  bool _searchOpen = false;

  bool get _tv => PlatformDetection.useLeanbackUi;
  bool get _phone => PlatformDetection.useMobileUi;

  /// Turns Kids Mode off once the PIN checks out. The PIN is the whole
  /// boundary, so a missing one leaves the mode on rather than opening it up.
  Future<void> _exitKidsMode(BuildContext context) async {
    final userId = GetIt.instance<SessionRepository>().activeUserId ?? '';
    final pin = PinCodeUtil.kidsMode(GetIt.instance<PreferenceStore>(), userId);

    if (!pin.isPinEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).kidsModeNoPin)),
      );
      return;
    }
    final verified = await PinEntryDialog.show(
      context,
      mode: PinEntryMode.verify,
      onVerify: pin.verifyPin,
      onFailedAttempt: pin.registerFailedAttempt,
      lockoutRemaining: () => pin.lockoutRemaining,
    );
    if (!verified) return;
    await _turnOffKidsMode(pin);
  }

  Future<void> _turnOffKidsMode(PinCodeUtil pin) async {
    await GetIt.instance<UserPreferences>().set(
      UserPreferences.kidsModeEnabled,
      false,
    );
    // The PIN belonged to this stretch of the mode. Clearing it means the next
    // time Kids Mode goes on, someone picks a code for it rather than a
    // forgotten one still quietly being the way out.
    await pin.removePin();
  }

  /// The grown-ups a child can ask, on a server that can notify them.
  List<String> _kidsAskTitles() {
    final getIt = GetIt.instance;
    if (!getIt.isRegistered<PluginSyncService>() ||
        !getIt<PluginSyncService>().notificationCenter) {
      return const [];
    }
    return kidsGrownUpTitles(
      getIt<UserPreferences>().get(UserPreferences.kidsModeGrownUps),
    );
  }

  Future<void> _askGrownUps(BuildContext context, List<String> titles) async {
    final getIt = GetIt.instance;
    final approvedBy = await KidsAskDialog.show(
      context,
      api: KidsAskApi(getIt<MediaServerClient>()),
      profile: getIt<PluginSyncService>().syncProfile,
      titles: titles,
    );
    if (approvedBy == null) return;
    final userId = getIt<SessionRepository>().activeUserId ?? '';
    await _turnOffKidsMode(
      PinCodeUtil.kidsMode(getIt<PreferenceStore>(), userId),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).kidsModeAskYes(approvedBy)),
      ),
    );
  }

  /// The category row on a TV, the pill elsewhere.
  void _focusTopBar() {
    if (!_tv) {
      _pillFocus.requestFocus();
      return;
    }
    _syncRailFocus();
    if (_categoryIndex < _railFocus.length) {
      _railFocus[_categoryIndex].requestFocus();
    }
  }

  bool get _topBarHasFocus =>
      _tv ? _railFocus.any((node) => node.hasFocus) : _pillFocus.hasFocus;

  void _syncRailFocus() {
    while (_railFocus.length < _categories.length) {
      _railFocus.add(FocusNode(debugLabel: 'SettingsRail${_railFocus.length}'));
    }
    while (_railFocus.length > _categories.length) {
      _railFocus.removeLast().dispose();
    }
  }

  Future<void> _confirmSignOut() =>
      confirmSignOut(context, beforeLeave: _closeSettingsPanel);

  void _closeSettingsPanel() {
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    if (rootNavigator.canPop()) {
      rootNavigator.pop();
    }
  }

  @override
  void initState() {
    super.initState();
    SettingsPanel.backHandlers.add(_handleBack);
    _searchController.addListener(_onSearchChanged);
    _pillFocus.addListener(_onPillFocusChanged);
    if (PlatformDetection.useDesktopUi) {
      // Attached to the node so it runs before the text field consumes the
      // key. Down leaves the field for the list, left and right stay caret
      // moves.
      _searchFieldFocus.onKeyEvent = _onDesktopSearchKey;
    }
    if (!_phone) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusTopBar();
      });
    }
  }

  @override
  void dispose() {
    SettingsPanel.backHandlers.remove(_handleBack);
    _preview.dispose();
    _caption.dispose();
    _listScope.dispose();
    _pillFocus.dispose();
    _scenesFocus.dispose();
    for (final node in _railFocus) {
      node.dispose();
    }
    _searchController.dispose();
    _searchFieldFocus.dispose();
    super.dispose();
  }

  /// Back leaves the scenes for the setting they were reached from, then
  /// pops the list column, then (on a TV or desktop) returns to the category
  /// pill, and only then lets the panel close.
  bool _handleBack() {
    if (_scenesFocus.hasFocus) {
      _leaveScenes();
      return true;
    }
    final navigator = _listNavKey.currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
      return true;
    }
    if (_sectionOpen || _searchOpen) {
      _showPhoneHome();
      return true;
    }
    if (!_phone && !_topBarHasFocus) {
      _focusTopBar();
      return true;
    }
    return false;
  }

  void _showPhoneHome() {
    _searchController.clear();
    _shownCategory = null;
    setState(() => _sectionOpen = _searchOpen = false);
  }

  void _openPhoneSection(int index) {
    _searchController.clear();
    _describeCategory(_categories[index]);
    setState(() {
      _categoryIndex = index;
      _sectionOpen = true;
      _searchOpen = false;
    });
  }

  void _openPhoneSearch() {
    setState(() => _searchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFieldFocus.requestFocus();
    });
  }

  /// Opens the section a search result belongs to, with [screen] over it
  /// unless the section's own page is the result.
  void _openPhoneResult(
    AppLocalizations l10n,
    List<String> path,
    Widget screen,
  ) {
    final subtitles = path.length > 1 && path[1] == l10n.subtitles;
    final title = subtitles
        ? l10n.subtitles
        : switch (path.firstOrNull) {
            final first when first == l10n.account => _accountTitle,
            final first
                when first == l10n.aboutTitle || first == l10n.storage =>
              _aboutTitle,
            final first => first,
          };
    final index = _categories.indexWhere((c) => c.title == title);
    _openPhoneSection(index < 0 ? 0 : index);
    final own = subtitles ? 2 : 1;
    if (path.length <= own && path.firstOrNull != l10n.storage) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final list = _listNavKey.currentContext;
      if (list == null) return;
      unawaited(list.pushSettingsScreen(screen, previewPath: path));
    });
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim();
    if (query == _query) return;
    setState(() => _query = query);
    if (_phone) return;
    // If the focused result just filtered away, fall back to the field so the
    // d-pad is never stranded on a dead node. Skipped while the TV keyboard
    // is up so it cannot pull key events away from the keyboard grid.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (CustomTVTextField.isKeyboardVisibleNotifier.value) return;
      final primary = FocusManager.instance.primaryFocus;
      if (primary == null || primary.context == null) {
        _searchFieldFocus.requestFocus();
      }
    });
  }

  KeyEventResult _onDesktopSearchKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey.isDownKey) {
      _enterList();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _onTvSearchKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey.isDownKey) {
      _enterList();
      return KeyEventResult.handled;
    }
    if (event.logicalKey.isLeftKey) {
      _focusTopBar();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Up past the top of a settings page climbs to the pill, and Right past a
  /// setting's own controls crosses to the preview's scenes. Pickers
  /// open over the list keep their own keys.
  KeyEventResult _onListKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_tv) return _onTvListKey(event);
    final up = event.logicalKey.isUpKey;
    // Only a fresh press crosses, so holding Right along a row stops at its
    // end instead of running on into the scenes.
    final right = event.logicalKey.isRightKey && event is KeyDownEvent;
    if (!up && !right) return KeyEventResult.ignored;
    final primary = FocusManager.instance.primaryFocus;
    final primaryContext = primary?.context;
    if (primary == null || primaryContext == null) {
      return KeyEventResult.ignored;
    }
    if (ModalRoute.of(primaryContext) is! PageRoute) {
      return KeyEventResult.ignored;
    }
    if (primary.focusInDirection(
      up ? TraversalDirection.up : TraversalDirection.right,
    )) {
      return KeyEventResult.handled;
    }
    if (up) {
      _focusTopBar();
    } else {
      _scenesReturnFocus = primary;
      _scenesFocus.requestFocus();
    }
    return KeyEventResult.handled;
  }

  /// BK's rail: Left past a page's own controls goes back to its section.
  KeyEventResult _onTvListKey(KeyEvent event) {
    if (!event.logicalKey.isLeftKey) return KeyEventResult.ignored;
    final primary = FocusManager.instance.primaryFocus;
    final primaryContext = primary?.context;
    if (primary == null || primaryContext == null) {
      return KeyEventResult.ignored;
    }
    if (ModalRoute.of(primaryContext) is! PageRoute) {
      return KeyEventResult.ignored;
    }
    if (!primary.focusInDirection(TraversalDirection.left)) _focusTopBar();
    return KeyEventResult.handled;
  }

  void _leaveScenes() {
    final back = _scenesReturnFocus;
    if (back != null && back.context?.mounted == true) {
      back.requestFocus();
    } else {
      _enterList();
    }
  }

  /// The inspector speaks for the category while the pill has focus, since
  /// nothing else on screen says what the category holds.
  void _onPillFocusChanged() {
    if (_topBarHasFocus && _categoryIndex < _categories.length) {
      _describeCategory(_categories[_categoryIndex]);
    }
  }

  void _enterList() {
    if (_tv && _topBarFocused) setState(() => _topBarFocused = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _listScope.requestFocus();
      // A page that hasn't been focused yet has nothing to restore, so step
      // onto its first tile.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final primary = FocusManager.instance.primaryFocus;
        if (primary is FocusScopeNode && _listScope.hasFocus) {
          primary.nextFocus();
        }
      });
    });
  }

  /// A press in the page takes the keys there too, so a picker it opens
  /// answers them.
  void _pointedAtList() {
    if (!_topBarFocused) return;
    setState(() => _topBarFocused = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _listScope.requestFocus();
    });
  }

  void _selectCategory(int index) {
    if (index < 0 || index >= _categories.length) return;
    if (index == _categoryIndex && _shownCategory == _categories[index].title) {
      return;
    }
    final keepPill = _topBarHasFocus;
    setState(() => _categoryIndex = index);
    _showCategory(_categories[index]);
    if (keepPill) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusTopBar();
      });
    }
  }

  void _showCategory(_SettingsCategory category) {
    traceNextFrame('mf.settings.open');
    _describeCategory(category);
    _shownCategory = category.title;
    final screen = category.screen();
    _listNavKey.currentState?.pushAndRemoveUntil(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => SettingsPreviewPath(
          path: [category.title],
          child: SettingsCategoryRoot(child: _withPaneInfo(category, screen)),
        ),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
      (_) => false,
    );
  }

  /// A section's first page shows the section's glyph and line in its
  /// header, as BK's do.
  Widget _withPaneInfo(_SettingsCategory category, Widget screen) => _tv
      ? EmbxPaneInfo(
          icon: category.icon,
          blurb: category.subtitle,
          child: screen,
        )
      : screen;

  /// The inspector speaks for the category until a setting takes focus.
  void _describeCategory(_SettingsCategory category) {
    _preview.focus(
      SettingsPreviewEntry(title: category.title, description: category.subtitle),
    );
  }

  List<_SettingsCategory> _buildCategories(
    AppLocalizations l10n, {
    required bool kidsMode,
    required bool showAdmin,
  }) {
    // Kids Mode leaves one entry standing. Hiding settings outright would
    // leave no way back, and a hidden gesture is worse than an obvious tile.
    if (kidsMode) {
      final askTitles = _kidsAskTitles();
      return [
        _SettingsCategory(
          l10n.kidsMode,
          l10n.kidsModeExitSubtitle,
          () => _SettingsEntryListScreen(
            title: l10n.kidsMode,
            entries: [
              if (askTitles.isNotEmpty)
                _PanelEntry(
                  icon: Icons.front_hand_outlined,
                  title: l10n.kidsModeAsk(kidsGrownUpNames(askTitles, l10n)),
                  subtitle: l10n.kidsModeAskSubtitle,
                  onTap: () => unawaited(_askGrownUps(context, askTitles)),
                ),
              _PanelEntry(
                icon: Icons.lock_open,
                title: l10n.kidsModeExit,
                subtitle: l10n.kidsModeExitSubtitle,
                onTap: () => unawaited(_exitKidsMode(context)),
              ),
            ],
          ),
          preview: false,
        ),
      ];
    }
    if (_tv) return _embxCategories(l10n);
    if (_phone) return _phoneCategories(l10n, showAdmin: showAdmin);
    return [
      if (showAdmin)
        _SettingsCategory(
          l10n.administration,
          l10n.settingsAdministrationSubtitle,
          () => _SettingsEntryListScreen(
            title: l10n.administration,
            entries: [
              _PanelEntry(
                icon: Icons.admin_panel_settings,
                title: l10n.administration,
                subtitle: l10n.settingsAdministrationSubtitle,
                onTap: () {
                  _closeSettingsPanel();
                  context.navigateTopLevel(Destinations.admin);
                },
              ),
            ],
          ),
          preview: false,
        ),
      _SettingsCategory(
        l10n.account,
        l10n.settingsAccountSubtitle,
        () => const _AccountScreen(),
        preview: false,
      ),
      _SettingsCategory(
        l10n.general,
        l10n.settingsGeneralSubtitle,
        () => const _GeneralScreen(),
      ),
      _SettingsCategory(
        l10n.appearance,
        l10n.settingsAppearanceSubtitle,
        () => const _AppearanceScreen(),
      ),
      _SettingsCategory(
        l10n.playback,
        l10n.settingsPlaybackSubtitle,
        () => const _PlaybackCategoryScreen(),
      ),
      // The image cache lives here, so the entry stays on every native
      // platform. The download sections inside gate themselves.
      if (!PlatformDetection.isWeb)
        _SettingsCategory(
          l10n.storage,
          l10n.settingsStorageSubtitle,
          () => const DownloadSettingsScreen(),
          preview: false,
        ),
      if (_integrationsOffered)
        _SettingsCategory(
          l10n.integrations,
          '${l10n.calendar}, ${l10n.notificationsTitle}',
          () => const _ServicesScreen(),
          preview: false,
        ),
      _SettingsCategory(
        l10n.aboutTitle,
        l10n.settingsAboutSubtitle,
        () => const _AboutCategoryScreen(),
        preview: false,
      ),
    ];
  }

  static const _accountTitle = 'Account & Server';
  static const _aboutTitle = 'Support & About';

  /// The TV's sections over the phone's own pages.
  List<_SettingsCategory> _phoneCategories(
    AppLocalizations l10n, {
    required bool showAdmin,
  }) {
    final [general, appearance, playback, subtitles, account, about] =
        _embxCategories(l10n);
    _SettingsCategory section(
      _SettingsCategory tv,
      Widget Function() screen, {
      bool preview = true,
    }) => _SettingsCategory(
      tv.title,
      tv.subtitle,
      screen,
      icon: tv.icon,
      preview: preview,
    );
    return [
      section(general, () => const _GeneralScreen()),
      section(appearance, () => const _AppearanceScreen()),
      section(playback, () => const _PlaybackCategoryScreen()),
      section(subtitles, () => const SubtitleSettingsScreen()),
      section(
        account,
        () => _AccountScreen(
          onOpenAdmin: showAdmin
              ? () {
                  _closeSettingsPanel();
                  context.navigateTopLevel(Destinations.admin);
                }
              : null,
        ),
        preview: false,
      ),
      if (_integrationsOffered)
        _SettingsCategory(
          l10n.integrations,
          '${l10n.calendar}, ${l10n.notificationsTitle}',
          () => const _ServicesScreen(),
          preview: false,
          icon: Icons.extension_outlined,
        ),
      section(about, () => const _AboutCategoryScreen(), preview: false),
    ];
  }

  /// EmbX's six sections, in the rail's order.
  List<_SettingsCategory> _embxCategories(AppLocalizations l10n) => [
    _SettingsCategory(
      l10n.general,
      'Startup, language and clock',
      () => const _EmbxGeneralPage(),
    ),
    _SettingsCategory(
      l10n.appearance,
      'Home, cards and title pages',
      () => const _EmbxAppearancePage(),
      icon: Icons.palette_outlined,
    ),
    _SettingsCategory(
      l10n.playback,
      'Quality, audio and episodes',
      () => const _EmbxPlaybackPage(),
      icon: Icons.smart_display_outlined,
    ),
    _SettingsCategory(
      l10n.subtitles,
      'Tracks and caption style',
      () => const _EmbxSubtitlesPage(),
      icon: Icons.closed_caption_outlined,
    ),
    _SettingsCategory(
      _accountTitle,
      'Server, sign-in and parental controls',
      () => const _AccountScreen(),
      icon: Icons.person_outline,
    ),
    _SettingsCategory(
      _aboutTitle,
      'Help, version and legal',
      () => const _AboutCategoryScreen(),
      icon: Icons.info_outline,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final kidsMode = ref.watch(kidsModeProvider);
    // Not for a server EmbX can't administer.
    final showAdmin =
        !kidsMode &&
        !PlatformDetection.isTV &&
        ref.watch(isAdminProvider) &&
        adminServerSupported() &&
        activeServerSupports((f) => f.supportsAdmin);

    final previous = _shownCategory;
    _categories = _buildCategories(
      l10n,
      kidsMode: kidsMode,
      showAdmin: showAdmin,
    );
    // Keep the open category when the set changes around it, and swap the
    // page when the category itself went away (Kids Mode turning on or off).
    final kept = previous == null
        ? -1
        : _categories.indexWhere((c) => c.title == previous);
    if (kept >= 0) {
      _categoryIndex = kept;
    } else {
      _categoryIndex = _categoryIndex.clamp(0, _categories.length - 1);
      if (previous != null) {
        final category = _categories[_categoryIndex];
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showCategory(category);
        });
      }
    }

    if (_tv) {
      _syncRailFocus();
      return SettingsPreviewScope(
        controller: _preview,
        child: _buildTv(_buildListColumn(context, l10n, showAdmin, false)),
      );
    }

    if (_phone) {
      return SettingsPreviewScope(
        controller: _preview,
        child: _buildPhone(context, l10n, showAdmin, kidsMode),
      );
    }

    final searching = _query.isNotEmpty && !kidsMode;
    final list = _buildListColumn(context, l10n, showAdmin, searching);
    // The strip keeps a fixed height, so its labels stop growing at the scale
    // that still fits it. It measures its labels once, so a new scale gets a
    // fresh strip that measures them again.
    final pill = MediaQuery.withClampedTextScaling(
      maxScaleFactor: _pillMaxTextScale,
      child: SlidingPillTabs(
        key: ValueKey(MediaQuery.textScalerOf(context)),
        labels: [for (final category in _categories) category.title],
        selectedIndex: _categoryIndex,
        onChanged: _selectCategory,
        focusNode: _pillFocus,
        onVerticalNavigation: (isUp) {
          if (isUp) return false;
          _enterList();
          return true;
        },
        onExitRight: () => _searchFieldFocus.requestFocus(),
      ),
    );
    final search = _SettingsSearchField(
      controller: _searchController,
      focusNode: _searchFieldFocus,
      tvFieldKey: _searchTvFieldKey,
      hint: l10n.settingsSearchHint,
      onClear: _searchController.clear,
    );

    return SettingsPreviewScope(
      controller: _preview,
      child: _buildWide(context, l10n, pill, search, list),
    );
  }

  Widget _buildListColumn(
    BuildContext context,
    AppLocalizations l10n,
    bool showAdmin,
    bool searching,
  ) {
    Widget body = Stack(
      children: [
        Visibility(
          visible: !searching,
          maintainState: true,
          child: Navigator(
            key: _listNavKey,
            onGenerateRoute: (_) {
              final category = _categories[_categoryIndex];
              _shownCategory = category.title;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _preview.focused == null) {
                  _describeCategory(category);
                }
              });
              return MaterialPageRoute<void>(
                builder: (_) => SettingsPreviewPath(
                  path: [category.title],
                  child: SettingsCategoryRoot(
                    child: _withPaneInfo(category, category.screen()),
                  ),
                ),
              );
            },
          ),
        ),
        if (searching)
          Positioned.fill(child: _buildSearchResults(context, l10n, showAdmin)),
      ],
    );
    body = FocusScope(node: _listScope, child: body);
    if (_tv) {
      body = ExcludeFocus(
        excluding: _topBarFocused,
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: _onListKey,
          child: body,
        ),
      );
      if (PlatformDetection.isPc) {
        body = Listener(onPointerDown: (_) => _pointedAtList(), child: body);
      }
    }
    return body;
  }

  /// BK's Settings: the rail on the left, the open section's page beside it.
  Widget _buildTv(Widget list) {
    final rail = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (focused != _topBarFocused) {
          setState(() => _topBarFocused = focused);
        }
      },
      child: _EmbxSettingsRail(
        categories: _categories,
        selectedIndex: _categoryIndex,
        categoryFocus: _railFocus,
        onCategoryFocused: _selectCategory,
        onCategoryEntered: (index) {
          _selectCategory(index);
          _enterList();
        },
        onSignOut: () => unawaited(_confirmSignOut()),
        onClose: _closeSettingsPanel,
      ),
    );
    return EmbxSettingsScope(
      child: EmbxCaptionScope(
        controller: _caption,
        child: Theme(
          data: Theme.of(context).copyWith(
            scaffoldBackgroundColor: Colors.transparent,
          ),
          child: EmbxSettingsCanvas(
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(53, 48, 53, 29),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: _EmbxSettingsRail.width, child: rail),
                    const SizedBox(width: 31),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: PcScrollbar.everywhere(list)),
                          EmbxCaptionBar(controller: _caption),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWide(
    BuildContext context,
    AppLocalizations l10n,
    Widget pill,
    Widget search,
    Widget list,
  ) {
    final topBar = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (_tv && focused != _topBarFocused) {
          setState(() => _topBarFocused = focused);
        }
      },
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            // A TV leaves with its remote's Back, but desktop needs a way out.
            if (!_tv) ...[
              BackButton(
                color: AppColorScheme.onSurface,
                onPressed: _closeSettingsPanel,
              ),
              const SizedBox(width: 8),
            ],
            Text(
              l10n.settings,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: AppColorScheme.onSurface,
              ),
            ),
            const SizedBox(width: 24),
            Expanded(child: Center(child: pill)),
            const SizedBox(width: 16),
            SizedBox(
              width: 230,
              child: _tv
                  ? Focus(
                      canRequestFocus: false,
                      skipTraversal: true,
                      onKeyEvent: _onTvSearchKey,
                      child: search,
                    )
                  : search,
            ),
          ],
        ),
      ),
    );

    return Material(
      color: AppColorScheme.background.withValues(alpha: 0.96),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 20, 32, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              topBar,
              const SizedBox(height: 18),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 440,
                      child: ClipRRect(
                        borderRadius: AppRadius.circular(20),
                        child: ColoredBox(
                          color: AppColorScheme.surface,
                          child: list,
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(child: _buildPreviewPane(context)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The live preview with the focused setting's description under it.
  ///
  /// [sideBySide] puts the description beside the preview, for a pane too
  /// short to stack them without shrinking the preview to a thumbnail.
  Widget _buildPreviewPane(BuildContext context, {bool sideBySide = false}) {
    final preview = SettingsLivePreview(
      sceneFocus: _tv ? _scenesFocus : null,
      onLeaveScenes: _leaveScenes,
      // Up climbs to the category pill and Down stays.
      onScenesVertical: (isUp) {
        if (isUp) _focusTopBar();
        return true;
      },
    );
    Widget inspector({double? height, ScrollPhysics? physics}) => Container(
      height: height,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      decoration: BoxDecoration(
        color: AppColorScheme.surface,
        borderRadius: AppRadius.circular(18),
      ),
      child: SingleChildScrollView(
        physics: physics,
        child: const SettingsPreviewInspector(),
      ),
    );
    if (sideBySide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 3, child: preview),
          const SizedBox(width: 16),
          Expanded(flex: 2, child: inspector()),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: preview),
        const SizedBox(height: 16),
        // A fixed height, so the preview above doesn't resize as
        // descriptions get longer or shorter.
        inspector(
          height:
              _inspectorFixedHeight +
              MediaQuery.textScalerOf(context).scale(_inspectorTextHeight),
          physics: const NeverScrollableScrollPhysics(),
        ),
      ],
    );
  }

  Widget _buildPhone(
    BuildContext context,
    AppLocalizations l10n,
    bool showAdmin,
    bool kidsMode,
  ) {
    final Widget page;
    if (_searchOpen && !kidsMode) {
      page = Column(
        children: [
          _PhoneSearchHeader(
            onBack: _showPhoneHome,
            field: _SettingsSearchField(
              controller: _searchController,
              focusNode: _searchFieldFocus,
              tvFieldKey: _searchTvFieldKey,
              hint: l10n.settingsSearchHint,
              onClear: _searchController.clear,
            ),
          ),
          Expanded(
            child: _query.isEmpty
                ? const SizedBox.shrink()
                : _buildSearchResults(context, l10n, showAdmin),
          ),
        ],
      );
    } else if (_sectionOpen) {
      page = _buildPhoneSection(context, l10n, showAdmin);
    } else {
      page = _PhoneSettingsHome(
        categories: _categories,
        onOpen: _openPhoneSection,
        onClose: _closeSettingsPanel,
        onSearch: kidsMode ? null : _openPhoneSearch,
        onSignOut: kidsMode ? null : () => unawaited(_confirmSignOut()),
      );
    }
    return Scaffold(
      backgroundColor: AppColorScheme.background,
      // An opened folding phone keeps the clock in a screen corner, over the
      // end of the header.
      body: SafeArea(
        bottom: false,
        child: _PhoneSettingsFrame(child: page),
      ),
    );
  }

  Widget _buildPhoneSection(
    BuildContext context,
    AppLocalizations l10n,
    bool showAdmin,
  ) {
    final prefs = GetIt.instance<UserPreferences>();
    final previewHidden = prefs.get(UserPreferences.settingsPreviewHidden);
    final category = _categories[_categoryIndex];
    final list = _buildListColumn(context, l10n, showAdmin, false);
    final header = _PhoneSettingsHeader(
      onBack: _handleBack,
      title: category.title,
    );
    final preview = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: _PhoneLivePreview(
        hidden: previewHidden,
        onToggle: () async {
          await prefs.set(
            UserPreferences.settingsPreviewHidden,
            !previewHidden,
          );
          if (mounted) setState(() {});
        },
      ),
    );
    // An opened folding phone or a tablet on its side has the room desktop
    // uses to keep the preview beside the list.
    final size = MediaQuery.sizeOf(context);
    final twoPane =
        PlatformDetection.hasTabletSizedScreen(size) &&
        size.width > size.height;
    // Half open like a laptop, the preview stands on the upper half and the
    // settings lie on the lower one.
    if (DeviceHinge.isLaptopPosture(context)) {
      return DeviceHinge.splitAtFold(
        context,
        topOffset: MediaQuery.paddingOf(context).top,
        upper: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: _buildPreviewPane(context, sideBySide: true),
        ),
        lower: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [header, Expanded(child: list)],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        if (twoPane)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: list),
                  const SizedBox(width: 16),
                  Expanded(child: _buildPreviewPane(context)),
                ],
              ),
            ),
          )
        else if (category.preview &&
            !previewHidden &&
            PhoneDetail.isShort(context))
          // Over the list, it would leave a phone on its side no list at all.
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: list),
                Expanded(flex: 2, child: SingleChildScrollView(child: preview)),
              ],
            ),
          )
        else ...[
          if (category.preview) preview,
          Expanded(child: list),
        ],
      ],
    );
  }

  Widget _buildSearchResults(
    BuildContext context,
    AppLocalizations l10n,
    bool showAdmin,
  ) {
    // Set by the result being opened, so its screen keeps its real place in
    // Settings rather than the category it was searched from.
    List<String>? openingPath;
    final index = _buildSettingsSearchIndex(
      l10n: l10n,
      showAdmin: showAdmin,
      showThemeEditor: _showThemeEditorEntry,
      push: (screen) {
        if (_phone) {
          _openPhoneResult(l10n, openingPath ?? const [], screen);
          return;
        }
        final navigatorContext = _listNavKey.currentContext;
        _searchController.clear();
        if (navigatorContext == null) return;
        unawaited(
          navigatorContext.pushSettingsScreen(
            screen,
            returnFocus: _pillFocus,
            previewPath: openingPath,
          ),
        );
      },
      openAdmin: () {
        _closeSettingsPanel();
        context.navigateTopLevel(Destinations.admin);
      },
      openThemeEditor: () => unawaited(_openThemeEditor(context)),
    );
    final results = _filterSettingsIndex(index, _query);
    if (results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(l10n.noResultsForQuery(_query)),
        ),
      );
    }
    return ListView(
      children: [
        adaptiveListSection(
          children: [
            for (final result in results)
              _TvSettingsListTile(
                key: ValueKey(result.id),
                leading: Icon(result.icon),
                title: Text(result.title),
                subtitle: result.subtitle.isEmpty
                    ? null
                    : Text(result.subtitle),
                onTap: () {
                  if (_phone) {
                    _searchFieldFocus.unfocus();
                  }
                  openingPath = result.path;
                  result.onOpen();
                },
              ),
          ],
        ),
      ],
    );
  }
}

/// The phone's preview strip: the show/hide toggle ahead of the scenes, the
/// mock screen at the phone's own proportions, and the touched setting spelled
/// out beside it. Hidden leaves only the scenes row, so the toggle stays put.
class _PhoneLivePreview extends StatelessWidget {
  final bool hidden;
  final VoidCallback onToggle;

  const _PhoneLivePreview({required this.hidden, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final controller = context
        .dependOnInheritedWidgetOfExactType<SettingsPreviewScope>()
        ?.notifier;
    if (controller == null) return const SizedBox.shrink();
    final scenes = SettingsPreviewScenes(
      controller: controller,
      onSceneTap: hidden ? onToggle : null,
      leading: IconButton(
        tooltip: AppLocalizations.of(context).settingsLivePreview,
        isSelected: !hidden,
        visualDensity: VisualDensity.compact,
        iconSize: 20,
        icon: const Icon(Icons.visibility_off_outlined),
        selectedIcon: const Icon(Icons.visibility_outlined),
        onPressed: onToggle,
      ),
    );
    if (hidden) return scenes;
    final landscape = controller.scene == SettingsPreviewScene.player;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        scenes,
        const SizedBox(height: 10),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: landscape
              ? const SizedBox(
                  height: 168,
                  child: Center(child: SettingsLivePreview(showHeader: false)),
                )
              : SizedBox(
                  height: 250,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      SettingsLivePreview(showHeader: false),
                      SizedBox(width: 14),
                      Expanded(
                        child: SingleChildScrollView(
                          child: SettingsPreviewInspector(),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
