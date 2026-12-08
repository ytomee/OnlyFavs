import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlyfavs/widgets/relative_time_text.dart';

void main() {
  testWidgets('mostra o tempo decorrido e atualiza quando muda de unidade', (
    tester,
  ) async {
    final now = DateTime.utc(2025, 2, 28, 11, 59, 59);
    final start = tester.binding.clock.now();
    DateTime currentTime() =>
        now.add(tester.binding.clock.now().difference(start));

    final timestamps = [
      (now.add(const Duration(minutes: 1)), 'agora mesmo', 'agora mesmo'),
      (now.subtract(const Duration(seconds: 59)), 'agora mesmo', 'há 1 minuto'),
      (
        now.subtract(const Duration(minutes: 6)),
        'há 6 minutos',
        'há 6 minutos',
      ),
      (
        now.subtract(const Duration(minutes: 59, seconds: 59)),
        'há 59 minutos',
        'há 1 hora',
      ),
      (now.subtract(const Duration(hours: 6)), 'há 6 horas', 'há 6 horas'),
      (
        now.subtract(const Duration(hours: 23, minutes: 59, seconds: 59)),
        'há 23 horas',
        'há 1 dia',
      ),
      (now.subtract(const Duration(days: 3)), 'há 3 dias', 'há 3 dias'),
      (now.subtract(const Duration(days: 7)), 'há 1 semana', 'há 1 semana'),
      (now.subtract(const Duration(days: 21)), 'há 3 semanas', 'há 3 semanas'),
      (DateTime.utc(2025, 1, 31, 12), 'há 3 semanas', 'há 1 mês'),
      (DateTime.utc(2024, 2, 29, 12), 'há 11 meses', 'há 1 ano'),
      (DateTime.utc(2000, 2, 1), 'há 25 anos', 'há 25 anos'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            for (final (date, _, _) in timestamps)
              RelativeTimeText(date, now: currentTime),
          ],
        ),
      ),
    );

    List<String?> shownLabels() => tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(RelativeTimeText),
            matching: find.byType(Text),
          ),
        )
        .map((text) => text.data)
        .toList();

    expect(shownLabels(), [for (final (_, before, _) in timestamps) before]);
    await tester.pump(const Duration(seconds: 1));
    expect(shownLabels(), [for (final (_, _, after) in timestamps) after]);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
