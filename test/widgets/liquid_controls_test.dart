import 'package:quanclash/manager/window_manager.dart';
import 'package:quanclash/widgets/liquid_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('LiquidGlassSwitch toggles on tap and horizontal drag', (
    tester,
  ) async {
    var value = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                return LiquidGlassSwitch(
                  value: value,
                  onChanged: (next) => setState(() => value = next),
                );
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(LiquidGlassSwitch));
    await tester.pumpAndSettle();
    expect(value, isTrue);

    await tester.drag(find.byType(LiquidGlassSwitch), const Offset(-45, 0));
    await tester.pumpAndSettle();
    expect(value, isFalse);

    await tester.drag(find.byType(LiquidGlassSwitch), const Offset(45, 0));
    await tester.pumpAndSettle();
    expect(value, isTrue);
  });

  testWidgets('LiquidSlidingSegment selects via tap and horizontal drag', (
    tester,
  ) async {
    var selected = 'list';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return LiquidSlidingSegment<String>(
                    value: selected,
                    expand: true,
                    items: const [
                      LiquidSegmentItem(value: 'list', label: 'List'),
                      LiquidSegmentItem(value: 'board', label: 'Board'),
                      LiquidSegmentItem(value: 'timeline', label: 'Timeline'),
                    ],
                    onChanged: (next) => setState(() => selected = next),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Timeline'));
    await tester.pumpAndSettle();
    expect(selected, equals('timeline'));

    await tester.drag(
      find.byType(LiquidSlidingSegment<String>),
      const Offset(-180, 0),
    );
    await tester.pumpAndSettle();
    expect(selected, isNot('timeline'));
  });

  testWidgets('AppIcon dynamically follows Theme primary accent color', (
    tester,
  ) async {
    const emerald = Color(0xFF10B981);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: emerald,
          ).copyWith(primary: emerald),
        ),
        home: const Scaffold(
          body: Center(child: AppIcon(size: 40)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final container = tester.widget<Container>(
      find.descendant(
        of: find.byType(AppIcon),
        matching: find.byType(Container),
      ).first,
    );
    final decoration = container.decoration! as BoxDecoration;
    final gradient = decoration.gradient! as LinearGradient;
    expect(gradient.colors[1], equals(emerald));
  });

  testWidgets('LiquidGlassTabBar selects via tap and drag', (tester) async {
    var index = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: StatefulBuilder(
            builder: (context, setState) {
              return LiquidGlassTabBar(
                currentIndex: index,
                items: const [
                  LiquidNavTabItem(icon: Icon(Icons.home), label: 'Home'),
                  LiquidNavTabItem(icon: Icon(Icons.favorite), label: 'Saved'),
                  LiquidNavTabItem(icon: Icon(Icons.explore), label: 'Trips'),
                ],
                onSelected: (next) => setState(() => index = next),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Trips'));
    await tester.pumpAndSettle();
    expect(index, equals(2));

    await tester.drag(find.byType(LiquidGlassTabBar), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(index, isNot(2));
  });
}
