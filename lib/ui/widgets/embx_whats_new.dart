import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:embx_design/embx_design.dart';

import '../../preference/user_preferences.dart';
import '../../util/install_info.dart';
import 'overlay_sheet.dart';

/// BK's What's new: notes for a release are kept in embx-config.json on the
/// repo's embx-config branch, so they can be written after the build. They
/// show once, on the first launch after an update to a release that has
/// notes. A fresh install counts its release as seen.
abstract final class EmbxWhatsNew {
  static const _configUrl =
      'https://raw.githubusercontent.com/Dj3mbe/EmbX/embx-config/embx-config.json';
  static const _timeout = Duration(seconds: 5);
  static const _pageLines = 6;
  static const _maxLineLength = 120;

  /// The name this build was published under ("EmbX Dec 22 v1"), which keys
  /// its notes in the config file.
  static const release = String.fromEnvironment('EMBX_LABEL');

  static bool _checked = false;

  /// One page when the notes fit on it, else two even ones, as in BK.
  @visibleForTesting
  static List<List<String>> pagesOf(List<String> lines) =>
      lines.length <= _pageLines
      ? [lines]
      : lines.slices((lines.length + 1) ~/ 2).toList();

  /// Shows this release's notes if they're due. Checked once per launch, and
  /// only reads the config file after an update.
  static Future<void> maybeShow(BuildContext context) async {
    if (_checked || release.isEmpty) return;
    _checked = true;
    final prefs = GetIt.instance<UserPreferences>();
    final seen = prefs.get(UserPreferences.whatsNewSeen);
    if (seen == release) return;
    // Builds from before What's new recorded nothing, so an update over one
    // still gets the notes.
    if (seen.isEmpty && !await isUpdatedInstall()) {
      await prefs.set(UserPreferences.whatsNewSeen, release);
      return;
    }
    final lines = await _notesFor(release);
    if (lines == null || !await _homeHasFocus() || !context.mounted) return;
    await showFocusRestoringDialog<void>(
      context: context,
      builder: (_) => WhatsNewDialog(
        release: release,
        pages: pagesOf(lines),
      ),
    );
    await prefs.set(UserPreferences.whatsNewSeen, release);
  }

  /// Waits for Home to put focus on something, so closing the notes hands it
  /// back there. Gives up after a few seconds and leaves the notes for the
  /// next launch.
  static Future<bool> _homeHasFocus() async {
    for (var i = 0; i < 20; i++) {
      final focus = FocusManager.instance.primaryFocus;
      if (focus != null && focus is! FocusScopeNode && focus.context != null) {
        return true;
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return false;
  }

  /// Null when the file can't be read or has no notes for [name], so a later
  /// launch tries again.
  static Future<List<String>?> _notesFor(String name) async {
    try {
      final response = await Dio(
        BaseOptions(
          connectTimeout: _timeout,
          receiveTimeout: _timeout,
          responseType: ResponseType.plain,
        ),
      ).get<String>(_configUrl);
      return notesIn(response.data ?? '', name);
    } catch (_) {
      return null;
    }
  }

  /// GitHub serves the file as plain text, so Dio leaves the parsing to us.
  @visibleForTesting
  static List<String>? notesIn(String file, String name) {
    final Object? data = jsonDecode(file);
    final notes = data is Map ? data['whats_new'] : null;
    final entry = notes is Map ? notes[name] : null;
    if (entry is! List) return null;
    final lines = entry
        .map((line) => line.toString().trim())
        .where((line) => line.isNotEmpty)
        .map(
          (line) => line.length > _maxLineLength
              ? line.substring(0, _maxLineLength)
              : line,
        )
        .take(2 * _pageLines)
        .toList();
    return lines.isEmpty ? null : lines;
  }
}

@visibleForTesting
class WhatsNewDialog extends StatefulWidget {
  const WhatsNewDialog({super.key, required this.release, required this.pages});

  final String release;
  final List<List<String>> pages;

  @override
  State<WhatsNewDialog> createState() => _WhatsNewDialogState();
}

class _WhatsNewDialogState extends State<WhatsNewDialog> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final pages = widget.pages;
    final lastPage = _page == pages.length - 1;
    // Back on the second page returns to the first.
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _page--);
      },
      child: AlertDialog(
        title: const Text("What's new"),
        content: SizedBox(
          width: 552,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                pages.length == 1
                    ? widget.release
                    : '${widget.release} · ${_page + 1} of ${pages.length}',
              ),
              const SizedBox(height: 19),
              for (final (i, line) in pages[_page].indexed) ...[
                if (i > 0) const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 9.6, right: 14.4),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColorScheme.accent,
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox.square(dimension: 7.2),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        line,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            autofocus: true,
            onPressed: () => lastPage
                ? Navigator.of(context).pop()
                : setState(() => _page++),
            child: Text(lastPage ? 'Got it' : 'Next'),
          ),
        ],
      ),
    );
  }
}
