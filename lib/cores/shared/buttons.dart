import 'package:am_pm/cores/cores.dart';

class Button extends StatefulWidget {
  const Button({
    super.key,
    this.text,
    required this.onTap,
    this.color,
    this.textColor,
    this.textSize = kfsTiny,
    this.height,
    this.width,
    this.useHeightOrWidth = true,
    this.textFontWeight = w500,
    this.circular = true,
    this.active = true,
    this.child,
  }) : borderColor = null;

  const Button.withBorderLine({
    super.key,
    this.text,
    this.onTap,
    this.color = Palette.transparent,
    this.borderColor = Palette.primaryColor,
    this.textColor = Palette.primaryColor,
    this.textSize = kfsTiny,
    this.height,
    this.width,
    this.useHeightOrWidth = true,
    this.textFontWeight = w500,
    this.circular = true,
    this.active = true,
    this.child,
  });

  final String? text;
  final void Function()? onTap;
  final bool active;
  final Color? color;
  final Color? textColor;
  final Color? borderColor;
  final double? textSize;
  final double? height;
  final double? width;
  final FontWeight? textFontWeight;
  final bool circular;
  final bool? useHeightOrWidth;
  final Widget? child;

  @override
  State<Button> createState() => _ButtonState();
}

class _ButtonState extends State<Button> {
  @override
  Widget build(BuildContext context) {
    const double defaultHeight = kfs56;

    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: widget.useHeightOrWidth == false
            ? 48.0
            : (widget.height ?? defaultHeight),
        minWidth: widget.width ?? 0,
        maxWidth: widget.width ?? double.infinity,
      ),
      child: TextButton(
        onPressed: widget.onTap,
        style: getButtonStyle(),
        child: widget.child ?? getButtonChild(),
      ),
    );
  }

  ButtonStyle getButtonStyle() {
    final shape = WidgetStateProperty.all<RoundedRectangleBorder>(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kfsMedium.w),
        side: BorderSide(color: widget.borderColor ?? Palette.transparent),
      ),
    );

    final backgroundColor = widget.active == false
        ? WidgetStateProperty.all(Palette.primaryColor)
        : WidgetStateProperty.all(widget.color ?? Palette.primaryColor);

    return ButtonStyle(
      shape: shape,
      overlayColor:
          WidgetStateColor.resolveWith((states) => Palette.transparent),
      backgroundColor: backgroundColor,
    );
  }

  Widget getButtonChild() {
    return Center(
      child: TextWidget(
        widget.text ?? 'no text',
        onTap: widget.onTap,
        textColor: widget.textColor ?? Palette.white,
        fontSize: widget.textSize,
        fontWeight: widget.textFontWeight,
      ),
    );
  }
}
