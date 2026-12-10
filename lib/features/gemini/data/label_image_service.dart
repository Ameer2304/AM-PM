import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/features/gemini/domain/gemini_config.dart';
import 'package:am_pm/features/gemini/domain/gemini_models.dart';

/// Picks one user-selected label photo (using the system picker with zero new
/// permissions), downscales it to max 1280 px long side, and re-encodes as
/// JPEG (stripping EXIF metadata).
abstract class LabelImageService {
  Future<PreparedLabelImage?> pickAndPrepareLabelImage();
}

/// Production [LabelImageService] using `file_picker` (same path as product
/// photos; no `CAMERA` or storage permission) and `AmPmWidgetBridgePlugin`'s
/// native `prepareLabelImage` downscaler/JPEG re-encoder.
class AndroidLabelImageService implements LabelImageService {
  static const MethodChannel _channel =
      MethodChannel('com.example.am_pm/widget_bridge');

  const AndroidLabelImageService();

  @override
  Future<PreparedLabelImage?> pickAndPrepareLabelImage() async {
    final picked = await FilePicker.pickFile(type: FileType.image);
    final path = picked?.path;
    if (path == null || path.trim().isEmpty) return null;

    final Map<String, dynamic>? result;
    try {
      result = await _channel.invokeMapMethod<String, dynamic>(
        'prepareLabelImage',
        <String, Object>{
          'path': path,
          'maxLongSide': PreparedLabelImage.maxLongSide,
          'quality': 85,
        },
      );
    } on PlatformException {
      throw const GeminiException(
        GeminiErrorKind.invalidResponse,
        'Could not prepare that image. Try another photo.',
      );
    }

    if (result == null) {
      throw const GeminiException(
        GeminiErrorKind.invalidResponse,
        'Could not prepare that image. Try another photo.',
      );
    }
    final bytes = result['bytes'];
    final width = (result['width'] as num?)?.toInt() ?? 0;
    final height = (result['height'] as num?)?.toInt() ?? 0;
    if (bytes is! Uint8List ||
        bytes.isEmpty ||
        bytes.length > PreparedLabelImage.maxEncodedBytes ||
        width <= 0 ||
        height <= 0 ||
        width > PreparedLabelImage.maxLongSide ||
        height > PreparedLabelImage.maxLongSide ||
        !PreparedLabelImage.isJpeg(bytes) ||
        PreparedLabelImage.hasExifMarker(bytes)) {
      throw const GeminiException(
        GeminiErrorKind.invalidResponse,
        'Could not safely re-encode that photo as JPEG.',
      );
    }

    return PreparedLabelImage(
      jpegBytes: bytes,
      width: width,
      height: height,
    );
  }
}

/// Riverpod provider supplying [LabelImageService] (overridable in tests).
final labelImageServiceProvider = Provider<LabelImageService>(
  (ref) => const AndroidLabelImageService(),
);
