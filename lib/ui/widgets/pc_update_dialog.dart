import 'dart:async';
import 'dart:io';

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';

import '../../data/services/app_update_service.dart';
import '../../data/services/pc_updates.dart';
import 'overlay_sheet.dart';
import 'settings/embx_settings_style.dart';
import 'settings/preference_tiles.dart' show withBackClose;

/// Offers [update] on Windows and, once Update is pressed, downloads and
/// installs it.
Future<void> showPcUpdate(
  BuildContext context,
  DesktopUpdateInfo update,
) async {
  final accepted = await showFocusRestoringDialog<bool>(
    context: context,
    builder: (dialogContext) => withBackClose(
      dialogContext,
      EmbxPickerCard(
        title: 'Update available',
        subtitle: 'EmbX ${update.version} is ready.',
        children: [
          EmbxPickerOption(
            label: 'Update',
            subtitle: 'EmbX closes, updates and opens again.',
            selected: false,
            autofocus: true,
            onTap: () => Navigator.of(dialogContext).pop(true),
          ),
          EmbxPickerOption(
            label: 'Later',
            selected: false,
            onTap: () => Navigator.of(dialogContext).pop(false),
          ),
        ],
      ),
    ),
  );
  if (accepted != true || !context.mounted) return;
  await startPcUpdate(context, update);
}

/// Downloads and installs [update], for a press that already asked for it.
Future<void> startPcUpdate(BuildContext context, DesktopUpdateInfo update) =>
    showFocusRestoringDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) =>
          withBackClose(dialogContext, PcUpdateCard(update: update)),
    );

/// The card that follows the download. Closing it stops the download.
class PcUpdateCard extends StatefulWidget {
  const PcUpdateCard({
    super.key,
    required this.update,
    this.download = PcUpdates.download,
    this.install = PcUpdates.install,
  });

  final DesktopUpdateInfo update;

  @visibleForTesting
  final Future<File?> Function(
    DesktopUpdateInfo update, {
    required void Function(double done) onProgress,
    required bool Function() cancelled,
  })
  download;

  @visibleForTesting
  final Future<void> Function(File installer) install;

  @override
  State<PcUpdateCard> createState() => _PcUpdateCardState();
}

class _PcUpdateCardState extends State<PcUpdateCard> {
  double _done = 0;
  bool _installing = false;
  String? _failed;

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    try {
      final installer = await widget.download(
        widget.update,
        onProgress: (done) {
          // Whole percents, so a fast line doesn't redraw the card thousands
          // of times.
          if (mounted && (done * 100).floor() != (_done * 100).floor()) {
            setState(() => _done = done);
          }
        },
        cancelled: () => !mounted,
      );
      if (installer == null || !mounted) return;
      setState(() => _installing = true);
      await widget.install(installer);
    } catch (error) {
      if (mounted) {
        setState(() {
          _installing = false;
          _failed = PcUpdates.reason(error);
        });
      }
    }
  }

  void _retry() {
    setState(() {
      _done = 0;
      _failed = null;
    });
    unawaited(_run());
  }

  @override
  Widget build(BuildContext context) {
    final failed = _failed;
    return EmbxPickerCard(
      title: failed == null ? 'Updating EmbX' : 'Update failed',
      subtitle:
          failed ??
          (_installing
              ? 'EmbX opens again by itself.'
              : 'Downloading… ${(_done * 100).floor()}%'),
      children: [
        if (failed == null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: _installing ? null : _done,
                minHeight: 6,
                backgroundColor: Colors.white.withValues(alpha: 0.14),
                valueColor: AlwaysStoppedAnimation(AppColorScheme.accent),
              ),
            ),
          )
        else
          EmbxPickerOption(
            label: 'Try again',
            selected: false,
            autofocus: true,
            onTap: _retry,
          ),
        if (!_installing)
          EmbxPickerOption(
            label: failed == null ? 'Cancel' : 'Close',
            selected: false,
            autofocus: failed == null,
            onTap: () => Navigator.of(context).pop(),
          ),
      ],
    );
  }
}
