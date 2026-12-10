/// A single timed subtitle cue parsed from WebVTT.
class VttCue {
  const VttCue({
    required this.start,
    required this.end,
    required this.text,
  });

  final Duration start;
  final Duration end;
  final String text;
}

/// Lightweight WebVTT parser for inline `.vtt` subtitle tracks.
class VttParser {
  static final RegExp _timeLineRegex = RegExp(
    r'^(\d{1,2}:)?\d{2}:\d{2}\.\d{3}\s+-->\s+(\d{1,2}:)?\d{2}:\d{2}\.\d{3}',
  );

  static List<VttCue> parse(String rawVtt) {
    if (rawVtt.trim().isEmpty) {
      return const [];
    }

    final lines = rawVtt.replaceAll('\r\n', '\n').split('\n');
    final cues = <VttCue>[];

    var i = 0;
    while (i < lines.length) {
      final line = lines[i].trim();
      if (_timeLineRegex.hasMatch(line)) {
        final parts = line.split('-->');
        if (parts.length >= 2) {
          final start = _parseTimestamp(parts[0].trim());
          final endRaw = parts[1].trim().split(RegExp(r'\s+')).first;
          final end = _parseTimestamp(endRaw);

          i++;
          final buffer = <String>[];
          while (i < lines.length && lines[i].trim().isNotEmpty) {
            buffer.add(lines[i].trim());
            i++;
          }
          if (start != null && end != null && buffer.isNotEmpty) {
            cues.add(
              VttCue(
                start: start,
                end: end,
                text: buffer.join('\n'),
              ),
            );
          }
        }
      }
      i++;
    }

    return cues;
  }

  static String? subtitleAt(List<VttCue> cues, Duration position) {
    for (final cue in cues) {
      if (position >= cue.start && position <= cue.end) {
        return cue.text;
      }
    }
    return null;
  }

  static Duration? _parseTimestamp(String raw) {
    final segments = raw.split(':');
    if (segments.length < 2 || segments.length > 3) {
      return null;
    }
    try {
      var hours = 0;
      var minutes = 0;
      var secMillis = '';
      if (segments.length == 3) {
        hours = int.parse(segments[0]);
        minutes = int.parse(segments[1]);
        secMillis = segments[2];
      } else {
        minutes = int.parse(segments[0]);
        secMillis = segments[1];
      }

      final secParts = secMillis.split('.');
      final seconds = int.parse(secParts[0]);
      final millis = secParts.length > 1 ? int.parse(secParts[1]) : 0;

      return Duration(
        hours: hours,
        minutes: minutes,
        seconds: seconds,
        milliseconds: millis,
      );
    } catch (_) {
      return null;
    }
  }
}
