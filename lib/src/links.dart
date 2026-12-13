// Store-Links mit Herkunft (Play-Referrer bzw. App-Store-Kampagne) und das
// Öffnen installierter Apps über ihr URL-Schema.

import 'dart:io' show Platform;

import 'package:url_launcher/url_launcher.dart';

import 'modelle.dart';

class Links {
  static String get os => Platform.isIOS ? 'ios' : 'android';

  /// Store-Seite der App für diese Plattform, null wenn sie dort nicht
  /// erhältlich ist. Ohne Store-Eintrag geht es auf die Website, falls da.
  static Uri? store(
    KeschApp app, {
    required String quelle,
    required String platz,
    required int kampagne,
    int variante = 0,
    String? iosPt,
  }) {
    final kennung = kampagne > 0 ? 'k${kampagne}v$variante' : 'katalog';

    if (Platform.isAndroid && app.androidPaket != null) {
      final referrer =
          'utm_source=$quelle&utm_medium=$platz&utm_campaign=$kennung';
      return Uri.parse(
        'https://play.google.com/store/apps/details'
        '?id=${Uri.encodeQueryComponent(app.androidPaket!)}'
        '&referrer=${Uri.encodeQueryComponent(referrer)}',
      );
    }

    if (Platform.isIOS && app.iosAppId != null) {
      var ct = '$quelle-$kennung';
      if (ct.length > 40) ct = ct.substring(0, 40);
      final pt = iosPt == null ? '' : 'pt=${Uri.encodeQueryComponent(iosPt)}&';
      return Uri.parse(
        'https://apps.apple.com/app/id${app.iosAppId}'
        '?${pt}ct=${Uri.encodeQueryComponent(ct)}&mt=8',
      );
    }

    final web = app.web;
    return web == null ? null : Uri.tryParse(web);
  }

  /// Lässt sich die App über ihr Schema öffnen (= installiert)?
  ///
  /// Android braucht dafür einen `<queries>`-Eintrag im Manifest, iOS das
  /// Schema in `LSApplicationQueriesSchemes`. Fehlt das, kommt false zurück
  /// und der Klick führt in den Store – dort steht dann „Öffnen“.
  static Future<bool> installiert(KeschApp app) async {
    final schema = app.schema;
    if (schema == null) return false;
    try {
      return await canLaunchUrl(Uri.parse('$schema://'));
    } catch (_) {
      return false;
    }
  }

  static Future<bool> appOeffnen(KeschApp app) async {
    final schema = app.schema;
    if (schema == null) return false;
    return oeffnen(Uri.parse('$schema://'));
  }

  static Future<bool> oeffnen(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
