// Datenmodelle des Feeds `GET {basis}/feed/v1/{app}.json` (format 1).
//
// Alles wird tolerant gelesen: fehlende oder falsche Felder bekommen einen
// Standardwert, statt den ganzen Feed zu verwerfen. Unbekannte Felder werden
// ignoriert, damit der Server neue Felder ergänzen kann, ohne alte
// App-Versionen zu stören.

import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Color;

/// Nutzungsstufe des Geräts. Bestimmt, welche Plätze und Kampagnen gelten.
enum KeschStufe { standard, basic, premium }

// ─── Hilfen zum Lesen ───

int _int(Object? o, [int standard = 0]) {
  if (o is int) return o;
  if (o is num) return o.toInt();
  if (o is String) return int.tryParse(o) ?? standard;
  return standard;
}

String? _str(Object? o) {
  if (o == null) return null;
  final s = o.toString().trim();
  return s.isEmpty ? null : s;
}

bool _bool(Object? o) => o == true || o == 1 || o == '1' || o == 'true';

Map<String, dynamic> _map(Object? o) =>
    o is Map ? o.map((k, v) => MapEntry(k.toString(), v)) : <String, dynamic>{};

List<dynamic> _list(Object? o) => o is List ? o : const [];

List<String> _strListe(Object? o) =>
    [for (final e in _list(o)) if (_str(e) != null) _str(e)!];

DateTime? _zeit(Object? o) {
  final s = _str(o);
  return s == null ? null : DateTime.tryParse(s);
}

Color? _farbe(Object? o) {
  final s = _str(o);
  if (s == null) return null;
  final hex = s.replaceFirst('#', '');
  if (hex.length != 6) return null;
  final wert = int.tryParse(hex, radix: 16);
  return wert == null ? null : Color(0xFF000000 | wert);
}

// ─── Bild (Motiv oder Icon) ───

/// Animierte Fassung eines Motivs: ein animiertes WebP in einer Auflösung.
/// Kommt nur bei Werbe-Motiven vor, für die im Admin eine hochgeladen wurde.
class KeschAnimation {
  final String url;

  /// Dateigröße in Bytes (0 = unbekannt).
  final int bytes;

  /// Dauer eines Durchlaufs in Millisekunden (0 = unbekannt).
  final int ms;

  const KeschAnimation({required this.url, this.bytes = 0, this.ms = 0});

  static KeschAnimation? ausJson(Object? json) {
    final m = _map(json);
    final url = _str(m['url']);
    if (url == null) return null;
    return KeschAnimation(
      url: url,
      bytes: _int(m['bytes']),
      ms: _int(m['ms']),
    );
  }
}

/// Ein Bild in bis zu drei Auflösungen (@1x/@2x/@3x) plus 16-px-Platzhalter,
/// bei Werbe-Motiven optional mit [animation].
class KeschBild {
  final Map<int, String> urls;

  /// Winziges WebP als Base64 – wird gezeigt, bis das echte Bild da ist.
  final String? platzhalter;
  final String? alt;

  /// Sprache des Motivs; null = gilt für alle Sprachen.
  final String? sprache;

  /// Animierte Fassung; null = nur das Standbild.
  final KeschAnimation? animation;

  KeschBild({
    required this.urls,
    this.platzhalter,
    this.alt,
    this.sprache,
    this.animation,
  });

  static KeschBild? ausJson(Object? json) {
    final m = _map(json);
    final urls = <int, String>{};
    for (final n in const [1, 2, 3]) {
      final u = _str(m['${n}x']);
      if (u != null) urls[n] = u;
    }
    if (urls.isEmpty) return null;
    return KeschBild(
      urls: urls,
      platzhalter: _str(m['platzhalter']),
      alt: _str(m['alt']),
      sprache: _str(m['sprache']),
      animation: KeschAnimation.ausJson(m['animation']),
    );
  }

  /// Passende Datei zur Pixeldichte des Geräts. Fehlt die Stufe, nimmt sie
  /// die nächstgrößere, sonst die größte vorhandene.
  String urlFuer(double pixeldichte) {
    final gewuenscht = pixeldichte > 2.5 ? 3 : (pixeldichte > 1.5 ? 2 : 1);
    for (var n = gewuenscht; n <= 3; n++) {
      final u = urls[n];
      if (u != null) return u;
    }
    for (var n = gewuenscht - 1; n >= 1; n--) {
      final u = urls[n];
      if (u != null) return u;
    }
    return urls.values.first;
  }

  Uint8List? _platzhalterBytes;
  bool _platzhalterGeprueft = false;

  /// Dekodierter Platzhalter (einmal berechnet), null wenn keiner da ist.
  Uint8List? get platzhalterBytes {
    if (_platzhalterGeprueft) return _platzhalterBytes;
    _platzhalterGeprueft = true;
    final p = platzhalter;
    if (p == null) return null;
    try {
      _platzhalterBytes = base64Decode(p);
    } catch (_) {
      _platzhalterBytes = null;
    }
    return _platzhalterBytes;
  }
}

// ─── Platzierung ───

/// Ein fester Werbeplatz der App, z. B. `startseite_karte`.
class KeschPlatzierung {
  final String schluessel;

  /// banner | karte | vollbild | popup | liste | leiste
  /// (popup: `KeschNetzwerk.popupZeigen`, vollbild: `KeschNetzwerk.vollbildZeigen`)
  final String art;
  final String? format;
  final String? ersatzFormat;
  final Set<String> stufen;
  final int maxProTag;
  final int minAbstandMin;
  final int erstAbTag;
  final int maxEintraege;

  const KeschPlatzierung({
    required this.schluessel,
    required this.art,
    this.format,
    this.ersatzFormat,
    required this.stufen,
    this.maxProTag = 0,
    this.minAbstandMin = 0,
    this.erstAbTag = 0,
    this.maxEintraege = 1,
  });

  factory KeschPlatzierung.ausJson(String schluessel, Object? json) {
    final m = _map(json);
    return KeschPlatzierung(
      schluessel: schluessel,
      art: _str(m['art']) ?? 'karte',
      format: _str(m['format']),
      ersatzFormat: _str(m['ersatz_format']),
      stufen: _strListe(m['stufen']).toSet(),
      maxProTag: _int(m['max_pro_tag']),
      minAbstandMin: _int(m['min_abstand_min']),
      erstAbTag: _int(m['erst_ab_tag']),
      maxEintraege: _int(m['max_eintraege'], 1),
    );
  }

  bool gilt(KeschStufe stufe) => stufen.contains(stufe.name);
}

// ─── App aus dem Katalog ───

class KeschApp {
  final String schluessel;
  final String name;
  final String? kategorie;
  final Color? farbe;
  final String standardSprache;

  /// sprache → {untertitel, kurztext}
  final Map<String, Map<String, String?>> texte;
  final KeschBild? icon;
  final String? androidPaket;
  final String? iosAppId;
  final String? schema;
  final String? web;

  const KeschApp({
    required this.schluessel,
    required this.name,
    this.kategorie,
    this.farbe,
    this.standardSprache = 'de',
    this.texte = const {},
    this.icon,
    this.androidPaket,
    this.iosAppId,
    this.schema,
    this.web,
  });

  static KeschApp? ausJson(Object? json) {
    final m = _map(json);
    final schluessel = _str(m['schluessel']);
    if (schluessel == null) return null;
    final texte = <String, Map<String, String?>>{};
    _map(m['texte']).forEach((sprache, t) {
      final tm = _map(t);
      texte[sprache] = {
        'untertitel': _str(tm['untertitel']),
        'kurztext': _str(tm['kurztext']),
      };
    });
    return KeschApp(
      schluessel: schluessel,
      name: _str(m['name']) ?? schluessel,
      kategorie: _str(m['kategorie']),
      farbe: _farbe(m['farbe']),
      standardSprache: _str(m['standard_sprache']) ?? 'de',
      texte: texte,
      icon: KeschBild.ausJson(m['icon']),
      androidPaket: _str(_map(m['android'])['paket']),
      iosAppId: _str(_map(m['ios'])['app_id']),
      schema: _str(m['schema']),
      web: _str(m['web']),
    );
  }

  /// Untertitel bzw. Kurztext in der Sprache, sonst in der Standardsprache.
  String? text(String feld, String sprache) =>
      texte[sprache]?[feld] ?? texte[standardSprache]?[feld];
}

// ─── Kampagne ───

class KeschZiel {
  /// app | url | intern
  final String art;
  final String? app;
  final String? url;
  final String? aktion;

  const KeschZiel({required this.art, this.app, this.url, this.aktion});

  factory KeschZiel.ausJson(Object? json) {
    final m = _map(json);
    return KeschZiel(
      art: _str(m['art']) ?? 'app',
      app: _str(m['app']),
      url: _str(m['url']),
      aktion: _str(m['aktion']),
    );
  }
}

class KeschTexte {
  final String? titel;
  final String? kurztext;
  final String? langtext;
  final String? cta;
  final String? kleingedrucktes;

  const KeschTexte({
    this.titel,
    this.kurztext,
    this.langtext,
    this.cta,
    this.kleingedrucktes,
  });

  factory KeschTexte.ausJson(Object? json) {
    final m = _map(json);
    return KeschTexte(
      titel: _str(m['titel']),
      kurztext: _str(m['kurztext']),
      langtext: _str(m['langtext']),
      cta: _str(m['cta']),
      kleingedrucktes: _str(m['kleingedrucktes']),
    );
  }

  bool get leer => titel == null && kurztext == null;
}

class KeschVariante {
  final int id;
  final int gewicht;
  final Map<String, KeschTexte> texte;

  /// format → Motive (je Sprache eines, `sprache == null` = alle Sprachen)
  final Map<String, List<KeschBild>> motive;

  const KeschVariante({
    required this.id,
    this.gewicht = 1,
    this.texte = const {},
    this.motive = const {},
  });

  factory KeschVariante.ausJson(Object? json) {
    final m = _map(json);
    final texte = <String, KeschTexte>{};
    _map(m['texte']).forEach((sprache, t) {
      texte[sprache] = KeschTexte.ausJson(t);
    });
    final motive = <String, List<KeschBild>>{};
    _map(m['motive']).forEach((format, liste) {
      final bilder = [
        for (final b in _list(liste))
          if (KeschBild.ausJson(b) != null) KeschBild.ausJson(b)!,
      ];
      if (bilder.isNotEmpty) motive[format] = bilder;
    });
    return KeschVariante(
      id: _int(m['id']),
      gewicht: _int(m['gewicht'], 1),
      texte: texte,
      motive: motive,
    );
  }

  /// Motiv im Format: erst in der Gerätesprache, sonst das sprachneutrale.
  KeschBild? motiv(String format, String sprache) {
    final liste = motive[format];
    if (liste == null) return null;
    for (final b in liste) {
      if (b.sprache == sprache) return b;
    }
    for (final b in liste) {
      if (b.sprache == null) return b;
    }
    return null;
  }
}

class KeschKampagne {
  final int id;

  /// eigenwerbung | hinweis | anzeige – Schlüssel für den Kennzeichnungstext
  final String kennzeichnung;
  final KeschZiel ziel;
  final DateTime? start;
  final DateTime? ende;
  final int prioritaet;
  final int gewicht;
  final Set<String> plattformen;
  final Set<String> stufen;
  final Set<String> laender;
  final String standardSprache;

  /// ersatz (Standardsprache zeigen) | ausblenden
  final String andereSprachen;
  final List<String> platzierungen;
  final int grenzeProTag;
  final int grenzeGesamt;
  final int pauseNachKlickTage;
  final bool installierteAusblenden;
  final List<KeschVariante> varianten;

  const KeschKampagne({
    required this.id,
    required this.kennzeichnung,
    required this.ziel,
    this.start,
    this.ende,
    this.prioritaet = 0,
    this.gewicht = 1,
    this.plattformen = const {},
    this.stufen = const {},
    this.laender = const {},
    this.standardSprache = 'de',
    this.andereSprachen = 'ersatz',
    this.platzierungen = const [],
    this.grenzeProTag = 0,
    this.grenzeGesamt = 0,
    this.pauseNachKlickTage = 0,
    this.installierteAusblenden = true,
    this.varianten = const [],
  });

  static KeschKampagne? ausJson(Object? json) {
    final m = _map(json);
    final id = _int(m['id']);
    if (id <= 0) return null;
    final grenzen = _map(m['grenzen']);
    return KeschKampagne(
      id: id,
      kennzeichnung: _str(m['kennzeichnung']) ?? 'eigenwerbung',
      ziel: KeschZiel.ausJson(m['ziel']),
      start: _zeit(m['start']),
      ende: _zeit(m['ende']),
      prioritaet: _int(m['prioritaet']),
      gewicht: _int(m['gewicht'], 1),
      plattformen: _strListe(m['plattformen']).toSet(),
      stufen: _strListe(m['stufen']).toSet(),
      laender: {for (final l in _strListe(m['laender'])) l.toUpperCase()},
      standardSprache: _str(m['standard_sprache']) ?? 'de',
      andereSprachen: _str(m['andere_sprachen']) ?? 'ersatz',
      platzierungen: _strListe(m['platzierungen']),
      grenzeProTag: _int(grenzen['pro_tag']),
      grenzeGesamt: _int(grenzen['gesamt']),
      pauseNachKlickTage: _int(grenzen['pause_nach_klick_tage']),
      installierteAusblenden: grenzen.containsKey('installierte_ausblenden')
          ? _bool(grenzen['installierte_ausblenden'])
          : true,
      varianten: [
        for (final v in _list(m['varianten'])) KeschVariante.ausJson(v),
      ].where((v) => v.id > 0).toList(),
    );
  }
}

// ─── Feed ───

class KeschFeed {
  final int format;
  final String quelle;
  final int version;
  final DateTime? erzeugt;
  final String? api;
  final int cacheSekunden;
  final String? iosPt;

  /// sprache → schluessel → Text (Kennzeichnungen, Knöpfe, „Mehr Apps“)
  final Map<String, Map<String, String>> texte;
  final Map<String, KeschPlatzierung> platzierungen;
  final List<KeschApp> apps;
  final List<KeschKampagne> kampagnen;

  const KeschFeed({
    required this.format,
    required this.quelle,
    required this.version,
    this.erzeugt,
    this.api,
    this.cacheSekunden = 21600,
    this.iosPt,
    this.texte = const {},
    this.platzierungen = const {},
    this.apps = const [],
    this.kampagnen = const [],
  });

  /// Liest den Feed. Gibt null zurück, wenn es kein Feed im Format 1 ist.
  static KeschFeed? ausJson(Object? json) {
    final m = _map(json);
    final format = _int(m['format']);
    final quelle = _str(m['quelle']);
    if (format != 1 || quelle == null) return null;

    final texte = <String, Map<String, String>>{};
    _map(m['texte']).forEach((sprache, t) {
      final tm = <String, String>{};
      _map(t).forEach((k, v) {
        final s = _str(v);
        if (s != null) tm[k] = s;
      });
      texte[sprache] = tm;
    });

    final platzierungen = <String, KeschPlatzierung>{};
    _map(m['platzierungen']).forEach((k, v) {
      platzierungen[k] = KeschPlatzierung.ausJson(k, v);
    });

    return KeschFeed(
      format: format,
      quelle: quelle,
      version: _int(m['version']),
      erzeugt: _zeit(m['erzeugt']),
      api: _str(m['api']),
      cacheSekunden: _int(m['cache_sekunden'], 21600).clamp(60, 604800).toInt(),
      iosPt: _str(m['ios_pt']),
      texte: texte,
      platzierungen: platzierungen,
      apps: [
        for (final a in _list(m['apps']))
          if (KeschApp.ausJson(a) != null) KeschApp.ausJson(a)!,
      ],
      kampagnen: [
        for (final k in _list(m['kampagnen']))
          if (KeschKampagne.ausJson(k) != null) KeschKampagne.ausJson(k)!,
      ],
    );
  }

  KeschApp? app(String? schluessel) {
    if (schluessel == null) return null;
    for (final a in apps) {
      if (a.schluessel == schluessel) return a;
    }
    return null;
  }
}
