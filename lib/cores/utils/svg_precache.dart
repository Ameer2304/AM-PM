import 'package:flutter_svg/svg.dart';
import 'package:skeen/cores/cores.dart';

Future<void> svgPrecacheImage() async {
  final svgs = [];

  for (String element in svgs) {
    var loader = SvgAssetLoader(element);
    try {
      svg.cache.putIfAbsent(
        loader.cacheKey(null),
        () => loader.loadBytes(null),
      );
    } catch (_) {}
  }
}

void preCacheAssetImages(BuildContext context) {
  final images = [
    Assets.cancel,
    Assets.check,
    Assets.eye,
    Assets.eyeClose,
    Assets.onboarding1,
    Assets.onboarding2,
    Assets.onboarding3,
    Assets.medicalHistory,
    Assets.checkSelected,
    Assets.checkUnSelected,
    Assets.arrowLeft,
    Assets.add,
  ];

  for (String image in images) {
    precacheImage(AssetImage(image), context);
  }
}
