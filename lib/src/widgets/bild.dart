import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../modelle.dart';

/// Seitenverhältnisse der Standardformate (Breite / Höhe).
const Map<String, double> keschFormatVerhaeltnis = {
  'banner': 320 / 50,
  'karte': 400 / 225,
  'quadrat': 1,
  'hoch': 360 / 640,
  'breit': 600 / 314,
  'icon': 1,
  'screenshot': 360 / 780,
};

double keschVerhaeltnis(String? format) =>
    keschFormatVerhaeltnis[format] ?? 16 / 9;

/// Zeigt ein Motiv in der passenden Auflösung. Bis es geladen ist, steht der
/// eingebettete Platzhalter da (oder eine ruhige Fläche).
class KeschBildAnzeige extends StatelessWidget {
  final KeschBild bild;
  final BoxFit fit;
  final Color hintergrund;

  const KeschBildAnzeige({
    super.key,
    required this.bild,
    required this.hintergrund,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final dichte = MediaQuery.devicePixelRatioOf(context);
    final platzhalter = bild.platzhalterBytes;

    Widget ersatz() => platzhalter != null
        ? Image.memory(
            platzhalter,
            fit: fit,
            gaplessPlayback: true,
            filterQuality: FilterQuality.low,
            errorBuilder: (_, __, ___) => ColoredBox(color: hintergrund),
          )
        : ColoredBox(color: hintergrund);

    return Semantics(
      label: bild.alt,
      image: true,
      child: CachedNetworkImage(
        imageUrl: bild.urlFuer(dichte),
        fit: fit,
        fadeInDuration: const Duration(milliseconds: 180),
        placeholder: (_, __) => ersatz(),
        errorWidget: (_, __, ___) => ersatz(),
      ),
    );
  }
}
