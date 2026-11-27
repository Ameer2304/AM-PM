import 'package:flutter_svg/svg.dart';
import 'package:am_pm/cores/cores.dart';

class ImageWidget extends StatelessWidget {
  const ImageWidget({
    super.key,
    required this.url,
    this.fit = BoxFit.contain,
    this.height,
    this.width,
    this.color,
    this.scale,
  });

  final String url;
  final BoxFit fit;
  final double? scale;
  final double? height;
  final double? width;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final imageType = url._detectImageType();

    return switch (imageType) {
      _ImageType.pngAsset => Image.asset(
          url,
          height: height,
          width: width,
          fit: fit,
          color: color,
          scale: scale,
        ),
      _ImageType.svgAsset => SvgPicture.asset(
          url,
          height: height,
          width: width,
          fit: fit,
          colorFilter:
              color != null ? ColorFilter.mode(color!, BlendMode.srcIn) : null,
        ),
      _ImageType.unknown => const SizedBox.shrink(),
    };
  }
}

enum _ImageType { svgAsset, pngAsset, unknown }

extension _ImageTypeDetector on String {
  _ImageType _detectImageType() {
    final lower = toLowerCase();
    if (lower.endsWith('.svg')) {
      return _ImageType.svgAsset;
    } else if (lower.endsWith('.png')) {
      return _ImageType.pngAsset;
    }
    return _ImageType.unknown;
  }
}
