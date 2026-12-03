import 'package:am_pm/cores/cores.dart';

class DropDownWidget extends StatelessWidget {
  final String? label;
  final String hintText;
  final ValueChanged<String?> onChanged;
  final String? initialValue;
  final bool? tapped;
  final String? text;
  final List<String> dropDownList;
  final ValueChanged<bool?> onTapped;

  const DropDownWidget({
    this.label,
    required this.dropDownList,
    required this.hintText,
    required this.onChanged,
    required this.onTapped,
    this.initialValue,
    this.tapped,
    this.text,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 0.0).copyWith(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label != null
              ? TextWidget(
                  label!,
                  fontWeight: w500,
                  fontSize: kfsTiny,
                )
              : const SizedBox.shrink(),
          _CustomDropdown(
            hintText: hintText,
            initialValue: initialValue,
            dropDownList: dropDownList,
            onChanged: onChanged,
            onTapped: onTapped,
          )
        ].separate(7.h.verticalSpace),
      ),
    );
  }
}

class _CustomDropdown extends StatefulWidget {
  final String hintText;
  final List<String> dropDownList;
  final Function(String) onChanged;
  final Function(bool?) onTapped;
  final String? initialValue;

  const _CustomDropdown({
    required this.hintText,
    required this.dropDownList,
    required this.onChanged,
    required this.onTapped,
    this.initialValue,
  });

  @override
  _CustomDropdownState createState() => _CustomDropdownState();
}

class _CustomDropdownState extends State<_CustomDropdown> {
  bool _isDropDown = false;
  String? _selectedText;

  @override
  void initState() {
    super.initState();
    _selectedText = widget.initialValue;
  }

  @override
  void didUpdateWidget(covariant _CustomDropdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialValue != oldWidget.initialValue) {
      _selectedText = widget.initialValue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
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
            onTap: () {
              setState(() {
                _isDropDown = !_isDropDown;
              });
              widget.onTapped(_isDropDown);
            },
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
                        widget.hintText,
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                    if (_selectedText != null) ...[
                      8.w.horizontalSpace,
                      Flexible(
                        child: TextWidget(
                          _selectedText!,
                          textColor: const Color(0xff999999),
                          fontWeight: FontWeight.w500,
                          fontSize: 12,
                          textAlign: TextAlign.end,
                        ),
                      ),
                      5.w.horizontalSpace,
                    ],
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
          if (_isDropDown)
            Divider(height: .1.h, color: Colors.grey.withValues(alpha: 0.5))
                .padding(horizontal: kfsTiny.w),
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(
                widget.dropDownList.length * 2 - 1,
                (index) {
                  if (index.isOdd) {
                    return Padding(
                      padding: EdgeInsets.symmetric(horizontal: kfsTiny.w),
                      child: Divider(
                        color: Colors.grey.withValues(alpha: 0.2),
                        thickness: 1,
                        height: 1,
                      ),
                    );
                  }
                  final itemIndex = index ~/ 2;
                  final item = widget.dropDownList[itemIndex];
                  return InkWell(
                    onTap: () {
                      setState(() {
                        _selectedText = item;
                        _isDropDown = false;
                      });
                      widget.onTapped(false);
                      widget.onChanged(item);
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Container(
                        width: double.infinity,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(
                          horizontal: kfsMedium,
                          vertical: kfsVeryTiny,
                        ),
                        child: TextWidget(
                          item,
                          fontWeight: w500,
                          fontSize: kfsVeryTiny,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            crossFadeState: _isDropDown
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: duration300,
          ),
        ],
      ),
    );
  }
}
