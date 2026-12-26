import 'package:embx/ui/theme/phone_tv_colors.dart';
import 'package:embx_design/embx_design.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const accent = Color(0xFFCA942B);
  const blue = Color(0xFF00A4DC);
  final spec = PhoneTvColors.build(
    accent: accent,
    selected: const Color(0x616B6F76),
  );

  test('keeps EmbX\'s id and draws no glass', () {
    expect(spec.id, ThemeRegistry.embxId);
    expect(spec.isGlass, isFalse);
  });

  test('the accent takes every place the blue had', () {
    final c = spec.colors;
    expect(c.accent, accent);
    expect(c.rangeProgress, accent);
    expect(c.inputBorderFocused, accent);
    expect(c.badgeUnplayed, accent);
    for (final color in [c.buttonActive, c.onButtonFocused, c.rangeThumb]) {
      expect(color, isNot(blue));
    }
    expect(spec.borders.focusBorder.color, accent);
  });

  test('panes are solid, so nothing behind them has to be blurred', () {
    final c = spec.colors;
    for (final color in [
      c.background,
      c.surface,
      c.surfaceVariant,
      c.buttonNormal,
      c.buttonActive,
      c.inputBackground,
    ]) {
      expect(color.a, 1.0);
    }
  });

  test('white text reads on every pane', () {
    double contrast(Color a, Color b) {
      final l = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (l[1] + 0.05) / (l[0] + 0.05);
    }

    final c = spec.colors;
    for (final pane in [c.background, c.surface, c.surfaceVariant, c.buttonActive]) {
      expect(contrast(c.onSurface, pane), greaterThan(4.5));
    }
  });
}
