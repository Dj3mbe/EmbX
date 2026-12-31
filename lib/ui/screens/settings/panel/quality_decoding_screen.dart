part of '../settings_side_panel.dart';

class _QualityDecodingScreen extends StatelessWidget {
  const _QualityDecodingScreen({this.embedded = false});

  /// Drawn as Playback → Advanced shows it: BK's rows first, in its order.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isAndroidTv = PlatformDetection.isAndroid && PlatformDetection.isTV;
    final bufferAhead = StringPickerPreferenceTile(
      preference: UserPreferences.bufferAhead,
      title: l10n.bufferAhead,
      description: l10n.bufferAheadDescription,
      icon: Icons.downloading,
      options: {
        'default': l10n.defaultLabel,
        '15': l10n.fifteenSeconds,
        '30': l10n.thirtySeconds,
        '60': l10n.durationMinutes(1),
        '120': l10n.durationMinutes(2),
        '300': l10n.durationMinutes(5),
        '600': l10n.durationMinutes(10),
        'whole': l10n.bufferAheadWholeVideo,
      },
    );
    final softwareDecoders = SwitchPreferenceTile(
      preference: UserPreferences.preferExoPlayerFfmpeg,
      title: l10n.preferSoftwareDecoders,
      subtitle: l10n.preferSoftwareDecodersSubtitle,
      icon: Icons.memory,
    );
    final hevcSoftware = SwitchPreferenceTile(
      preference: UserPreferences.hevcSoftwareDirectPlay,
      title: l10n.hevcSoftwareDirectPlay,
      subtitle: l10n.hevcSoftwareDirectPlaySubtitle,
      icon: Icons.memory,
    );
    final refreshRate = EnumPreferenceTile<RefreshRateSwitchingBehavior>(
      preference: UserPreferences.refreshRateSwitchingBehavior,
      title: embedded
          ? 'Match Content Frame Rate'
          : l10n.refreshRateSwitching,
      icon: Icons.speed,
      labelOf: (v) => switch (v) {
        RefreshRateSwitchingBehavior.disabled => l10n.disabled,
        RefreshRateSwitchingBehavior.scaleOnTv => l10n.scaleOnTv,
        RefreshRateSwitchingBehavior.scaleOnDevice =>
          l10n.scaleOnDevice,
      },
    );
    final dvFallback = EnumPreferenceTile<DolbyVisionFallbackBehavior>(
      preference: UserPreferences.dolbyVisionFallbackBehavior,
      title: l10n.settingsDolbyVisionFallback,
      description:
          'Dolby Vision titles play their HDR10 picture on a '
          'device or TV without Dolby Vision.',
      icon: Icons.hdr_strong,
      // No server transcode: the HDR10 picture plays at once.
      values: const [
        DolbyVisionFallbackBehavior.ask,
        DolbyVisionFallbackBehavior.hdr10Fallback,
      ],
      labelOf: (v) => switch (v) {
        DolbyVisionFallbackBehavior.ask => 'Show a notice',
        DolbyVisionFallbackBehavior.hdr10Fallback ||
        DolbyVisionFallbackBehavior.transcode => 'Play quietly',
      },
    );
    final dvDirectPlay = EnumPreferenceTile<DolbyVisionProfile7DirectPlayBehavior>(
      preference:
          UserPreferences.dolbyVisionProfile7DirectPlayBehavior,
      title: l10n.settingsDolbyVisionProfile7DirectPlay,
      description:
          l10n.settingsDolbyVisionProfile7DirectPlayDescription,
      icon: Icons.movie_filter,
      labelOf: (v) => switch (v) {
        DolbyVisionProfile7DirectPlayBehavior.auto =>
          l10n.settingsAutoAftkrtEnabled,
        DolbyVisionProfile7DirectPlayBehavior.enabled =>
          l10n.settingsEnabledOnThisDevice,
        DolbyVisionProfile7DirectPlayBehavior.disabled =>
          l10n.settingsDisabledPreferTranscode,
      },
    );
    final dvHdr10Fallback = SwitchPreferenceTile(
      preference:
          UserPreferences.media3MapDolbyVisionProfile7ToHevc,
      title: embedded
          ? 'Profile 7 HDR10 Fallback'
          : l10n.mapDolbyVisionP7Title,
      subtitle: l10n.mapDolbyVisionP7Subtitle,
      icon: Icons.hdr_strong,
    );
    final dvStripHdr10Plus = SwitchPreferenceTile(
      preference:
          UserPreferences.media3StripDolbyVisionWithHdr10Plus,
      title: l10n.stripDolbyVisionHdr10PlusTitle,
      subtitle: l10n.stripDolbyVisionHdr10PlusSubtitle,
      icon: Icons.hdr_strong,
    );
    if (embedded) {
      return adaptiveListSection(
        children: [
          if (isAndroidTv) ...[
            EmbxRowHelp(_AdvancedHelp.frameRate, child: refreshRate),
            EmbxRowHelp(_AdvancedHelp.profile7Hdr10, child: dvHdr10Fallback),
            EmbxRowHelp(_AdvancedHelp.hevcLevel, child: const _HevcLevelTile()),
            EmbxRowHelp(_AdvancedHelp.profile7DirectPlay, child: dvDirectPlay),
            EmbxRowHelp(_AdvancedHelp.dolbyFallback, child: dvFallback),
            if (KnownDefects.hevcDoviHdr10PlusBug)
              EmbxRowHelp(_AdvancedHelp.stripHdr10Plus, child: dvStripHdr10Plus),
          ],
          if (!PlatformDetection.isWeb)
            EmbxRowHelp(_AdvancedHelp.bufferAhead, child: bufferAhead),
          if (isAndroidTv)
            EmbxRowHelp(_AdvancedHelp.softwareDecoders, child: softwareDecoders),
          if (PlatformDetection.offersHevcSoftwareDecode) hevcSoftware,
          if (DisplayHdrProbe.isSupported) const _RedetectDisplayTile(),
          if (PlatformDetection.isPc) const _PcHdrRows(),
        ],
      );
    }
    return _settingsBody(
      context,
      embedded: false,
      title: l10n.qualityAndDecoding,
      children: [
          _SectionHeader(l10n.streaming),
          adaptiveListSection(
            children: [
              StringPickerPreferenceTile(
                preference: UserPreferences.maxBitrate,
                title: l10n.maxStreamingBitrate,
                description: l10n.settingsMaxBitrateDescription,
                icon: Icons.network_check,
                options: {
                  'auto': l10n.auto,
                  '200': '200 Mbps',
                  '120': '120 Mbps',
                  '80': '80 Mbps',
                  '40': '40 Mbps',
                  '20': '20 Mbps',
                  '10': '10 Mbps',
                  '5': '5 Mbps',
                  '2': '2 Mbps',
                  '1': '1 Mbps',
                },
              ),
              EnumPreferenceTile<MaxVideoResolution>(
                preference: UserPreferences.maxVideoResolution,
                title: l10n.maxResolution,
                description: l10n.settingsMaxResolutionDescription,
                icon: Icons.high_quality,
                labelOf: (v) => switch (v) {
                  MaxVideoResolution.auto => l10n.auto,
                  MaxVideoResolution.res480p => '480p',
                  MaxVideoResolution.res720p => '720p',
                  MaxVideoResolution.res1080p => '1080p',
                  MaxVideoResolution.res2160p => '2160p (4K)',
                },
              ),
              if (!PlatformDetection.isWeb) bufferAhead,
            ],
          ),

          _SectionHeader(l10n.settingsDecodingAndRenderingSection),
          adaptiveListSection(
            children: [
              // Hidden on Apple TV: AetherEngine always uses VideoToolbox for
              // hardware-capable codecs and software decode otherwise, so there
              // is no user-facing toggle to honor.
              if (!PlatformDetection.isWeb && !PlatformDetection.isAppleTV)
                SwitchPreferenceTile(
                  preference: UserPreferences.hardwareDecoding,
                  title: l10n.hardwareDecoding,
                  subtitle: l10n.hardwareDecodingSubtitle,
                  icon: Icons.memory,
                ),
              if (isAndroidTv) softwareDecoders,
              if (PlatformDetection.offersHevcSoftwareDecode)
                hevcSoftware,
              if (PlatformDetection.offersAv1SoftwareUhd)
                SwitchPreferenceTile(
                  preference: UserPreferences.av1SoftwareUhdDirectPlay,
                  title: l10n.av1SoftwareUhdDirectPlay,
                  subtitle: l10n.av1SoftwareUhdDirectPlaySubtitle,
                  icon: Icons.memory,
                ),
              if (PlatformDetection.isApple || PlatformDetection.isAppleTV) ...[
                SwitchPreferenceTile(
                  preference: UserPreferences.upscaleLowResolutionVideo,
                  title: l10n.upscaleLowResolutionVideo,
                  subtitle: l10n.upscaleLowResolutionVideoSubtitle,
                  icon: Icons.high_quality,
                ),
                SwitchPreferenceTile(
                  preference: UserPreferences.upscaleFullHdVideo,
                  title: l10n.upscaleFullHdVideo,
                  subtitle: l10n.upscaleFullHdVideoSubtitle,
                  icon: Icons.hd,
                ),
                SwitchPreferenceTile(
                  preference: UserPreferences.upscaleAnimationLineArt,
                  title: l10n.upscaleAnimationLineArt,
                  subtitle: l10n.upscaleAnimationLineArtSubtitle,
                  icon: Icons.brush,
                ),
              ],
              if (PlatformDetection.isAppleTV || PlatformDetection.isMacOS)
                StringPickerPreferenceTile(
                  preference: UserPreferences.hdrToneMapPeakNits,
                  title: l10n.hdrToneMapping,
                  description: l10n.hdrToneMappingDescription,
                  icon: Icons.hdr_on,
                  options: {
                    'off': l10n.off,
                    '400': '400 nits',
                    '600': '600 nits',
                    '800': '800 nits',
                    '1000': '1000 nits',
                    '1500': '1500 nits',
                  },
                ),
              if (isAndroidTv) const _HevcLevelTile(),
              if (DisplayHdrProbe.isSupported) const _RedetectDisplayTile(),
              if (PlatformDetection.isAppleTV)
                SwitchPreferenceTile(
                  preference: UserPreferences.cadenceSlowdown,
                  title: l10n.cadenceSlowdown,
                  subtitle: l10n.cadenceSlowdownSubtitle,
                  icon: Icons.speed,
                ),
              if (isAndroidTv) refreshRate,
              SliderPreferenceTile(
                preference: UserPreferences.videoStartDelay,
                title: l10n.settingsVideoStartDelay,
                icon: Icons.schedule,
                min: 0,
                max: 5000,
                divisions: 20,
                labelOf: (v) => l10n.settingsMillisecondsValue(v.round()),
              ),
              if (PlatformDetection.isWindows) _autoHdrTile(l10n),
              if (PlatformDetection.supportsNativeHdrWindow)
                EnumPreferenceTile<VideoRenderer>(
                  preference: UserPreferences.videoRenderer,
                  title: l10n.videoRenderer,
                  description: l10n.videoRendererDescription,
                  icon: Icons.layers_outlined,
                  labelOf: (v) => switch (v) {
                    VideoRenderer.nativeWindow =>
                      l10n.videoRendererNativeWindow,
                    VideoRenderer.nativeHdrOnly =>
                      l10n.videoRendererNativeHdrOnly,
                    VideoRenderer.inApp => l10n.videoRendererInApp,
                  },
                ),
            ],
          ),

          if (isAndroidTv) ...[
            _SectionHeader(l10n.dolbyVision),
            adaptiveListSection(
              children: [
                dvFallback,
                dvDirectPlay,
                dvHdr10Fallback,
                if (KnownDefects.hevcDoviHdr10PlusBug) dvStripHdr10Plus,
              ],
            ),
          ],
      ],
    );
  }
}

Widget _autoHdrTile(AppLocalizations l10n, {bool enabled = true}) =>
    EnumPreferenceTile<AutoHdrSwitchingBehavior>(
      preference: UserPreferences.autoHdrSwitchingBehavior,
      title: l10n.autoHdrSwitching,
      description: l10n.autoHdrSwitchingDescription,
      icon: Icons.hdr_strong,
      enabled: enabled,
      labelOf: (v) => switch (v) {
        AutoHdrSwitchingBehavior.disabled => l10n.disabled,
        AutoHdrSwitchingBehavior.whenFullscreen => l10n.whenFullscreen,
        AutoHdrSwitchingBehavior.always => l10n.always,
      },
    );

/// HDR on a PC follows Windows. These say when Windows should turn it on, and
/// that the screen isn't one for it.
class _PcHdrRows extends _EmbxRebuilding {
  const _PcHdrRows();

  @override
  Widget buildPage(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sdr = _embxPrefs.get(UserPreferences.pcScreenIsSdr);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        EmbxRowHelp(
          _AdvancedHelp.autoHdr,
          child: _autoHdrTile(l10n, enabled: !sdr),
        ),
        const SizedBox(height: EmbxSettingsMetrics.rowGap),
        EmbxRowHelp(
          _AdvancedHelp.notHdr,
          child: EmbxSwitchRow(
            title: pcWords(l10n.settingsDisplayIsSdr),
            value: sdr,
            onChanged: (on) => unawaited(
              _embxPrefs.set(UserPreferences.pcScreenIsSdr, on),
            ),
          ),
        ),
      ],
    );
  }
}
