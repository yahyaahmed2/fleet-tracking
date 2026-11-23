import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

abstract final class VehicleMarkerIcon {
  static Future<BitmapDescriptor> create(double devicePixelRatio) async {
    const logicalSize = 44.0;
    final pictureInfo = await vg.loadPicture(
      const SvgAssetLoader('assets/car.svg'),
      null,
    );
    try {
      final scale = math.min(
        logicalSize / pictureInfo.size.width,
        logicalSize / pictureInfo.size.height,
      );
      final renderedWidth = pictureInfo.size.width * scale;
      final renderedHeight = pictureInfo.size.height * scale;
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder)
        ..scale(devicePixelRatio)
        ..translate(
          (logicalSize - renderedWidth) / 2,
          (logicalSize - renderedHeight) / 2,
        )
        ..scale(scale)
        ..drawPicture(pictureInfo.picture);
      final picture = recorder.endRecording();
      try {
        final image = await picture.toImage(
          (logicalSize * devicePixelRatio).round(),
          (logicalSize * devicePixelRatio).round(),
        );
        try {
          final byteData = await image.toByteData(
            format: ui.ImageByteFormat.png,
          );
          if (byteData == null) {
            throw StateError('Unable to encode the vehicle SVG as PNG.');
          }
          return BitmapDescriptor.bytes(
            byteData.buffer.asUint8List(
              byteData.offsetInBytes,
              byteData.lengthInBytes,
            ),
            imagePixelRatio: devicePixelRatio,
          );
        } finally {
          image.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      pictureInfo.picture.dispose();
    }
  }
}
