import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Shares what [boundary] shows as a PNG file.
Future<void> sharePicture(
  BuildContext context,
  GlobalKey boundary, {
  required String name,
  String? text,
}) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final render =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  // Sharp enough for a story on any phone.
  final image = await render.toImage(pixelRatio: 1080 / render.size.width);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  final file = File('${(await getTemporaryDirectory()).path}/$name.png');
  await file.writeAsBytes(png!.buffer.asUint8List(), flush: true);
  await Share.shareXFiles(
    [XFile(file.path, mimeType: 'image/png')],
    text: text,
    sharePositionOrigin: origin,
  );
}
