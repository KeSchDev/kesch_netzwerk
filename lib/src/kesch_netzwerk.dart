// Zentrale des Pakets: Feed laden und zwischenspeichern, Auswahl je Platz,
// Klicks ausführen, Ereignisse zählen und senden.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'auswahl.dart';
import 'links.dart';
import 'modelle.dart';
import 'speicher.dart';
import 'theme.dart';
import 'widgets/popup.dart';
import 'widgets/vollbild.dart';
import 'zaehler.dart';

/// Wird bei Kampagnen mit Ziel `intern` aufgerufen, z. B. `premium`.
typedef KeschInternAktion = Future<void> Function(
    BuildContext context, String aktion);

class KeschNetzwerk extends ChangeNotifier with WidgetsBindingObserver {
  KeschNetzwerk._();

  static final KeschNetzwerk instance = KeschNetzwerk._();

  static const String standardBasisUrl = 'https://netz.kesch.pro';

  /// Älter darf ein zwischengespeicherter Feed nicht sein.
  static const Duration _feedMaxAlter = Duration(days: 7);

  /// Nach so langer Zeit im Hintergrund gilt der nächste Start als neuer
  /// Bildschirmaufruf: Plätze werden neu gewählt.
  static const Duration _sitzungPause = Duration(minutes: 10);

  // ─── Einstellungen aus starten() ───
  String _app = '';
  String _basis = standardBasisUrl;
  String? _appVersion;
  KeschStufe Function() _stufe = _standardStufe;
  Listenable? _stufeGeaendert;
  KeschInternAktion? _onIntern;
  KeschThemes? _themes;
  String? _absender;
  bool _testModus = false;

  static KeschStufe _standardStufe() => KeschStufe.standard;

  // ─── Zustand ───
  bool _gestartet = false;
  SharedPreferences? _prefs;
  final GeraeteSpeicher _speicher = GeraeteSpeicher();
  final Zaehler _zaehler = Zaehler();
  KeschFeed? _feed;
  String? _etag;
  DateTime? _geladen;
  Duration _uhrVersatz = Duration.zero;
  bool _laedtGerade = false;
  final Map<String, bool> _installiert = {};
  DateTime? _hintergrundSeit;

  /// Auswahl je Platz und Sprache für die laufende Sitzung. Ein Widget, das
  /// beim Scrollen neu gebaut wird, zeigt so dieselbe Kampagne und zählt sie
  /// nicht noch einmal. Auch „nichts“ (null) wird gemerkt.
  final Map<String, KeschAuswahl?> _sitzung = {};

  // ─── Öffentliche Werte ───

  /// Aktueller Feed (null bis zum ersten erfolgreichen Laden).
  KeschFeed? get feed => _feed;

  /// App-Schlüssel dieser App, z. B. `lostplace`.
  String get app => _app;

  bool get testModus => _testModus;

  /// Name, der im Absender-Streifen steht, z. B. `LostPlace.Club`.
  String? get absender => _absender;

  KeschStufe get stufe => _stufe();

  /// Aussehen passend zu hell/dunkel des aktuellen Themes.
  KeschTheme theme(BuildContext context) {
    final t = Theme.of(context);
    return _themes?.fuer(t.brightness) ?? KeschTheme.ausTheme(t);
  }

  /// Korrigierte Uhrzeit (Abweichung zur Serveruhr ausgeglichen).
  DateTime get jetzt => DateTime.now().add(_uhrVersatz);

  String get _api {
    final a = _feed?.api;
    if (a != null && a.startsWith('https://')) return a;
    return '$_basis/api/v1';
  }

  /// Einmal beim App-Start aufrufen, gern ohne `await`.
  ///
  /// [app]: Schlüssel aus dem Admin (`lostplace`, `spielplatzradar`, …).
  /// [stufe]: liefert die aktuelle Stufe des Nutzers (Standard, Basic,
  /// Premium); [stufeGeaendert] feuert, wenn sie sich ändern kann.
  /// [absender]: Name der App im Streifen über der Karte, damit klar ist,
  /// dass die Empfehlung von der App kommt (nicht von einem Werbenetz).
  /// [testModus] (Standard: Debug-Build): Häufigkeitsgrenzen aus, Ereignisse
  /// werden nur in die Konsole geschrieben statt gesendet.
  static Future<void> starten({
    required String app,
    KeschStufe Function()? stufe,
    Listenable? stufeGeaendert,
    KeschThemes? theme,
    String? absender,
    KeschInternAktion? onIntern,
    String? appVersion,
    String basisUrl = standardBasisUrl,
    bool? testModus,
  }) {
    final n = instance;
    n._app = app;
    n._basis = basisUrl.endsWith('/')
        ? basisUrl.substring(0, basisUrl.length - 1)
        : basisUrl;
    n._appVersion = appVersion;
    n._stufe = stufe ?? _standardStufe;
    n._themes = theme;
    n._absender = absender;
    n._onIntern = onIntern;
    n._testModus = testModus ?? kDebugMode;

    n._stufeGeaendert?.removeListener(n._beiStufenwechsel);
    n._stufeGeaendert = stufeGeaendert;
    stufeGeaendert?.addListener(n._beiStufenwechsel);

    return n._starten();
  }

  Future<void> _starten() async {
    if (!_gestartet) {
      _gestartet = true;
      WidgetsBinding.instance.addObserver(this);
    }
    try {
      final prefs = _prefs ??= await SharedPreferences.getInstance();
      await _speicher.laden(prefs);
      _zaehler.laden(prefs);
      _gespeichertenFeedLesen(prefs);
    } catch (e) {
      debugPrint('[KeschNetzwerk] Speicher nicht lesbar: $e');
    }
    if (_feed != null) {
      await _installiertPruefen();
      notifyListeners();
    }
    await aktualisieren();
    unawaited(senden());
  }

  /// Statt der Stufe ändert sich die Lage: Plätze neu wählen.
  void _beiStufenwechsel() {
    _sitzung.clear();
    notifyListeners();
  }

  // ─── Feed ───

  String get _feedSchluessel => 'kesch_netz_feed_$_app';

  void _gespeichertenFeedLesen(SharedPreferences prefs) {
    final roh = prefs.getString(_feedSchluessel);
    if (roh == null) return;
    try {
      final m = jsonDecode(roh) as Map<String, dynamic>;
      final geladen = DateTime.fromMillisecondsSinceEpoch(m['geladen'] as int);
      if (DateTime.now().difference(geladen) > _feedMaxAlter) return;
      final feed = KeschFeed.ausJson(m['feed']);
      if (feed == null || feed.quelle != _app) return;
      _feed = feed;
      _etag = m['etag'] as String?;
      _geladen = geladen;
      _uhrVersatz = Duration(milliseconds: (m['versatz'] as num?)?.toInt() ?? 0);
    } catch (_) {
      // Kaputt: beim nächsten Laden neu holen.
    }
  }

  bool get _feedFrisch {
    final g = _geladen;
    final f = _feed;
    if (g == null || f == null) return false;
    return DateTime.now().difference(g) < Duration(seconds: f.cacheSekunden);
  }

  /// Holt den Feed neu, wenn der gespeicherte abgelaufen ist (oder immer
  /// bei [erzwingen]). Fragt mit ETag – unverändert kostet das fast nichts.
  Future<void> aktualisieren({bool erzwingen = false}) async {
    if (_app.isEmpty || _laedtGerade) return;
    if (!erzwingen && _feedFrisch) return;
    _laedtGerade = true;
    try {
      final kopf = <String, String>{'Accept': 'application/json'};
      final etag = _etag;
      if (etag != null && _feed != null) kopf['If-None-Match'] = etag;
      final antwort = await http
          .get(Uri.parse('$_basis/feed/v1/$_app.json'), headers: kopf)
          .timeout(const Duration(seconds: 12));

      _uhrAbgleichen(antwort.headers['date']);

      if (antwort.statusCode == 304) {
        _geladen = DateTime.now();
        _feedSpeichern(null);
        return;
      }
      if (antwort.statusCode != 200) {
        debugPrint('[KeschNetzwerk] Feed: HTTP ${antwort.statusCode}');
        return;
      }
      final json = jsonDecode(utf8.decode(antwort.bodyBytes));
      final feed = KeschFeed.ausJson(json);
      if (feed == null || feed.quelle != _app) {
        debugPrint('[KeschNetzwerk] Feed unbrauchbar');
        return;
      }
      final neueVersion = _feed?.version != feed.version;
      _feed = feed;
      _etag = antwort.headers['etag'];
      _geladen = DateTime.now();
      _feedSpeichern(json);
      if (neueVersion) {
        _sitzung.clear();
        await _installiertPruefen();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[KeschNetzwerk] Feed nicht geladen: $e');
    } finally {
      _laedtGerade = false;
    }
  }

  /// [json] null = nur Zeitstempel/ETag aktualisieren.
  void _feedSpeichern(Object? json) {
    final prefs = _prefs;
    if (prefs == null || _geladen == null) return;
    Object? feedJson = json;
    if (feedJson == null) {
      final roh = prefs.getString(_feedSchluessel);
      if (roh == null) return;
      try {
        feedJson = (jsonDecode(roh) as Map<String, dynamic>)['feed'];
      } catch (_) {
        return;
      }
    }
    prefs.setString(
      _feedSchluessel,
      jsonEncode({
        'geladen': _geladen!.millisecondsSinceEpoch,
        'etag': _etag,
        'versatz': _uhrVersatz.inMilliseconds,
        'feed': feedJson,
      }),
    );
  }

  /// Weicht die Geräteuhr mehr als 2 Minuten von der Serveruhr ab, wird
  /// für Zeiträume und Tage die Serverzeit genommen.
  void _uhrAbgleichen(String? datum) {
    if (datum == null) return;
    try {
      final server = HttpDateLesen.parse(datum);
      final versatz = server.difference(DateTime.now());
      _uhrVersatz =
          versatz.abs() > const Duration(minutes: 2) ? versatz : Duration.zero;
    } catch (_) {}
  }

  Future<void> _installiertPruefen() async {
    final feed = _feed;
    if (feed == null) return;
    for (final a in feed.apps) {
      _installiert[a.schluessel] = await Links.installiert(a);
    }
  }

  // ─── Auswahl ───

  Set<String> get _laender {
    final l = <String>{};
    for (final loc in WidgetsBinding.instance.platformDispatcher.locales) {
      final c = loc.countryCode;
      if (c != null && c.isNotEmpty) l.add(c.toUpperCase());
    }
    return l;
  }

  Auswaehler? _auswaehler() {
    final feed = _feed;
    if (feed == null) return null;
    return Auswaehler(
      feed: feed,
      speicher: _speicher,
      stufe: _stufe(),
      os: Links.os,
      laender: _laender,
      jetzt: jetzt,
      installiert: _installiert,
      grenzenAus: _testModus,
    );
  }

  /// Kampagne für einen Platz in dieser Sitzung (stabil beim Neuaufbau).
  KeschAuswahl? auswahl(String platz, String sprache) {
    final schluessel = '$platz|$sprache';
    if (_sitzung.containsKey(schluessel)) return _sitzung[schluessel];
    final a = _auswaehler()?.eine(platz, sprache);
    // Ohne Feed nichts merken – sonst bliebe der Platz bis zum nächsten
    // Sitzungswechsel leer, obwohl der Feed gleich kommt.
    if (_feed != null) _sitzung[schluessel] = a;
    return a;
  }

  /// Einträge für eine Liste wie „Mehr Apps“ (jedes Mal frisch).
  List<KeschListenEintrag> liste(String platz, String sprache) =>
      _auswaehler()?.liste(platz, sprache) ?? const [];

  /// Hat der Platz gerade etwas zu zeigen? Für Listen (z. B. den Eintrag
  /// „Mehr Apps“ in den Einstellungen nur zeigen, wenn es Apps gibt).
  bool hatEintraege(String platz, String sprache) =>
      liste(platz, sprache).isNotEmpty;

  /// Text aus dem Feed (Kennzeichnung, Knöpfe, „Mehr Apps“).
  String text(String schluessel, String sprache) {
    final t = _feed?.texte;
    return t?[sprache]?[schluessel] ??
        t?['en']?[schluessel] ??
        t?['de']?[schluessel] ??
        _ersatzTexte[schluessel] ??
        schluessel;
  }

  static const Map<String, String> _ersatzTexte = {
    'eigenwerbung': 'Eigenwerbung',
    'hinweis': 'Hinweis',
    'anzeige': 'Anzeige',
    'mehr_apps': 'Mehr Apps vom Entwickler',
    'oeffnen': 'Öffnen',
    'laden': 'Laden',
    'nicht_mehr': 'Nicht mehr zeigen',
    'schliessen': 'Schließen',
  };

  bool istInstalliert(String app) => _installiert[app] == true;

  /// Zeigt ein Vollbild für [platz], wenn eines bereitsteht. Gibt zurück,
  /// ob etwas gezeigt wurde. Nur an natürlichen Übergängen aufrufen (z. B.
  /// nach einem Level), nie direkt beim App-Start.
  Future<bool> vollbildZeigen(BuildContext context, String platz) async {
    final sprache = Localizations.localeOf(context).languageCode;
    final a = _auswaehler()?.eine(platz, sprache);
    if (a == null || !context.mounted) return false;
    await zeigeVollbild(context, a);
    return true;
  }

  /// Zeigt ein Popup für [platz] (Art `popup` im Admin), wenn eines
  /// bereitsteht: Karte mittig über der App mit Motiv, Titel, Langtext und
  /// Knopf. Gibt zurück, ob etwas gezeigt wurde; das `Future` endet, wenn das
  /// Popup zu ist. Wie das Vollbild nur an natürlichen Übergängen aufrufen
  /// (z. B. nach dem Speichern, beim Zurückkehren auf die Startseite), nie
  /// direkt beim App-Start. Häufigkeit und Abstand regelt der Admin am Platz.
  Future<bool> popupZeigen(BuildContext context, String platz) async {
    final sprache = Localizations.localeOf(context).languageCode;
    final a = _auswaehler()?.eine(platz, sprache);
    if (a == null || !context.mounted) return false;
    if (a.platz.art != 'popup') {
      debugPrint('[KeschNetzwerk] popupZeigen: Platz „$platz“ hat im Admin die Art „${a.platz.art}“, nicht „popup“.');
    }
    await zeigePopup(context, a);
    return true;
  }

  // ─── Ereignisse ───

  /// Ausspielung zählen (≥ 50 % sichtbar für 1 s, einmal je Auswahl).
  void ausspielungZaehlen(KeschAuswahl a) {
    if (a.gezaehlt) return;
    a.gezaehlt = true;
    final t = jetzt;
    _speicher.ausspielung(a.platz.schluessel, a.kampagne.id, t);
    _zeile('ausspielung', a.platz.schluessel,
        kampagne: a.kampagne.id, variante: a.variante.id, ziel: a.zielApp?.schluessel);
    _vielleichtSenden();
  }

  /// Katalog-Eintrag ohne Kampagne sichtbar (Liste „Mehr Apps“).
  void katalogAusspielungZaehlen(String platz, KeschApp app) {
    _speicher.ausspielung(platz, 0, jetzt);
    _zeile('ausspielung', platz, kampagne: 0, ziel: app.schluessel);
    _vielleichtSenden();
  }

  /// Leiste, Vollbild oder Popup geschlossen. Der Platz bleibt in dieser Sitzung leer.
  void schliessen(KeschAuswahl a) {
    _zeile('schliessen', a.platz.schluessel,
        kampagne: a.kampagne.id, variante: a.variante.id, ziel: a.zielApp?.schluessel);
    _leeren(a.platz.schluessel);
    notifyListeners();
  }

  /// „Nicht mehr zeigen“: Kampagne auf diesem Gerät dauerhaft aus.
  void ausblenden(KeschAuswahl a) {
    _speicher.ausblenden(a.kampagne.id);
    _zeile('ausblenden', a.platz.schluessel,
        kampagne: a.kampagne.id, variante: a.variante.id, ziel: a.zielApp?.schluessel);
    _leeren(a.platz.schluessel);
    notifyListeners();
    unawaited(senden());
  }

  void _leeren(String platz) {
    for (final k in _sitzung.keys.toList()) {
      if (k.startsWith('$platz|')) _sitzung[k] = null;
    }
  }

  /// Klick auf eine Kampagne: Ziel öffnen und zählen.
  Future<void> klick(BuildContext context, KeschAuswahl a) async {
    final ziel = a.kampagne.ziel;
    String aktion;
    if (ziel.art == 'app') {
      final app = a.zielApp;
      if (app == null) return;
      aktion = await _appOeffnen(app, a.platz.schluessel, a.kampagne.id, a.variante.id);
    } else if (ziel.art == 'url') {
      final uri = Uri.tryParse(ziel.url ?? '');
      if (uri == null) return;
      await Links.oeffnen(uri);
      aktion = 'url';
    } else {
      aktion = 'intern';
      final cb = _onIntern;
      if (cb != null && context.mounted) {
        await cb(context, ziel.aktion ?? '');
      }
    }
    _speicher.klick(a.kampagne.id, jetzt);
    _zeile('klick', a.platz.schluessel,
        kampagne: a.kampagne.id,
        variante: a.variante.id,
        ziel: a.zielApp?.schluessel,
        aktion: aktion,
        mitZeit: true);
    unawaited(senden());
  }

  /// Klick auf einen Katalog-Eintrag ohne Kampagne.
  Future<void> katalogKlick(String platz, KeschApp app) async {
    final aktion = await _appOeffnen(app, platz, 0, 0);
    _zeile('klick', platz,
        kampagne: 0, ziel: app.schluessel, aktion: aktion, mitZeit: true);
    unawaited(senden());
  }

  /// Installiert → App öffnen, sonst Store. Gibt die Aktion fürs Zählen zurück.
  Future<String> _appOeffnen(KeschApp app, String platz, int kampagne, int variante) async {
    if (_installiert[app.schluessel] == true && await Links.appOeffnen(app)) {
      return 'app_geoeffnet';
    }
    final uri = Links.store(app,
        quelle: _app,
        platz: platz,
        kampagne: kampagne,
        variante: variante,
        iosPt: _feed?.iosPt);
    if (uri != null) await Links.oeffnen(uri);
    return 'store';
  }

  void _zeile(
    String art,
    String platz, {
    required int kampagne,
    int variante = 0,
    String? ziel,
    String? aktion,
    bool mitZeit = false,
  }) {
    final t = jetzt;
    _zaehler.hinzufuegen(
      tag: GeraeteSpeicher.tag(t),
      art: art,
      platz: platz,
      kampagne: kampagne,
      variante: variante,
      ziel: ziel,
      aktion: aktion,
      zeit: mitZeit ? _isoMitVersatz(t) : null,
    );
  }

  static String _isoMitVersatz(DateTime t) {
    final o = t.timeZoneOffset;
    final vz = o.isNegative ? '-' : '+';
    final h = o.inHours.abs().toString().padLeft(2, '0');
    final m = (o.inMinutes.abs() % 60).toString().padLeft(2, '0');
    final ohne = t.toIso8601String().split('.').first;
    return '$ohne$vz$h:$m';
  }

  void _vielleichtSenden() {
    final l = _zaehler.letztesSenden;
    if (l == null || DateTime.now().difference(l) > const Duration(hours: 1)) {
      unawaited(senden());
    }
  }

  /// Wartende Ereignisse jetzt senden.
  Future<void> senden() async {
    if (_app.isEmpty) return;
    final sprache = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    final laender = _laender;
    await _zaehler.senden(
      api: _api,
      heute: GeraeteSpeicher.tag(jetzt),
      nurAnzeigen: _testModus,
      kopf: {
        'quelle': _app,
        'os': Links.os,
        'land': laender.isEmpty ? null : laender.first,
        'sprache': sprache,
        'app_version': _appVersion,
      },
    );
  }

  // ─── Lebenszyklus ───

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _hintergrundSeit ??= DateTime.now();
      unawaited(senden());
    } else if (state == AppLifecycleState.resumed) {
      final seit = _hintergrundSeit;
      _hintergrundSeit = null;
      if (seit != null && DateTime.now().difference(seit) > _sitzungPause) {
        _sitzung.clear();
        notifyListeners();
      }
      unawaited(aktualisieren());
    }
  }

  /// Nur zum Testen: Gerätezähler, Ausblendungen und Sitzung zurücksetzen.
  void testZuruecksetzen() {
    _speicher.zuruecksetzen();
    _sitzung.clear();
    notifyListeners();
  }
}

/// Liest das HTTP-Datum (RFC 1123), z. B. `Sun, 13 Dec 2026 20:11:47 GMT`.
class HttpDateLesen {
  static const _monate = {
    'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4, 'May': 5, 'Jun': 6,
    'Jul': 7, 'Aug': 8, 'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12,
  };

  static DateTime parse(String s) {
    final teile = s.trim().split(RegExp(r'\s+'));
    // [Sun,, 13, Dec, 2026, 20:11:47, GMT]
    if (teile.length < 5) throw const FormatException('HTTP-Datum');
    final tag = int.parse(teile[1]);
    final monat = _monate[teile[2]] ?? (throw const FormatException('Monat'));
    final jahr = int.parse(teile[3]);
    final zeit = teile[4].split(':').map(int.parse).toList();
    return DateTime.utc(jahr, monat, tag, zeit[0], zeit[1], zeit[2]);
  }
}
