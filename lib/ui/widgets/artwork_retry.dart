import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;

/// Shows [child] in place of a picture that didn't load, asks for the picture
/// again after each of [delays], and shows it once it arrives.
///
/// Only a lost connection, a timeout or a failing server is worth another
/// try: a picture the server says it doesn't have, or one that can't be
/// decoded, stays as it is. A page under another one waits until it shows
/// again.
class ArtworkRetry extends StatefulWidget {
  const ArtworkRetry({
    super.key,
    required this.error,
    required this.image,
    required this.child,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
  });

  /// Why the picture didn't load.
  final Object error;

  final ValueGetter<ImageProvider> image;
  final Widget child;
  final BoxFit fit;
  final Alignment alignment;

  static const delays = [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 15),
  ];

  @visibleForTesting
  static bool mayRecover(Object error) => switch (error) {
    HttpExceptionWithStatus(:final statusCode) => statusCode >= 500,
    TimeoutException() || IOException() || http.ClientException() => true,
    _ => false,
  };

  @override
  State<ArtworkRetry> createState() => _ArtworkRetryState();
}

class _ArtworkRetryState extends State<ArtworkRetry> {
  Timer? _timer;
  ValueListenable<TickerModeData>? _covered;
  int _tries = 0;
  ImageProvider? _arrived;

  @override
  void initState() {
    super.initState();
    _waitAfter(widget.error);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _covered?.removeListener(_onShownAgain);
    super.dispose();
  }

  void _waitAfter(Object error) {
    if (_tries >= ArtworkRetry.delays.length ||
        !ArtworkRetry.mayRecover(error)) {
      return;
    }
    _timer = Timer(ArtworkRetry.delays[_tries], _ask);
  }

  Future<void> _ask() async {
    final shown = TickerMode.getValuesNotifier(context);
    if (!shown.value.enabled) {
      _covered = shown..addListener(_onShownAgain);
      return;
    }
    _tries++;
    final image = widget.image();
    Object? failure;
    await precacheImage(image, context, onError: (e, _) => failure = e);
    if (!mounted) return;
    if (failure case final error?) {
      _waitAfter(error);
    } else {
      setState(() => _arrived = image);
    }
  }

  void _onShownAgain() {
    if (!(_covered?.value.enabled ?? false)) return;
    _covered?.removeListener(_onShownAgain);
    _covered = null;
    _timer = Timer(Duration.zero, _ask);
  }

  @override
  Widget build(BuildContext context) {
    final image = _arrived;
    if (image == null) return widget.child;
    return Image(
      image: image,
      fit: widget.fit,
      alignment: widget.alignment,
      errorBuilder: (_, _, _) => widget.child,
    );
  }
}
