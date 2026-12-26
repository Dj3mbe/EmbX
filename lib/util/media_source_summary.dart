import 'playback_time_label.dart';

/// The source's streams as typed maps, or none when the server sent none.
List<Map<String, dynamic>> mediaSourceStreams(
  Map<String, dynamic> mediaSource,
) =>
    (mediaSource['MediaStreams'] as List?)
        ?.whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList() ??
    const [];

/// What tells one version of a title from another in the version picker:
/// container, bitrate, runtime and file size, skipping what the server left
/// out. The runtime keeps its seconds, since cuts can differ by less than a
/// minute.
List<String> versionSummary(Map<String, dynamic> source) {
  final container = source['Container'] as String?;
  final bitrate = source['Bitrate'] as num?;
  final ticks = (source['RunTimeTicks'] as num?)?.toInt();
  final size = formatMediaSourceSize((source['Size'] as num?)?.toInt() ?? 0);
  return [
    if (container != null) container.toUpperCase(),
    if (bitrate != null) '${(bitrate / 1000000).toStringAsFixed(1)} Mbps',
    if (ticks != null && ticks > 0)
      formatPlaybackDuration(Duration(microseconds: ticks ~/ 10)),
    ?size,
  ];
}

/// Whole megabytes up to 999, then gigabytes to two places. Null when the
/// server sent no size.
String? formatMediaSourceSize(int bytes) {
  if (bytes <= 0) return null;
  final mb = bytes / (1024 * 1024);
  if (mb > 999) return '${(mb / 1024).toStringAsFixed(2)} GB';
  return '${mb.toStringAsFixed(0)} MB';
}

/// Codec with its profile, resolution, frame rate, bit depth and range, in
/// that order, skipping what the stream lacks.
List<String> videoStreamSummary(
  Map<String, dynamic> video, {
  required String unknownCodec,
}) {
  final codec = video['Codec']?.toString().toUpperCase() ?? unknownCodec;
  final profile = video['Profile']?.toString();
  final width = video['Width']?.toString();
  final height = video['Height']?.toString();
  final frameRate = video['RealFrameRate'] ?? video['AverageFrameRate'];
  final bitDepth = video['BitDepth'] as int?;
  final videoRange = video['VideoRange']?.toString();
  final videoRangeType = video['VideoRangeType']?.toString();

  final details = <String>[
    profile != null && profile.isNotEmpty ? '$codec ($profile)' : codec,
  ];
  if (width != null && height != null) details.add('$width x $height');
  final fps = frameRate == null ? null : double.tryParse(frameRate.toString());
  if (fps != null) details.add('${fps.toStringAsFixed(3)} fps');
  if (bitDepth != null) details.add('$bitDepth-bit');
  if (videoRange != null && videoRange.isNotEmpty) {
    details.add(
      videoRangeType != null && videoRangeType.isNotEmpty
          ? '$videoRange ($videoRangeType)'
          : videoRange,
    );
  }
  return details;
}

/// A stream's language code in upper case, or [unknown] without one.
String streamLanguageLabel(String? code, {required String unknown}) =>
    code == null || code.isEmpty ? unknown : code.toUpperCase();

/// The picture size as viewers know it ("4K", "1080p"). Width counts as well
/// as height, since a 4K file cropped wider than 16:9 can be under 2000 high.
String? resolutionFromStreams(List<Map<String, dynamic>> streams) {
  final video = streams.where((s) => s['Type'] == 'Video').firstOrNull;
  if (video == null) {
    return null;
  }
  final width = video['Width'] as int?;
  final height = video['Height'] as int?;
  if (width == null || height == null || width <= 0 || height <= 0) {
    return null;
  }

  final interlaced = video['IsInterlaced'] == true;
  final suffix = interlaced ? 'i' : 'p';

  if (width >= 7600 || height >= 4300) return '8K';
  if (width >= 3800 || height >= 2000) return '4K';
  if (width >= 2500 || height >= 1400) return '1440$suffix';
  if (width >= 1800 || height >= 1000) return '1080$suffix';
  if (width >= 1200 || height >= 700) return '720$suffix';
  if (width >= 600 || height >= 400) return '480$suffix';
  return 'SD';
}

/// The headline BK gives a version in its picker: resolution, video codec,
/// range and audio codec, for example "4K · HEVC · HDR · EAC3".
String versionHeadline(Map<String, dynamic> source) {
  final streams = mediaSourceStreams(source);
  Map<String, dynamic>? first(String type) =>
      streams.where((s) => s['Type'] == type).firstOrNull;
  final video = first('Video');
  final audio = first('Audio');
  final resolution = resolutionFromStreams(streams)?.toUpperCase();
  final rangeType = '${video?['VideoRangeType'] ?? ''}'.toUpperCase();
  final range = rangeType.contains('DOVI')
      ? 'DV'
      : rangeType.isNotEmpty && rangeType != 'SDR'
      ? 'HDR'
      : null;
  final parts = [
    ?resolution,
    ?_codecLabel(video?['Codec']),
    ?range,
    ?_codecLabel(audio?['Codec']),
  ];
  return parts.join(' · ');
}

/// The second line under a version: video codec, container and size.
String versionDetail(Map<String, dynamic> source) {
  final video = mediaSourceStreams(
    source,
  ).where((s) => s['Type'] == 'Video').firstOrNull;
  final container = source['Container'] as String?;
  final size = formatMediaSourceSize((source['Size'] as num?)?.toInt() ?? 0);
  return [
    ?_codecLabel(video?['Codec']),
    if (container != null && container.isNotEmpty) container.toUpperCase(),
    ?size,
  ].join(' · ');
}

String? _codecLabel(Object? codec) {
  final name = codec?.toString().toLowerCase();
  if (name == null || name.isEmpty) return null;
  return switch (name) {
    'h264' || 'avc' => 'H.264',
    'hevc' || 'h265' => 'HEVC',
    'truehd' => 'TrueHD',
    'eac3' => 'EAC3',
    'dts' => 'DTS',
    _ => name.toUpperCase(),
  };
}
