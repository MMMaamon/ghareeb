import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:web/web.dart' as web;

ImageProvider characterImage(String asset) => _CharacterAsset(asset);

/// Browser-decoded textures can be transparent on software CanvasKit.
/// Upload a CPU bitmap instead, once per cached asset. This also avoids a
/// separate HTML view and extra compositor layer for each reply in a thread.
class _CharacterAsset extends AssetImage {
  const _CharacterAsset(super.assetName);

  @override
  ImageStreamCompleter loadImage(
    AssetBundleImageKey key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(_read(key));

  static Future<ImageInfo> _read(AssetBundleImageKey key) async {
    final data = await key.bundle.load(key.name);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final source = web.HTMLImageElement()
      ..src = 'data:image/webp;base64,${base64Encode(bytes)}';
    await source.decode().toDart;
    final w = source.naturalWidth;
    final h = source.naturalHeight;
    final canvas = web.HTMLCanvasElement()
      ..width = w
      ..height = h;
    final context = canvas.getContext('2d') as web.CanvasRenderingContext2D;
    context.drawImage(source, 0, 0);
    final rgba = context.getImageData(0, 0, w, h).data.toDart;
    final pixels = Uint8List.view(
      rgba.buffer,
      rgba.offsetInBytes,
      rgba.lengthInBytes,
    );
    // getImageData returns straight alpha. Flutter expects premultiplied RGBA.
    for (var i = 0; i < pixels.length; i += 4) {
      final alpha = pixels[i + 3];
      if (alpha == 255) continue;
      for (var channel = i; channel < i + 3; channel++) {
        pixels[channel] = (pixels[channel] * alpha + 127) ~/ 255;
      }
    }
    final ready = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      w,
      h,
      ui.PixelFormat.rgba8888,
      ready.complete,
    );
    return ImageInfo(image: await ready.future, scale: key.scale);
  }
}
