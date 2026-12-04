import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../theme/sprout_theme.dart';

/// Edits a draft value. Only Done returns it; Cancel or dismissal returns null.
Future<int?> pickWateringInterval(BuildContext context, int initial) {
  var draft = initial;
  return showCupertinoModalPopup<int>(
    context: context,
    semanticsDismissible: true,
    builder: (context) => _PickerSheet(
      title: 'Watering',
      onDone: () => Navigator.pop(context, draft),
      child: _IntervalWheel(
        initial: initial,
        onChanged: (value) => draft = value,
      ),
    ),
  );
}

Future<DateTime?> pickWateringDate(BuildContext context, DateTime initial) {
  var draft = initial;
  return showCupertinoModalPopup<DateTime>(
    context: context,
    semanticsDismissible: true,
    builder: (context) => _PickerSheet(
      title: 'Watering Date',
      onDone: () => Navigator.pop(context, draft),
      child: CupertinoDatePicker(
        key: const ValueKey('watering-date-wheel'),
        mode: CupertinoDatePickerMode.date,
        initialDateTime: initial,
        minimumDate: DateTime(2000),
        maximumDate: DateTime(2100),
        onDateTimeChanged: (value) => draft = value,
      ),
    ),
  );
}

class _PickerSheet extends StatelessWidget {
  const _PickerSheet({
    required this.title,
    required this.onDone,
    required this.child,
  });
  final String title;
  final VoidCallback onDone;
  final Widget child;

  @override
  Widget build(BuildContext context) => CupertinoTheme(
    data: CupertinoThemeData(
      brightness: Brightness.light,
      primaryColor: SproutColors.green,
      textTheme: CupertinoTextThemeData(
        pickerTextStyle: sproutText(21),
        dateTimePickerTextStyle: sproutText(21),
      ),
    ),
    child: DefaultTextStyle(
      style: sproutText(16),
      child: Container(
        decoration: const BoxDecoration(
          color: CupertinoColors.systemBackground,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: math.min(340, MediaQuery.sizeOf(context).height * .75),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      CupertinoButton(
                        key: const ValueKey('picker-cancel'),
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                      Expanded(
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: sproutText(16, weight: FontWeight.w600),
                        ),
                      ),
                      CupertinoButton(
                        key: const ValueKey('picker-done'),
                        onPressed: onDone,
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
                Container(height: .5, color: SproutColors.border),
                Expanded(child: child),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _IntervalWheel extends StatefulWidget {
  const _IntervalWheel({required this.initial, required this.onChanged});
  final int initial;
  final ValueChanged<int> onChanged;
  @override
  State<_IntervalWheel> createState() => _IntervalWheelState();
}

class _IntervalWheelState extends State<_IntervalWheel> {
  late final _controller = FixedExtentScrollController(
    initialItem: widget.initial - 1,
  );
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CupertinoPicker.builder(
    key: const ValueKey('watering-interval-wheel'),
    scrollController: _controller,
    itemExtent: 44,
    childCount: 365,
    onSelectedItemChanged: (index) => widget.onChanged(index + 1),
    itemBuilder: (context, index) => Center(
      child: Text('Every ${index + 1} ${index == 0 ? 'day' : 'days'}'),
    ),
  );
}
