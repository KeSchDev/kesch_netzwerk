// Welche Kampagne kommt an welchen Platz?
//
// Der Server hat schon alles erledigt, was er wissen kann (Altersregel,
// Sperren, nur/nie-Regeln, Stufen-Schnitt). Hier prüft das Gerät den Rest:
// Zeitraum, Plattform, Stufe, Land, Sprache, Platz- und Gerätegrenzen,
// Klickpause, „Nicht mehr zeigen“, schon installierte Ziel-App.
//
// Reihenfolge: höchste Priorität zuerst, darin zufällig nach Gewicht.
// Variante zufällig nach Gewicht, je Gerät 7 Tage fest.

import 'dart:math';

import 'modelle.dart';
import 'speicher.dart';

/// Eine ausgewählte Kampagne für einen Platz – das, was ein Widget zeigt.
class KeschAuswahl {
  final KeschPlatzierung platz;
  final KeschKampagne kampagne;
  final KeschVariante variante;
  final KeschTexte texte;

  /// Sprache, in der [texte] vorliegen.
  final String textSprache;

  /// Motiv (null bei der Textleiste).
  final KeschBild? bild;

  /// Format von [bild] – Haupt- oder Ersatzformat.
  final String? bildFormat;

  /// Ziel-App bei `ziel.art == 'app'`.
  final KeschApp? zielApp;

  KeschAuswahl({
    required this.platz,
    required this.kampagne,
    required this.variante,
    required this.texte,
    required this.textSprache,
    this.bild,
    this.bildFormat,
    this.zielApp,
  });

  /// Schon als Ausspielung gezählt (höchstens einmal je Bildschirmaufruf).
  bool gezaehlt = false;

  /// Lichtstreifen schon gezeigt (einmal je Auswahl).
  bool glanzGezeigt = false;
}

/// Ein Eintrag der Liste „Mehr Apps“: eine App, optional mit Kampagne.
class KeschListenEintrag {
  final KeschApp app;

  /// Kampagne für diese App an diesem Platz (Texte, Kennzeichnung), sonst
  /// ein reiner Katalog-Eintrag.
  final KeschAuswahl? auswahl;

  const KeschListenEintrag({required this.app, this.auswahl});
}

class Auswaehler {
  final KeschFeed feed;
  final GeraeteSpeicher speicher;
  final KeschStufe stufe;
  final String os;
  final Set<String> laender;
  final DateTime jetzt;
  final Map<String, bool> installiert;

  /// Testmodus: Häufigkeitsgrenzen und Klickpause gelten nicht.
  final bool grenzenAus;
  final Random zufall;

  Auswaehler({
    required this.feed,
    required this.speicher,
    required this.stufe,
    required this.os,
    required this.laender,
    required this.jetzt,
    required this.installiert,
    this.grenzenAus = false,
    Random? zufall,
  }) : zufall = zufall ?? Random();

  /// Eine Kampagne für [platzSchluessel] oder null.
  KeschAuswahl? eine(String platzSchluessel, String sprache) {
    final platz = feed.platzierungen[platzSchluessel];
    if (platz == null || !platz.gilt(stufe)) return null;
    if (!_platzFrei(platz)) return null;

    final kandidaten = <KeschAuswahl>[];
    for (final k in feed.kampagnen) {
      if (!k.platzierungen.contains(platz.schluessel)) continue;
      final a = _bauen(k, platz, sprache);
      if (a != null) kandidaten.add(a);
    }
    return _ziehen(kandidaten);
  }

  /// Einträge für eine Liste („Mehr Apps“): Kampagnen zuerst (nach
  /// Priorität, höchstens `max_eintraege`), danach die übrigen Apps des
  /// Katalogs in Feed-Reihenfolge.
  List<KeschListenEintrag> liste(String platzSchluessel, String sprache) {
    final platz = feed.platzierungen[platzSchluessel];
    if (platz == null || !platz.gilt(stufe)) return const [];

    final apps = [
      for (final a in feed.apps)
        if (a.schluessel != feed.quelle) a,
    ];

    final kampagnen = <KeschAuswahl>[];
    for (final k in feed.kampagnen) {
      if (!k.platzierungen.contains(platz.schluessel)) continue;
      if (k.ziel.art != 'app') continue;
      final a = _bauen(k, platz, sprache);
      if (a != null) kampagnen.add(a);
    }
    // Je App nur die stärkste Kampagne; Reihenfolge Priorität, dann zufällig
    // nach Gewicht.
    final geordnet = <KeschAuswahl>[];
    final rest = List<KeschAuswahl>.of(kampagnen);
    while (rest.isNotEmpty) {
      final a = _ziehen(rest)!;
      rest.remove(a);
      if (geordnet.any((g) => g.zielApp?.schluessel == a.zielApp?.schluessel)) {
        continue;
      }
      geordnet.add(a);
      if (platz.maxEintraege > 0 && geordnet.length >= platz.maxEintraege) break;
    }

    final eintraege = <KeschListenEintrag>[];
    final vergeben = <String>{};
    for (final a in geordnet) {
      final app = a.zielApp;
      if (app == null || !apps.any((x) => x.schluessel == app.schluessel)) continue;
      eintraege.add(KeschListenEintrag(app: app, auswahl: a));
      vergeben.add(app.schluessel);
    }
    for (final app in apps) {
      if (vergeben.contains(app.schluessel)) continue;
      if (_linkFehlt(app)) continue;
      eintraege.add(KeschListenEintrag(app: app));
    }
    return eintraege;
  }

  // ─── Regeln ───

  bool _platzFrei(KeschPlatzierung p) {
    if (grenzenAus) return true;
    if (p.erstAbTag > 0 && speicher.tageSeitErstemStart(jetzt) < p.erstAbTag) {
      return false;
    }
    if (p.maxProTag > 0 && speicher.platzHeute(p.schluessel, jetzt) >= p.maxProTag) {
      return false;
    }
    if (p.minAbstandMin > 0) {
      final letzte = speicher.platzLetzte(p.schluessel);
      if (letzte != null &&
          jetzt.difference(letzte) < Duration(minutes: p.minAbstandMin)) {
        return false;
      }
    }
    return true;
  }

  bool _kampagneErlaubt(KeschKampagne k) {
    final start = k.start;
    final ende = k.ende;
    if (start != null && jetzt.isBefore(start)) return false;
    if (ende != null && !jetzt.isBefore(ende)) return false;
    if (k.plattformen.isNotEmpty && !k.plattformen.contains(os)) return false;
    if (k.stufen.isNotEmpty && !k.stufen.contains(stufe.name)) return false;
    if (k.laender.isNotEmpty && !k.laender.any(laender.contains)) return false;
    if (speicher.ausgeblendet(k.id)) return false;

    if (!grenzenAus) {
      if (k.grenzeProTag > 0 && speicher.kampagneHeute(k.id, jetzt) >= k.grenzeProTag) {
        return false;
      }
      if (k.grenzeGesamt > 0 && speicher.kampagneGesamt(k.id) >= k.grenzeGesamt) {
        return false;
      }
      if (k.pauseNachKlickTage > 0) {
        final klick = speicher.kampagneLetzterKlick(k.id);
        if (klick != null &&
            jetzt.difference(klick) < Duration(days: k.pauseNachKlickTage)) {
          return false;
        }
      }
    }

    if (k.ziel.art == 'app') {
      final app = feed.app(k.ziel.app);
      if (app == null || _linkFehlt(app)) return false;
      if (k.installierteAusblenden && installiert[app.schluessel] == true) {
        return false;
      }
    } else if (k.ziel.art == 'url') {
      if (k.ziel.url == null) return false;
    } else if (k.ziel.art != 'intern') {
      return false;
    }
    return true;
  }

  /// Ohne Store-Eintrag für diese Plattform und ohne Website gibt es kein Ziel.
  bool _linkFehlt(KeschApp app) {
    if (os == 'android' && app.androidPaket != null) return false;
    if (os == 'ios' && app.iosAppId != null) return false;
    return app.web == null;
  }

  KeschAuswahl? _bauen(KeschKampagne k, KeschPlatzierung platz, String sprache) {
    if (!_kampagneErlaubt(k)) return null;
    final v = _variante(k);
    if (v == null) return null;

    // Texte: Gerätesprache, sonst (bei „ersatz“) die Standardsprache.
    var textSprache = sprache;
    var texte = v.texte[sprache];
    if (texte == null || texte.leer) {
      if (k.andereSprachen != 'ersatz') return null;
      textSprache = k.standardSprache;
      texte = v.texte[textSprache];
    }
    if (texte == null || texte.leer) return null;

    final zielApp = k.ziel.art == 'app' ? feed.app(k.ziel.app) : null;

    // Bild: Liste nutzt das Icon der Ziel-App, die Leiste hat keins.
    KeschBild? bild;
    String? bildFormat;
    if (platz.art == 'liste') {
      bild = zielApp?.icon;
      bildFormat = 'icon';
    } else if (platz.art != 'leiste') {
      for (final format in [platz.format, platz.ersatzFormat]) {
        if (format == null) continue;
        bild = v.motiv(format, sprache);
        if (bild != null) {
          bildFormat = format;
          break;
        }
      }
      if (bild == null) return null;
    }

    return KeschAuswahl(
      platz: platz,
      kampagne: k,
      variante: v,
      texte: texte,
      textSprache: textSprache,
      bild: bild,
      bildFormat: bildFormat,
      zielApp: zielApp,
    );
  }

  KeschVariante? _variante(KeschKampagne k) {
    if (k.varianten.isEmpty) return null;
    final gemerkt = speicher.variante(k.id, jetzt);
    if (gemerkt != null) {
      for (final v in k.varianten) {
        if (v.id == gemerkt) return v;
      }
    }
    final summe = k.varianten.fold<int>(0, (s, v) => s + max(0, v.gewicht));
    KeschVariante gewaehlt = k.varianten.first;
    if (summe > 0) {
      var r = zufall.nextInt(summe);
      for (final v in k.varianten) {
        r -= max(0, v.gewicht);
        if (r < 0) {
          gewaehlt = v;
          break;
        }
      }
    }
    speicher.varianteMerken(k.id, gewaehlt.id, jetzt);
    return gewaehlt;
  }

  /// Höchste Priorität, darin zufällig nach Gewicht.
  KeschAuswahl? _ziehen(List<KeschAuswahl> kandidaten) {
    if (kandidaten.isEmpty) return null;
    final hoechste = kandidaten.map((a) => a.kampagne.prioritaet).reduce(max);
    final oben = [
      for (final a in kandidaten)
        if (a.kampagne.prioritaet == hoechste) a,
    ];
    final summe = oben.fold<int>(0, (s, a) => s + max(1, a.kampagne.gewicht));
    var r = zufall.nextInt(summe);
    for (final a in oben) {
      r -= max(1, a.kampagne.gewicht);
      if (r < 0) return a;
    }
    return oben.last;
  }
}
