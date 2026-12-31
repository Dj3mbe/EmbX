import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a TV and a phone still pass through what they detect', () {
    expect(
      UserPreferences.audioPassthroughMode.defaultValue,
      AudioPassthroughMode.auto,
    );
  });
}
