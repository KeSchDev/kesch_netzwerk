import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../modelle.dart';

/// Seitenverhältnisse der Standardformate (Breite / Höhe).
const Map<String, double> keschFormatVerhaeltnis = {
  'quer': 16 / 9,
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
///
/// Hat das Motiv eine Animation ([KeschBild.animation], animiertes WebP), wird
/// sie zusätzlich geladen und über das Standbild geblendet, sobald ihr erstes
/// Bild da ist. Das Standbild bleibt darunter liegen: Lädt die Animation nicht,
/// ändert sich nichts. Schaltet das System Animationen ab („Bewegung
/// reduzieren“) oder ist [animiert] false, bleibt es beim Standbild, und die
/// Animation wird gar nicht erst geladen.
class KeschBildAnzeige extends StatelessWidget {
  final KeschBild bild;
  final BoxFit fit;
  final Color hintergrund;

  /// Animation abspielen, wenn das Motiv eine hat.
  final bool animiert;

  const KeschBildAnzeige({
    super.key,
    required this.bild,
    required this.hintergrund,
    this.fit = BoxFit.cover,
    this.animiert = true,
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

    final standbild = Semantics(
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

    final animation = bild.animation;
    if (animation == null ||
        !animiert ||
        MediaQuery.disableAnimationsOf(context)) {
      return standbild;
    }

    return Stack(
      // Das Standbild bestimmt die Größe wie bisher, die Animation füllt sie.
      fit: StackFit.passthrough,
      children: [
        standbild,
        Positioned.fill(
          child: ExcludeSemantics(
            child: Image(
              image: CachedNetworkImageProvider(animation.url),
              fit: fit,
              gaplessPlayback: true,
              frameBuilder: (context, kind, bildNr, sofortDa) =>
                  AnimatedOpacity(
                opacity: bildNr == null ? 0 : 1,
                duration: sofortDa
                    ? Duration.zero
                    : const Duration(milliseconds: 250),
                child: kind,
              ),
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );
  }
}
