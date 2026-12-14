import 'package:flutter/widgets.dart';

/// A backdrop picture that never crops a portrait image down to a band of it.
///
/// Landscape art covers the box. Some titles carry a poster as their backdrop,
/// and covering a widescreen box with that shows a slice of legs or sky, so
/// it is drawn whole at full height against the right edge instead and the
/// screen's own fade carries the left side into the background.
class AdaptiveBackdropImage extends StatefulWidget {
  const AdaptiveBackdropImage({
    super.key,
    required this.image,
    this.alignment = Alignment.topCenter,
  });

  final ImageProvider image;
  final Alignment alignment;

  @override
  State<AdaptiveBackdropImage> createState() => _AdaptiveBackdropImageState();
}

class _AdaptiveBackdropImageState extends State<AdaptiveBackdropImage> {
  static const _portraitBelow = 1.1;

  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener(_onImage);
  bool _portrait = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _listen();
  }

  @override
  void didUpdateWidget(AdaptiveBackdropImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) _listen();
  }

  void _listen() {
    _stream?.removeListener(_listener);
    _stream = widget.image.resolve(createLocalImageConfiguration(context))
      ..addListener(_listener);
  }

  void _onImage(ImageInfo info, bool synchronousCall) {
    final portrait = info.image.width / info.image.height < _portraitBelow;
    if (portrait == _portrait) return;
    if (synchronousCall) {
      _portrait = portrait;
    } else if (mounted) {
      setState(() => _portrait = portrait);
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Image(
      image: widget.image,
      fit: _portrait ? BoxFit.fitHeight : BoxFit.cover,
      alignment: _portrait ? Alignment.centerRight : widget.alignment,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
    );
  }
}
