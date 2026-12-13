// Gerätezustand für die Häufigkeitsregeln. Liegt als ein JSON-Wert in den
// SharedPreferences, enthält nur Zähler und Zeitpunkte – keine Nutzerdaten.

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class GeraeteSpeicher {
  static const _schluessel = 'kesch_netz_zustand';

  SharedPreferences? _prefs;

  /// Erster Start des Pakets auf diesem Gerät (für `erst_ab_tag`).
  DateTime _ersterStart = DateTime.now();

  /// platz → Zeitpunkte der Ausspielungen (nur die letzten 2 Tage)
  final Map<String, List<int>> _platz = {};

  /// kampagne → {tag, heute, gesamt, klick}
  final Map<int, Map<String, dynamic>> _kampagne = {};

  /// Kampagnen mit „Nicht mehr zeigen“
  final Set<int> _aus = {};

  /// kampagne → {id, seit}: gewählte Variante, 7 Tage fest
  final Map<int, Map<String, int>> _variante = {};

  Future<void> laden(SharedPreferences prefs) async {
    _prefs = prefs;
    final roh = prefs.getString(_schluessel);
    if (roh == null) {
      _ersterStart = DateTime.now();
      _speichern();
      return;
    }
    try {
      final m = jsonDecode(roh) as Map<String, dynamic>;
      final erster = m['erster_start'];
      if (erster is int) {
        _ersterStart = DateTime.fromMillisecondsSinceEpoch(erster);
      }
      (m['platz'] as Map?)?.forEach((k, v) {
        _platz[k.toString()] = [for (final t in (v as List)) if (t is int) t];
      });
      (m['kampagne'] as Map?)?.forEach((k, v) {
        final id = int.tryParse(k.toString());
        if (id != null && v is Map) {
          _kampagne[id] = v.map((a, b) => MapEntry(a.toString(), b));
        }
      });
      for (final id in (m['aus'] as List? ?? const [])) {
        if (id is int) _aus.add(id);
      }
      (m['variante'] as Map?)?.forEach((k, v) {
        final id = int.tryParse(k.toString());
        if (id != null && v is Map && v['id'] is int && v['seit'] is int) {
          _variante[id] = {'id': v['id'] as int, 'seit': v['seit'] as int};
        }
      });
    } catch (_) {
      // Kaputter Zustand: neu anfangen, erster Start bleibt „jetzt“.
    }
    _aufraeumen();
  }

  void _aufraeumen() {
    final grenze =
        DateTime.now().subtract(const Duration(days: 2)).millisecondsSinceEpoch;
    for (final liste in _platz.values) {
      liste.removeWhere((t) => t < grenze);
    }
    _platz.removeWhere((_, l) => l.isEmpty);
    final varianteGrenze =
        DateTime.now().subtract(const Duration(days: 30)).millisecondsSinceEpoch;
    _variante.removeWhere((_, v) => (v['seit'] ?? 0) < varianteGrenze);
  }

  void _speichern() {
    final prefs = _prefs;
    if (prefs == null) return;
    final daten = {
      'erster_start': _ersterStart.millisecondsSinceEpoch,
      'platz': _platz,
      'kampagne': {for (final e in _kampagne.entries) '${e.key}': e.value},
      'aus': _aus.toList(),
      'variante': {for (final e in _variante.entries) '${e.key}': e.value},
    };
    prefs.setString(_schluessel, jsonEncode(daten));
  }

  static String tag(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-'
      '${t.month.toString().padLeft(2, '0')}-'
      '${t.day.toString().padLeft(2, '0')}';

  // ─── Abfragen ───

  /// Volle Tage seit dem ersten Start (Tag des ersten Starts = 0).
  int tageSeitErstemStart(DateTime jetzt) {
    final a = DateTime(_ersterStart.year, _ersterStart.month, _ersterStart.day);
    final b = DateTime(jetzt.year, jetzt.month, jetzt.day);
    // round: Zwischen zwei Mitternächten liegen bei Zeitumstellung 23 oder 25 h.
    return (b.difference(a).inHours / 24).round();
  }

  int platzHeute(String platz, DateTime jetzt) {
    final heute = tag(jetzt);
    return (_platz[platz] ?? const [])
        .where((t) => tag(DateTime.fromMillisecondsSinceEpoch(t)) == heute)
        .length;
  }

  DateTime? platzLetzte(String platz) {
    final l = _platz[platz];
    if (l == null || l.isEmpty) return null;
    return DateTime.fromMillisecondsSinceEpoch(l.last);
  }

  int kampagneHeute(int id, DateTime jetzt) {
    final k = _kampagne[id];
    if (k == null || k['tag'] != tag(jetzt)) return 0;
    return (k['heute'] as num?)?.toInt() ?? 0;
  }

  int kampagneGesamt(int id) => (_kampagne[id]?['gesamt'] as num?)?.toInt() ?? 0;

  DateTime? kampagneLetzterKlick(int id) {
    final t = _kampagne[id]?['klick'];
    return t is int ? DateTime.fromMillisecondsSinceEpoch(t) : null;
  }

  bool ausgeblendet(int id) => _aus.contains(id);

  /// Gemerkte Variante, wenn sie jünger als 7 Tage ist.
  int? variante(int kampagne, DateTime jetzt) {
    final v = _variante[kampagne];
    if (v == null) return null;
    final seit = DateTime.fromMillisecondsSinceEpoch(v['seit'] ?? 0);
    if (jetzt.difference(seit) > const Duration(days: 7)) return null;
    return v['id'];
  }

  // ─── Änderungen ───

  void ausspielung(String platz, int kampagne, DateTime jetzt) {
    (_platz[platz] ??= []).add(jetzt.millisecondsSinceEpoch);
    if (kampagne > 0) {
      final k = _kampagne[kampagne] ??= {};
      final heute = tag(jetzt);
      if (k['tag'] != heute) {
        k['tag'] = heute;
        k['heute'] = 0;
      }
      k['heute'] = ((k['heute'] as num?)?.toInt() ?? 0) + 1;
      k['gesamt'] = ((k['gesamt'] as num?)?.toInt() ?? 0) + 1;
    }
    _aufraeumen();
    _speichern();
  }

  void klick(int kampagne, DateTime jetzt) {
    if (kampagne <= 0) return;
    (_kampagne[kampagne] ??= {})['klick'] = jetzt.millisecondsSinceEpoch;
    _speichern();
  }

  void ausblenden(int kampagne) {
    if (kampagne <= 0) return;
    _aus.add(kampagne);
    _speichern();
  }

  void varianteMerken(int kampagne, int variante, DateTime jetzt) {
    _variante[kampagne] = {
      'id': variante,
      'seit': jetzt.millisecondsSinceEpoch,
    };
    _speichern();
  }

  /// Nur für Tests: alles zurücksetzen (erster Start = jetzt).
  void zuruecksetzen() {
    _ersterStart = DateTime.now();
    _platz.clear();
    _kampagne.clear();
    _aus.clear();
    _variante.clear();
    _speichern();
  }
}
