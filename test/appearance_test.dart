import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/main.dart';
import 'package:lifesync/theme/interactive.dart';
import 'package:lifesync/theme/lifesync_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'Appearance follows system, overrides it and restores after restart',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpWidget(const LifeSyncApp());
    await tester.pumpAndSettle();
    Brightness actual() =>
        Theme.of(tester.element(find.byTooltip('Appearance').first)).brightness;
    expect(actual(), Brightness.light);
    platform.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(actual(), Brightness.dark);
    Future<void> choose(String mode) async {
      await tester.tap(find.byTooltip('Appearance').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(mode));
      await tester.pumpAndSettle();
    }

    await choose('Light mode');
    expect(actual(), Brightness.light);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const LifeSyncApp());
    await tester.pumpAndSettle();
    expect(actual(), Brightness.light);
    await choose('Dark mode');
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(actual(), Brightness.dark);
    await choose('System default');
    expect(actual(), Brightness.light);
  });
  testWidgets('Mouse hover lifts the card before a click and exits smoothly',
      (tester) async {
    for (final theme in [LifeSyncTheme.light, LifeSyncTheme.dark]) {
      await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: const Scaffold(
              body: Center(
                  child: LifeCard(
                      child: SizedBox(
                          width: 280, height: 100, child: TextField()))))));
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      final card = find.byType(Card);
      final start = tester.getTopLeft(card);
      final border =
          theme.inputDecorationTheme.border! as WidgetStateInputBorder;
      final hover = border.resolve({WidgetState.hovered}).borderSide;
      expect(hover.width, greaterThan(border.resolve({}).borderSide.width));
      expect(hover.width,
          lessThan(border.resolve({WidgetState.focused}).borderSide.width));
      await mouse.moveTo(tester.getCenter(find.byType(TextField)));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(card).dy, lessThan(start.dy));
      expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasFocus,
          isFalse);
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(card), start);
      await mouse.removePointer();
    }
  });
  testWidgets('All navigation destinations fit a compact phone in dark mode',
      (tester) async {
    SharedPreferences.setMockInitialValues({'lifesync.appearance': 'dark'});
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LifeSyncApp());
    await tester.pumpAndSettle();
    for (var i = 1; i < 8; i++) {
      await tester.tap(find.byType(NavigationDestination).at(i));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          i);
      expect(tester.takeException(), isNull, reason: 'tab $i');
    }
  });
}
