// Draws the app icon and the launch image with the app's own colors and font.
//
//   flutter test tool/render_brand.dart && tool/install_brand.sh
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _ink = Color(0xFF2F3A6B);
const _sun = Color(0xFFFFD98A);

/// The cloud of the mark, symmetric, in a 160 x 100 box at [origin].
Path _cloud(Offset origin, double s) {
  Offset at(double x, double y) => origin + Offset(x * s, y * s);
  return Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromPoints(at(6, 50), at(154, 98)),
        Radius.circular(24 * s),
      ),
    )
    ..addOval(Rect.fromCircle(center: at(44, 54), radius: 27 * s))
    ..addOval(Rect.fromCircle(center: at(80, 40), radius: 38 * s))
    ..addOval(Rect.fromCircle(center: at(118, 56), radius: 25 * s));
}

/// Nimbo, the mascot, as drawn in Rive: assets/brand/mascot.png is a still
/// of its artboard (see the README for how to take a new one).
late ui.Image mascot;

/// The mark: the mascot, in about 160 x 100 units of [s] at [origin] (it
/// stands a little taller than that box).
void drawMark(Canvas canvas, Offset origin, double s) {
  // The part of the artboard the mascot stands in.
  final source = Rect.fromLTRB(
    mascot.width * 0.12,
    mascot.height * 0.27,
    mascot.width * 0.88,
    mascot.height * 0.93,
  );
  final width = 160 * s;
  final height = width * source.height / source.width;
  canvas.drawImageRect(
    mascot,
    source,
    Rect.fromLTWH(origin.dx, origin.dy + 50 * s - height / 2, width, height),
    Paint()..filterQuality = FilterQuality.high,
  );
}

void drawIcon(Canvas canvas, double size) {
  final rect = Offset.zero & Size.square(size);
  canvas.drawRect(
    rect,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF7FB6FF), Color(0xFFC6DDFF), Color(0xFFFFE0CC)],
        stops: [0, 0.6, 1],
      ).createShader(rect),
  );
  final u = size / 1024;
  final sun = Offset(790 * u, 250 * u);
  canvas.drawCircle(
    sun,
    330 * u,
    Paint()
      ..shader = RadialGradient(
        colors: [_sun.withValues(alpha: 0.85), _sun.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: sun, radius: 330 * u)),
  );
  canvas.drawCircle(sun, 120 * u, Paint()..color = const Color(0xFFFFEDBB));

  // Far clouds.
  canvas.drawPath(
    _cloud(Offset(-120 * u, 610 * u), 2.6 * u),
    Paint()..color = Colors.white.withValues(alpha: 0.45),
  );
  canvas.drawPath(
    _cloud(Offset(700 * u, 760 * u), 2.9 * u),
    Paint()..color = Colors.white.withValues(alpha: 0.5),
  );

  const s = 5.5;
  drawMark(canvas, Offset((1024 - 160 * s) / 2 * u, 285 * u), s * u);
}

void drawLaunch(Canvas canvas, Size size) {
  final s = size.width / 200;
  drawMark(canvas, Offset(32 * s, 22 * s), s * 0.85);
  final paragraph =
      (ui.ParagraphBuilder(ui.ParagraphStyle(textAlign: TextAlign.center))
            ..pushStyle(
              ui.TextStyle(
                fontFamily: 'Nunito',
                fontSize: 34 * s,
                fontWeight: FontWeight.w900,
                fontVariations: const [FontVariation('wght', 900)],
                color: _ink,
              ),
            )
            ..addText('nimbo'))
          .build()
        ..layout(ui.ParagraphConstraints(width: size.width));
  canvas.drawParagraph(paragraph, Offset(0, 128 * s));
}

Future<void> _save(
  String path,
  Size size,
  void Function(Canvas canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  final image = await recorder.endRecording().toImage(
    size.width.round(),
    size.height.round(),
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('render the brand images', (tester) async {
    await tester.runAsync(() async {
      final font = File('assets/fonts/Nunito.ttf').readAsBytesSync();
      await (FontLoader(
        'Nunito',
      )..addFont(Future.value(ByteData.sublistView(font)))).load();
      final codec = await ui.instantiateImageCodec(
        File('assets/brand/mascot.png').readAsBytesSync(),
      );
      mascot = (await codec.getNextFrame()).image;
      await _save(
        'assets/brand/icon.png',
        const Size.square(1024),
        (canvas) => drawIcon(canvas, 1024),
      );
      const launch = Size(600, 540);
      await _save(
        'assets/brand/launch.png',
        launch,
        (canvas) => drawLaunch(canvas, launch),
      );
    });
  });
}

// ignore: unused_element
double _unused = math.pi;
