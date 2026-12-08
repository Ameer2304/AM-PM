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
    this.textFontWeight = w600,
    this.circular = true,
    this.active = true,
    this.child,
  }) : borderColor = null;

  const Button.withBorderLine({
    super.key,
    this.text,
    this.onTap,
    this.color = Palette.transparent,
    this.borderColor,
    this.textColor,
    this.textSize = kfsTiny,
    this.height,
    this.width,
    this.useHeightOrWidth = true,
    this.textFontWeight = w600,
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
    const double defaultHeight = 52.0;
    final cs = Theme.of(context).colorScheme;
    final isOutlined = widget.color == Palette.transparent;
    final bg = isOutlined
        ? Colors.transparent
        : (widget.color ?? cs.primary);
    final fg = widget.textColor ??
        (isOutlined ? cs.primary : cs.onPrimary);
    final border = widget.borderColor ??
        (isOutlined ? cs.outline : Colors.transparent);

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
        style: ButtonStyle(
          shape: WidgetStateProperty.all<OutlinedBorder>(
            StadiumBorder(side: BorderSide(color: border)),
          ),
          backgroundColor: WidgetStateProperty.all(bg),
          foregroundColor: WidgetStateProperty.all(fg),
          padding: WidgetStateProperty.all(
            const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
        ),
        child: widget.child ??
            Center(
              child: TextWidget(
                widget.text ?? 'no text',
                textColor: fg,
                fontSize: widget.textSize,
                fontWeight: widget.textFontWeight,
              ),
            ),
      ),
    );
  }
}
