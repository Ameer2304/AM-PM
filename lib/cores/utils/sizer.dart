import 'dart:math';

import 'package:am_pm/cores/cores.dart';

BuildContext? get safeContext => navigatorKey.currentContext;

double get screenWidth =>
    safeContext != null ? MediaQuery.sizeOf(safeContext!).width : 375;
double get screenHeight =>
    safeContext != null ? MediaQuery.sizeOf(safeContext!).height : 375;

extension Sizers on num {
  SizedBox get verticalSpace {
    return switch (screenWidth > 640) {
      true => SizedBox(height: toDouble()),
      false => SizedBox(
          height: ((screenHeight / Config.baseHeight) * this).toDouble()),
    };
  }

  SizedBox get horizontalSpace {
    return switch (screenWidth > 640) {
      true => SizedBox(width: toDouble()),
      false =>
        SizedBox(width: ((screenWidth / Config.baseWidth) * this).toDouble()),
    };
  }

  double get sp {
    // Text widgets apply MediaQuery.textScaler automatically; scaling here too
    // would double-scale system font sizes.
    return switch (screenWidth > 640) {
      true => toDouble(),
      false => (min(
            screenWidth / Config.baseWidth,
            screenHeight / Config.baseHeight,
          )) *
          toDouble(),
    };
  }

  double get h {
    return switch (screenWidth > 640) {
      true => toDouble(),
      false => ((screenHeight / Config.baseHeight) * this).toDouble(),
    };
  }

  double get w {
    return switch (screenWidth > Config.breakpoint) {
      true => toDouble(),
      false => ((screenWidth / Config.baseWidth) * this).toDouble(),
    };
  }
}

class Config {
  static double breakpoint = 640;
  static double baseWidth = 375;
  static double baseHeight = 812;
}
