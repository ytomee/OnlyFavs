import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class RelativeTimeText extends StatefulWidget {
  const RelativeTimeText(this.date, {super.key, this.now = DateTime.now});

  final DateTime date;
  final DateTime Function() now;

  @override
  State<RelativeTimeText> createState() => _RelativeTimeTextState();
}

class _RelativeTimeTextState extends State<RelativeTimeText> {
  static const _units = [
    (Duration(days: 7), 'semana', 'semanas'),
    (Duration(days: 1), 'dia', 'dias'),
    (Duration(hours: 1), 'hora', 'horas'),
    (Duration(minutes: 1), 'minuto', 'minutos'),
  ];

  late final AppLifecycleListener _lifecycle;
  Timer? _timer;
  late String _label;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => setState(_updateLabel));
    _updateLabel();
  }

  @override
  void didUpdateWidget(covariant RelativeTimeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.date != widget.date || oldWidget.now != widget.now) {
      _updateLabel();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _updateLabel() {
    _timer?.cancel();
    final now = widget.now().toUtc();
    final (label, nextUpdate) = _relativeTime(widget.date.toUtc(), now);
    _label = label;
    _timer = Timer(nextUpdate.difference(now), () => setState(_updateLabel));
  }

  static (String, DateTime) _relativeTime(DateTime date, DateTime now) {
    final elapsed = now.difference(date);
    if (elapsed < const Duration(minutes: 1)) {
      return ('agora mesmo', date.add(const Duration(minutes: 1)));
    }

    var months = (now.year - date.year) * 12 + now.month - date.month;
    if (_addMonths(date, months).isAfter(now)) months--;
    if (months >= 12) {
      final years = months ~/ 12;
      return (
        _format(years, 'ano', 'anos'),
        _addMonths(date, (years + 1) * 12),
      );
    }
    if (months >= 1) {
      return (_format(months, 'mês', 'meses'), _addMonths(date, months + 1));
    }

    final (unit, singular, plural) = _units.firstWhere(
      (unit) => elapsed >= unit.$1,
    );
    final count = elapsed.inMinutes ~/ unit.inMinutes;
    final next = date.add(unit * (count + 1));
    final nextMonth = _addMonths(date, 1);
    return (
      _format(count, singular, plural),
      next.isBefore(nextMonth) ? next : nextMonth,
    );
  }

  static String _format(int count, String singular, String plural) =>
      'há $count ${count == 1 ? singular : plural}';

  static DateTime _addMonths(DateTime date, int months) {
    final month = date.month + months;
    final lastDay = DateTime.utc(date.year, month + 1, 0).day;
    return DateTime.utc(
      date.year,
      month,
      min(date.day, lastDay),
      date.hour,
      date.minute,
      date.second,
      date.millisecond,
      date.microsecond,
    );
  }

  @override
  Widget build(BuildContext context) =>
      Text(_label, style: const TextStyle(color: AppTheme.grey, fontSize: 13));
}
