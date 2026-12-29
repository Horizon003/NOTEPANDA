import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/core/theme/app_theme.dart';
import 'package:hyzen_pharmd/core/widgets/common.dart';
import 'package:hyzen_pharmd/core/widgets/ui_kit.dart';
import 'package:hyzen_pharmd/features/profile/presentation/widgets/account_widgets.dart';

void main() {
  const yellow = Color(0xFFFFDA53), charcoal = Color(0xFF242421);
  for (final theme in [AppTheme.light(), AppTheme.dark()]) {
    testWidgets(
      'Primary actions use notebook yellow and readable ink in ${theme.brightness}',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Column(
                children: [
                  FilledButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.done),
                    label: const Text('Publish'),
                  ),
                  ElevatedButton(onPressed: () {}, child: const Text('Create')),
                  HButton(label: 'Download', onPressed: () {}),
                  RoundedPrimaryButton(label: 'Save profile', onPressed: () {}),
                  const FilledButton(
                    onPressed: null,
                    child: Text('Unavailable'),
                  ),
                  ChoiceChip(
                    label: const Text('Books'),
                    selected: true,
                    onSelected: (_) {},
                  ),
                  FilterChip(
                    label: const Text('Offline'),
                    selected: true,
                    onSelected: (_) {},
                  ),
                  Builder(
                    builder: (ctx) => TextButton(
                      onPressed: () => confirmDialog(
                        ctx,
                        title: 'Delete file?',
                        message: 'Remove from device',
                        destructive: true,
                      ),
                      child: const Text('Delete'),
                    ),
                  ),
                ],
              ),
              floatingActionButton: FloatingActionButton(
                onPressed: () {},
                child: const Icon(Icons.add),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Color? fill(String label) => tester
            .widget<Material>(
              find
                  .ancestor(
                    of: find.text(label),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .color;
        Color? foreground(String label) =>
            DefaultTextStyle.of(tester.element(find.text(label))).style.color;
        for (final label in ['Publish', 'Create', 'Download', 'Save profile']) {
          expect(fill(label), yellow, reason: label);
          expect(foreground(label), charcoal, reason: label);
          expect(
            tester
                .getSize(
                  find
                      .ancestor(
                        of: find.text(label),
                        matching: find.byType(Material),
                      )
                      .first,
                )
                .height,
            greaterThanOrEqualTo(48),
          );
        }
        expect(
          IconTheme.of(tester.element(find.byIcon(Icons.done))).color,
          charcoal,
        );
        expect(theme.floatingActionButtonTheme.backgroundColor, yellow);
        expect(
          IconTheme.of(tester.element(find.byIcon(Icons.add))).color,
          charcoal,
        );
        expect(fill('Unavailable'), isNot(yellow));
        expect(theme.chipTheme.selectedColor, yellow);
        expect(foreground('Books'), charcoal);
        expect(foreground('Offline'), charcoal);
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(fill('Confirm'), theme.colorScheme.error);
        expect(foreground('Confirm'), theme.colorScheme.onError);
      },
    );
  }
}
