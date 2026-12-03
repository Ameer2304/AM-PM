import 'package:intl/intl.dart' show DateFormat;
import 'package:am_pm/cores/cores.dart';

class CalendarDropdown extends StatefulWidget {
  final String text;
  final DateTime? date;
  final String? errorText;
  final Function(DateTime) onDateSelected;
  final bool futureOnly;
  final VoidCallback? onClear;

  const CalendarDropdown({
    super.key,
    required this.text,
    required this.onDateSelected,
    this.errorText,
    this.date,
    this.futureOnly = true,
    this.onClear,
  });

  @override
  State<CalendarDropdown> createState() => _CalendarDropdownState();
}

class _CalendarDropdownState extends State<CalendarDropdown> {
  bool _isDropDown = false;
  DateTime? _selectedDate;
  Key _calendarKey = UniqueKey();

  void _toggleDropdown() {
    setState(() {
      _isDropDown = !_isDropDown;
      if (_isDropDown) {
        _calendarKey = UniqueKey();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.date;
  }

  @override
  void didUpdateWidget(covariant CalendarDropdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.date != oldWidget.date) {
      _selectedDate = widget.date;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    final firstDate = DateTime(now.year - 5);
    final lastDate = DateTime(now.year + 10);
    DateTime initialDate = _selectedDate ?? now;
    if (initialDate.isBefore(firstDate)) {
      initialDate = firstDate;
    } else if (initialDate.isAfter(lastDate)) {
      initialDate = lastDate;
    }

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final calendarHeight = (350.h * textScale).clamp(350.0, 560.0);

    return Column(
      children: [
        Container(
          width: double.maxFinite,
          decoration: BoxDecoration(
            border: Border.all(
                color: isDark ? Palette.darkGrey : const Color(0xffF1F1F1),
                width: 2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: _toggleDropdown,
                borderRadius: BorderRadius.circular(10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 54),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: kfsVeryTiny.w,
                      vertical: 10.h,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: TextWidget(
                            widget.text,
                            fontWeight: FontWeight.w500,
                            fontSize: 12,
                          ),
                        ),
                        if (_selectedDate != null) ...[
                          8.w.horizontalSpace,
                          Flexible(
                            child: TextWidget(
                              DateFormat('MMM d, yyyy').format(_selectedDate!),
                              textColor: const Color(0xff999999),
                              fontWeight: FontWeight.w500,
                              fontSize: 12,
                              textAlign: TextAlign.end,
                            ),
                          ),
                        ],
                        if (_selectedDate != null && widget.onClear != null)
                          IconButton(
                            tooltip: 'Clear date',
                            onPressed: () {
                              setState(() {
                                _selectedDate = null;
                                _isDropDown = false;
                              });
                              widget.onClear!();
                            },
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            icon: const Icon(
                              Icons.close,
                              size: 16,
                              color: Color(0xff999999),
                            ),
                          ),
                        AnimatedRotation(
                          turns: _isDropDown ? 0.5 : 0,
                          duration: const Duration(milliseconds: 300),
                          child: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: Color(0xff999999),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              AnimatedCrossFade(
                firstChild: const SizedBox.shrink(),
                secondChild: SizedBox(
                  height: calendarHeight,
                  child: CalendarDatePicker(
                    key: _calendarKey,
                    initialDate: initialDate,
                    firstDate: firstDate,
                    lastDate: lastDate,
                    onDateChanged: (DateTime date) {
                      if (!widget.futureOnly || isDateInFuture(date)) {
                        setState(() {
                          _selectedDate = date;
                          _isDropDown = false;
                        });
                        widget.onDateSelected(date);
                      } else {
                        Toast.showWarningToast(
                          message: 'You must pick a day after today',
                        );
                      }
                    },
                  ),
                ),
                crossFadeState: _isDropDown
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 500),
              ),
            ],
          ),
        ),
        if (widget.errorText != null)
          TextWidget(
            widget.errorText!,
            textColor: Palette.red,
          ).padding(vertical: 4.h),
      ],
    );
  }
}
