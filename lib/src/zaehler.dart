// Warteschlange für Ausspielungen, Klicks, Schließen und Ausblenden.
//
// Gleiche Ereignisse eines Tages werden zusammengezählt (anzahl). Klicks
// bleiben einzeln, weil sie ihre Uhrzeit mitbringen. Beim Senden wird ein
// Paket mit fester paket_id „versiegelt“ und so lange wiederholt, bis der
// Server es angenommen (oder als doppelt erkannt) hat – so zählt nichts
// zweimal, auch wenn die Antwort unterwegs verloren geht.

import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Zaehler {
  static const _zeilenSchluessel = 'kesch_netz_zeilen';
  static const _paketSchluessel = 'kesch_netz_paket';
  static const _maxZeilen = 200;
  static const _maxWartend = 2000;

  SharedPreferences? _prefs;

  /// Schlüssel → Zeile. Schlüssel fasst gleiche Ereignisse zusammen.
  final Map<String, Map<String, dynamic>> _zeilen = {};
  Map<String, dynamic>? _paket;

  bool _sendetGerade = false;
  DateTime? letztesSenden;

  void laden(SharedPreferences prefs) {
    _prefs = prefs;
    try {
      final roh = prefs.getString(_zeilenSchluessel);
      if (roh != null) {
        (jsonDecode(roh) as Map).forEach((k, v) {
          if (v is Map) {
            _zeilen[k.toString()] = v.map((a, b) => MapEntry(a.toString(), b));
          }
        });
      }
      final paket = prefs.getString(_paketSchluessel);
      if (paket != null) {
        _paket = (jsonDecode(paket) as Map).map((a, b) => MapEntry(a.toString(), b));
      }
    } catch (_) {
      _zeilen.clear();
      _paket = null;
    }
  }

  bool get leer => _zeilen.isEmpty && _paket == null;

  void _speichern() {
    final prefs = _prefs;
    if (prefs == null) return;
    prefs.setString(_zeilenSchluessel, jsonEncode(_zeilen));
    final p = _paket;
    if (p == null) {
      prefs.remove(_paketSchluessel);
    } else {
      prefs.setString(_paketSchluessel, jsonEncode(p));
    }
  }

  /// Ein Ereignis vormerken.
  void hinzufuegen({
    required String tag,
    required String art,
    required String platz,
    required int kampagne,
    int variante = 0,
    String? ziel,
    String? aktion,
    String? zeit,
  }) {
    if (_zeilen.length >= _maxWartend) return; // Gerät lange offline: Rest verwerfen
    final einzeln = art == 'klick';
    final schluessel = [
      tag, art, platz, kampagne, variante, ziel ?? '', aktion ?? '',
      if (einzeln) '${DateTime.now().microsecondsSinceEpoch}',
    ].join('|');
    final vorhanden = _zeilen[schluessel];
    if (vorhanden != null) {
      vorhanden['anzahl'] = ((vorhanden['anzahl'] as num?)?.toInt() ?? 0) + 1;
      if ((vorhanden['anzahl'] as int) > 500) vorhanden['anzahl'] = 500;
    } else {
      _zeilen[schluessel] = {
        'tag': tag,
        'art': art,
        'kampagne': kampagne,
        if (variante > 0) 'variante': variante,
        if (ziel != null) 'ziel': ziel,
        'platz': platz,
        'anzahl': 1,
        if (aktion != null) 'aktion': aktion,
        if (zeit != null) 'zeit': zeit,
      };
    }
    _speichern();
  }

  /// Schickt wartende Ereignisse. [kopf] enthält quelle, os, land, sprache,
  /// app_version. Bei [nurAnzeigen] (Testmodus) wird nichts gesendet, nur
  /// ausgegeben und verworfen.
  Future<void> senden({
    required String api,
    required Map<String, dynamic> kopf,
    required String heute,
    bool nurAnzeigen = false,
  }) async {
    if (_sendetGerade || leer) return;
    _sendetGerade = true;
    try {
      // Höchstens drei Pakete pro Aufruf, damit nichts endlos läuft.
      for (var runde = 0; runde < 3; runde++) {
        var paket = _paket;
        if (paket == null) {
          paket = _versiegeln(kopf, heute);
          if (paket == null) return;
        }

        if (nurAnzeigen) {
          debugPrint('[KeschNetzwerk] Testmodus, nicht gesendet: '
              '${jsonEncode(paket['zeilen'])}');
          _paket = null;
          _speichern();
          continue;
        }

        final status = await _post('$api/ereignisse', paket);
        letztesSenden = DateTime.now();
        if (status == 200 || status == 400) {
          // 200: angenommen oder doppelt. 400: kaputt, Wiederholen hilft nicht.
          _paket = null;
          _speichern();
          if (status == 400) {
            debugPrint('[KeschNetzwerk] Paket vom Server abgelehnt (400)');
          }
          continue;
        }
        // 429, 5xx oder kein Netz: Paket bleibt versiegelt, später erneut.
        return;
      }
    } finally {
      _sendetGerade = false;
    }
  }

  Map<String, dynamic>? _versiegeln(Map<String, dynamic> kopf, String heute) {
    if (_zeilen.isEmpty) return null;
    // Zeilen älter als 3 Tage nimmt der Server nicht mehr an.
    final grenze = _tagMinus(heute, 3);
    _zeilen.removeWhere((_, z) => (z['tag'] as String? ?? '').compareTo(grenze) < 0);

    final schluessel = _zeilen.keys.take(_maxZeilen).toList();
    if (schluessel.isEmpty) {
      _speichern();
      return null;
    }
    final paket = <String, dynamic>{
      'paket_id': _uuid(),
      ...kopf,
      'zeilen': [for (final s in schluessel) _zeilen[s]],
    };
    for (final s in schluessel) {
      _zeilen.remove(s);
    }
    _paket = paket;
    _speichern();
    return paket;
  }

  static String _tagMinus(String tag, int tage) {
    final t = DateTime.tryParse(tag) ?? DateTime.now();
    final d = DateTime(t.year, t.month, t.day - tage);
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  static Future<int> postJson(String url, Map<String, dynamic> daten) =>
      _post(url, daten);

  static Future<int> _post(String url, Map<String, dynamic> daten) async {
    try {
      final antwort = await http
          .post(
            Uri.parse(url),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(daten),
          )
          .timeout(const Duration(seconds: 15));
      return antwort.statusCode;
    } catch (_) {
      return 0;
    }
  }

  static final Random _zufall = Random.secure();

  /// UUID Version 4 ohne zusätzliches Paket.
  static String _uuid() {
    final b = List<int>.generate(16, (_) => _zufall.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }

  static String uuid() => _uuid();
}
