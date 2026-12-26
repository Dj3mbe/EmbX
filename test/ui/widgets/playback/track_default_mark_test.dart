import 'package:flutter_test/flutter_test.dart';
import 'package:embx/ui/widgets/playback/track_choices.dart';

void main() {
  test('the default mark goes and the rest of the name stays', () {
    expect(withoutDefaultMark('German EAC3 5.1 (Default)'), 'German EAC3 5.1');
    expect(withoutDefaultMark('German (Default EAC3 5.1)'), 'German (EAC3 5.1)');
    expect(withoutDefaultMark('German - EAC3 - 5.1 - Default'), 'German - EAC3 - 5.1');
    expect(withoutDefaultMark('German - Default - EAC3'), 'German - EAC3');
    expect(withoutDefaultMark('English (Default SRT)'), 'English (SRT)');
    expect(withoutDefaultMark('English (Default Forced SRT)'), 'English (Forced SRT)');
    expect(withoutDefaultMark('English EAC3 5.1'), 'English EAC3 5.1');
    expect(withoutDefaultMark('Default'), 'Default');
    expect(withoutDefaultMark(null), isNull);
  });
}
