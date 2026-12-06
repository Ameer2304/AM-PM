import 'package:flutter/services.dart';
import 'package:am_pm/cores/cores.dart';

class TextFieldWidget extends StatelessWidget {
  final TextEditingController? textController;
  final String? hintText;
  final Widget? suffixIcon;
  final void Function(String)? onChanged;
  final String? Function(String?)? validator;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputType? keyboardType;
  final int? minLines;
  final int? maxLines;
  final int? maxLength;
  final TextInputAction? textInputAction;
  final String? errorText;
  final void Function(String)? onSubmit;

  const TextFieldWidget({
    this.textController,
    this.errorText,
    this.textInputAction,
    this.onSubmit,
    this.hintText,
    this.minLines,
    this.maxLines,
    this.maxLength,
    this.suffixIcon,
    this.onChanged,
    super.key,
    this.validator,
    this.inputFormatters,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(kfsVeryTiny),
      borderSide: BorderSide(
        style: BorderStyle.solid,
        color: isDark ? Palette.darkGrey : Palette.borderColor,
      ),
    );

    return TextFormField(
      textInputAction: textInputAction,
      controller: textController,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: TextStyle(
        fontFamily: Assets.poppins,
        fontSize: kfsTiny.sp,
        color: isDark ? Palette.text1 : Palette.text2,
      ),
      minLines: minLines,
      maxLines: maxLines,
      maxLength: maxLength,
      decoration: InputDecoration(
        errorText: errorText,
        suffixIcon: suffixIcon ?? const SizedBox.shrink(),
        hintStyle: TextStyle(
          fontFamily: Assets.poppins,
          color: Palette.text1,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(kfsVeryTiny),
          borderSide: const BorderSide(
            style: BorderStyle.solid,
            color: Palette.primaryColor,
          ),
        ),
        hintText: hintText,
      ),
      onFieldSubmitted: onSubmit,
      onChanged: onChanged,
      validator: validator,
    );
  }
}
