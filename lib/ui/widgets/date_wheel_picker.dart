import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';
import 'common.dart';

const _months = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

String spanishDate(DateTime d) => '${d.day} de ${_months[d.month - 1]} de ${d.year}';

/// Day / month / year wheels in a bottom sheet. Returns null if dismissed.
Future<DateTime?> showDateWheel(
  BuildContext context, {
  required String title,
  required DateTime initial,
  required DateTime first,
  required DateTime last,
  String Function(DateTime)? caption,
}) => showModalBottomSheet<DateTime>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  backgroundColor: context.c.surface,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.hero))),
  builder: (_) => _DateWheel(title: title, initial: initial, first: first, last: last, caption: caption),
);

class _DateWheel extends StatefulWidget {
  const _DateWheel({required this.title, required this.initial, required this.first, required this.last, this.caption});
  final String title;
  final DateTime initial, first, last;
  final String Function(DateTime)? caption;

  @override
  State<_DateWheel> createState() => _DateWheelState();
}

class _DateWheelState extends State<_DateWheel> {
  late int _day = widget.initial.day, _month = widget.initial.month, _year = widget.initial.year;
  late final _dayCtl = FixedExtentScrollController(initialItem: _day - 1);
  late final _monthCtl = FixedExtentScrollController(initialItem: _month - 1);
  late final _yearCtl = FixedExtentScrollController(initialItem: _year - widget.first.year);

  int get _daysInMonth => DateUtils.getDaysInMonth(_year, _month);

  DateTime get _value {
    final d = DateTime(_year, _month, _day.clamp(1, _daysInMonth));
    if (d.isBefore(widget.first)) return widget.first;
    if (d.isAfter(widget.last)) return widget.last;
    return d;
  }

  void _changed(VoidCallback f) {
    HapticFeedback.selectionClick();
    setState(f);
    if (_day > _daysInMonth) {
      _day = _daysInMonth;
      WidgetsBinding.instance.addPostFrameCallback((_) => _dayCtl.animateToItem(_day - 1, duration: const Duration(milliseconds: 200), curve: Curves.easeOut));
    }
  }

  @override
  void dispose() {
    _dayCtl.dispose();
    _monthCtl.dispose();
    _yearCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final v = _value;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.xl, Space.m, Space.xl, Space.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: c.lineStrong, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: Space.xl),
          Text(widget.title.toUpperCase(), style: Type.overline.copyWith(color: c.textSecondary)),
          const SizedBox(height: Space.s),
          Semantics(liveRegion: true, child: Text(spanishDate(v), style: Type.title)),
          if (widget.caption != null) ...[const SizedBox(height: Space.xs), Text(widget.caption!(v), style: Type.caption.copyWith(color: c.signalText))],
          const SizedBox(height: Space.xl),
          SizedBox(
            height: 220,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Center(
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: c.inset,
                        borderRadius: BorderRadius.circular(Radii.control),
                        border: Border.all(color: c.signal.withValues(alpha: 0.45)),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: _Wheel(
                        controller: _dayCtl,
                        count: _daysInMonth,
                        label: (i) => '${i + 1}',
                        mono: true,
                        onChanged: (i) => _changed(() => _day = i + 1),
                      ),
                    ),
                    Expanded(
                      flex: 5,
                      child: _Wheel(
                        controller: _monthCtl,
                        count: 12,
                        label: (i) => _months[i][0].toUpperCase() + _months[i].substring(1),
                        onChanged: (i) => _changed(() => _month = i + 1),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: _Wheel(
                        controller: _yearCtl,
                        count: widget.last.year - widget.first.year + 1,
                        label: (i) => '${widget.first.year + i}',
                        mono: true,
                        onChanged: (i) => _changed(() => _year = widget.first.year + i),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.xl),
          PrimaryButton(label: 'Listo', height: 56, onPressed: () => Navigator.of(context).pop(v)),
        ],
      ),
    );
  }
}

class _Wheel extends StatelessWidget {
  const _Wheel({required this.controller, required this.count, required this.label, required this.onChanged, this.mono = false});
  final FixedExtentScrollController controller;
  final int count;
  final String Function(int) label;
  final ValueChanged<int> onChanged;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ListWheelScrollView.useDelegate(
      controller: controller,
      itemExtent: 48,
      diameterRatio: 1.6,
      perspective: 0.004,
      physics: const FixedExtentScrollPhysics(),
      onSelectedItemChanged: onChanged,
      childDelegate: ListWheelChildBuilderDelegate(
        childCount: count,
        builder: (context, i) => AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final selected = controller.hasClients && controller.selectedItem == i;
            final style = mono ? Type.num(20, strong: selected) : Type.body.copyWith(fontSize: 18, fontWeight: selected ? FontWeight.w600 : FontWeight.w400);
            return Center(
              child: Text(label(i), style: style.copyWith(color: selected ? c.text : c.textTertiary)),
            );
          },
        ),
      ),
    );
  }
}

/// Single-wheel numeric picker (e.g. height in cm) with a live caption.
Future<int?> showNumberWheel(
  BuildContext context, {
  required String title,
  required int initial,
  required int min,
  required int max,
  required String unit,
  String Function(int)? caption,
}) => showModalBottomSheet<int>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  backgroundColor: context.c.surface,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.hero))),
  builder: (_) => _NumberWheel(title: title, initial: initial.clamp(min, max), min: min, max: max, unit: unit, caption: caption),
);

class _NumberWheel extends StatefulWidget {
  const _NumberWheel({required this.title, required this.initial, required this.min, required this.max, required this.unit, this.caption});
  final String title, unit;
  final int initial, min, max;
  final String Function(int)? caption;

  @override
  State<_NumberWheel> createState() => _NumberWheelState();
}

class _NumberWheelState extends State<_NumberWheel> {
  late int _value = widget.initial;
  late final _ctl = FixedExtentScrollController(initialItem: widget.initial - widget.min);

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.xl, Space.m, Space.xl, Space.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: c.lineStrong, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: Space.xl),
          Text(widget.title.toUpperCase(), style: Type.overline.copyWith(color: c.textSecondary)),
          const SizedBox(height: Space.s),
          Semantics(
            liveRegion: true,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '$_value', style: Type.num(40)),
                  TextSpan(
                    text: ' ${widget.unit}',
                    style: Type.title.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
          ),
          if (widget.caption != null) ...[const SizedBox(height: Space.xs), Text(widget.caption!(_value), style: Type.caption.copyWith(color: c.signalText))],
          const SizedBox(height: Space.xl),
          SizedBox(
            height: 220,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Center(
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: c.inset,
                        borderRadius: BorderRadius.circular(Radii.control),
                        border: Border.all(color: c.signal.withValues(alpha: 0.45)),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    const Spacer(flex: 2),
                    Expanded(
                      flex: 3,
                      child: _Wheel(
                        controller: _ctl,
                        count: widget.max - widget.min + 1,
                        label: (i) => '${widget.min + i}',
                        mono: true,
                        onChanged: (i) {
                          HapticFeedback.selectionClick();
                          setState(() => _value = widget.min + i);
                        },
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(widget.unit, style: Type.body.copyWith(color: c.textSecondary)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.xl),
          PrimaryButton(label: 'Listo', height: 56, onPressed: () => Navigator.of(context).pop(_value)),
        ],
      ),
    );
  }
}
