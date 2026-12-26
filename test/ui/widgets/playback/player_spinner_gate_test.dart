import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:embx/ui/widgets/playback/player_spinner_gate.dart';
import 'package:playback_core/playback_core.dart';

void main() {
  const spinner = Key('spinner');
  late ValueNotifier<bool> picture;

  setUp(() => picture = ValueNotifier(false));
  tearDown(() => picture.dispose());

  Future<void> show(
    WidgetTester tester, {
    PlaybackBringupPhase phase = PlaybackBringupPhase.ready,
    bool buffering = false,
  }) => tester.pumpWidget(
    PlayerSpinnerGate(
      phase: phase,
      buffering: buffering,
      picture: picture,
      child: const _Spinner(key: spinner),
    ),
  );

  Future<void> wait(WidgetTester tester, int ms) =>
      tester.pump(Duration(milliseconds: ms));

  testWidgets('a stall under half a second shows nothing', (tester) async {
    picture.value = true;
    await show(tester, buffering: true);
    await wait(tester, 400);
    await show(tester);
    await wait(tester, 1000);
    expect(find.byKey(spinner), findsNothing);
  });

  testWidgets('once up it stays half a second', (tester) async {
    picture.value = true;
    await show(tester, buffering: true);
    await wait(tester, 510);
    expect(find.byKey(spinner), findsOneWidget);

    await show(tester);
    await wait(tester, 400);
    expect(find.byKey(spinner), findsOneWidget);
    await wait(tester, 110);
    expect(find.byKey(spinner), findsNothing);
  });

  testWidgets('one spinner runs from the start to the picture', (tester) async {
    await show(tester, phase: PlaybackBringupPhase.opening);
    await wait(tester, 510);
    final state = tester.state(find.byKey(spinner));

    await show(tester, buffering: true);
    await wait(tester, 700);
    await show(tester);
    await wait(tester, 700);
    expect(tester.state(find.byKey(spinner)), same(state));

    picture.value = true;
    await tester.pump();
    expect(find.byKey(spinner), findsNothing);
  });

  testWidgets('a picture dropped after the start brings nothing back', (
    tester,
  ) async {
    await show(tester, phase: PlaybackBringupPhase.opening);
    await show(tester);
    picture.value = true;
    await tester.pump();
    picture.value = false;
    await wait(tester, 1000);
    expect(find.byKey(spinner), findsNothing);
  });

  testWidgets('a failed start takes it down', (tester) async {
    await show(tester, phase: PlaybackBringupPhase.opening);
    await wait(tester, 1100);
    expect(find.byKey(spinner), findsOneWidget);
    await show(tester, phase: PlaybackBringupPhase.failed);
    expect(find.byKey(spinner), findsNothing);
  });

  testWidgets('leaving mid-load leaves no timer behind', (tester) async {
    await show(tester, phase: PlaybackBringupPhase.opening);
    await wait(tester, 510);
    await tester.pumpWidget(const SizedBox());
  });
}

class _Spinner extends StatefulWidget {
  const _Spinner({super.key});

  @override
  State<_Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<_Spinner> {
  @override
  Widget build(BuildContext context) => const SizedBox.square(dimension: 10);
}
