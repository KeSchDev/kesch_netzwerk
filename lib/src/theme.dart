// Aussehen der Netzwerk-Widgets. Jede App gibt hier ihre eigenen Farben und
// Schriften mit (aus AppColors/AppTextStyles), damit die Empfehlungen wie
// ein Teil der App aussehen. Ohne Angabe wird aus dem ThemeData abgeleitet.

import 'package:flutter/material.dart';

class KeschTheme {
  /// Hintergrund von Karte, Leiste, Liste
  final Color flaeche;
  final Color text;
  final Color textLeise;

  /// Knopf-Hintergrund und Akzente
  final Color primaer;

  /// Schrift auf [primaer]
  final Color aufPrimaer;

  /// Linien und Bild-Platzhalter
  final Color rand;

  /// Kennzeichnung „Eigenwerbung“ / „Hinweis“ / „Anzeige“
  final Color kennzeichnungFlaeche;
  final Color kennzeichnungText;

  final TextStyle titel;
  final TextStyle fliesstext;
  final TextStyle meta;
  final TextStyle knopf;
  final TextStyle chip;

  final double radius;
  final bool schatten;

  /// Absender-Streifen oben auf der Karte („LostPlace.Club · Eigenwerbung“).
  /// Ohne Angabe: [primaer] / [aufPrimaer].
  final Color? streifenFlaeche;
  final Color? streifenText;

  /// Logo der App im Absender-Streifen, passend zu [streifenText] gefärbt.
  final Widget? absenderLogo;

  /// Einmaliger Lichtstreifen über dem Motiv, wenn die Karte zum ersten Mal
  /// eine Sekunde sichtbar war. Aus, wenn das System Animationen abschaltet.
  final bool glanz;

  /// Animierte Motive abspielen (animiertes WebP aus dem Admin). Aus = immer
  /// das Standbild, die Animation wird dann auch nicht geladen. Unabhängig
  /// davon bleibt es beim Standbild, wenn das System Animationen abschaltet.
  final bool animationen;

  Color get streifenFlaecheWert => streifenFlaeche ?? primaer;
  Color get streifenTextWert => streifenText ?? aufPrimaer;

  const KeschTheme({
    required this.flaeche,
    required this.text,
    required this.textLeise,
    required this.primaer,
    required this.aufPrimaer,
    required this.rand,
    required this.kennzeichnungFlaeche,
    required this.kennzeichnungText,
    required this.titel,
    required this.fliesstext,
    required this.meta,
    required this.knopf,
    required this.chip,
    this.radius = 16,
    this.schatten = true,
    this.streifenFlaeche,
    this.streifenText,
    this.absenderLogo,
    this.glanz = true,
    this.animationen = true,
  });

  /// Ableitung aus dem Material-Theme, wenn die App nichts mitgibt.
  factory KeschTheme.ausTheme(ThemeData t) {
    final c = t.colorScheme;
    final tt = t.textTheme;
    return KeschTheme(
      flaeche: c.surface,
      text: c.onSurface,
      textLeise: c.onSurfaceVariant,
      primaer: c.primary,
      aufPrimaer: c.onPrimary,
      rand: c.outlineVariant,
      kennzeichnungFlaeche: c.surfaceContainerHighest,
      kennzeichnungText: c.onSurfaceVariant,
      titel: tt.titleMedium ?? const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      fliesstext: tt.bodyMedium ?? const TextStyle(fontSize: 15),
      meta: tt.bodySmall ?? const TextStyle(fontSize: 13),
      knopf: tt.labelLarge ?? const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      chip: tt.labelSmall ?? const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
    );
  }
}

/// Helles und dunkles Theme; das passende wird nach der Helligkeit des
/// aktuellen ThemeData gewählt.
class KeschThemes {
  final KeschTheme hell;
  final KeschTheme dunkel;

  const KeschThemes({required this.hell, required this.dunkel});

  KeschTheme fuer(Brightness helligkeit) =>
      helligkeit == Brightness.dark ? dunkel : hell;
}
