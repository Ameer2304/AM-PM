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

    return Column(
      children: [
        AnimatedContainer(
          width: double.maxFinite,
          duration: const Duration(milliseconds: 500),
          height: _isDropDown ? 350.h + 58.h : 58.h,
          decoration: BoxDecoration(
            border: Border.all(
                color: isDark ? Palette.darkGrey : const Color(0xffF1F1F1),
                width: 2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggleDropdown,
                  child: SizedBox(
                    height: 54.h,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextWidget(
                          widget.text,
                          fontWeight: FontWeight.w500,
                          fontSize: 12.sp,
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_selectedDate != null)
                              TextWidget(
                                DateFormat('MMM d, yyyy')
                                    .format(_selectedDate!),
                                textColor: const Color(0xff999999),
                                fontWeight: FontWeight.w500,
                                fontSize: 12.sp,
                              ).padding(right: 5.w),
                            if (_selectedDate != null && widget.onClear != null)
                              GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _selectedDate = null;
                                    _isDropDown = false;
                                  });
                                  widget.onClear!();
                                },
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 4),
                                  child: Icon(
                                    Icons.close,
                                    size: 16,
                                    color: Color(0xff999999),
                                  ),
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
                        )
                      ],
                    ).padding(horizontal: kfsVeryTiny.w),
                  ),
                ),
              ),
              AnimatedCrossFade(
                firstChild: const SizedBox(),
                secondChild: SizedBox(
                  height: 350.h,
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
