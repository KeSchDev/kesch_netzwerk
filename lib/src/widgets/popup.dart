import 'dart:async';

import 'package:flutter/material.dart';

import '../auswahl.dart';
import '../kesch_netzwerk.dart';
import '../theme.dart';
import 'bild.dart';
import 'kennzeichnung.dart';

/// Wie ein Popup zu Ende ging. null = außerhalb getippt oder Zurück.
enum _PopupEnde { klick, geschlossen, ausgeblendet }

/// Zeigt eine Kampagne als Popup (Platz-Art `popup`, Format meist `quadrat`):
/// eine Karte mittig über der App mit Motiv, Titel, Langtext und Knopf.
/// Wird über [KeschNetzwerk.popupZeigen] aufgerufen.
///
/// Anders als das Vollbild lässt sich das Popup auch durch Tippen daneben
/// oder mit „Zurück“ schließen. Beides zählt wie das Schließen-Kreuz.
Future<void> zeigePopup(BuildContext context, KeschAuswahl a) async {
  final netz = KeschNetzwerk.instance;
  final sprache = Localizations.localeOf(context).languageCode;
  final ende = await showGeneralDialog<_PopupEnde>(
    context: context,
    barrierDismissible: true,
    barrierLabel: netz.text('schliessen', sprache),
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, _, __) => _Popup(auswahl: a),
    transitionBuilder: (context, animation, _, child) {
      final kurve = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: kurve,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1).animate(kurve),
          child: child,
        ),
      );
    },
  );
  // Erst nach dem Schließen handeln: Öffnet der Klick eine Seite der App
  // (Ziel „intern“), liegt sie dann über der App und nicht unter dem Popup.
  switch (ende) {
    case _PopupEnde.klick:
      if (context.mounted) await netz.klick(context, a);
    case _PopupEnde.ausgeblendet:
      netz.ausblenden(a);
    case _PopupEnde.geschlossen:
    case null:
      netz.schliessen(a);
  }
}

class _Popup extends StatefulWidget {
  final KeschAuswahl auswahl;

  const _Popup({required this.auswahl});

  @override
  State<_Popup> createState() => _PopupState();
}

class _PopupState extends State<_Popup> {
  Timer? _zaehlUhr;
  bool _fertig = false;

  @override
  void initState() {
    super.initState();
    // Das Popup ist ganz sichtbar: nach 1 s als Ausspielung zählen.
    _zaehlUhr = Timer(const Duration(seconds: 1), () {
      KeschNetzwerk.instance.ausspielungZaehlen(widget.auswahl);
    });
  }

  @override
  void dispose() {
    _zaehlUhr?.cancel();
    super.dispose();
  }

  void _beenden(_PopupEnde ende) {
    if (_fertig) return;
    _fertig = true;
    Navigator.of(context).pop(ende);
  }

  void _tippen() => _beenden(_PopupEnde.klick);

  void _ausblenden() => _beenden(_PopupEnde.ausgeblendet);

  @override
  Widget build(BuildContext context) {
    final netz = KeschNetzwerk.instance;
    final a = widget.auswahl;
    final theme = netz.theme(context);
    final sprache = Localizations.localeOf(context).languageCode;
    final t = a.texte;
    final bild = a.bild;
    final dunkel = Theme.of(context).brightness == Brightness.dark;
    final streifen = theme.streifenFlaecheWert;
    final installiert =
        a.zielApp != null && netz.istInstalliert(a.zielApp!.schluessel);
    final knopfText =
        t.cta ?? netz.text(installiert ? 'oeffnen' : 'laden', a.textSprache);
    final knopfSymbol = a.kampagne.ziel.art == 'intern'
        ? Icons.arrow_forward_rounded
        : (a.kampagne.ziel.art == 'url' || installiert)
            ? Icons.open_in_new_rounded
            : Icons.download_rounded;
    // Im Popup ist Platz für den Langtext; ohne ihn der Kurztext.
    final text = t.langtext ?? t.kurztext;

    return Material(
      // Ohne Material fehlt den Texten im Dialog der Schriftstil (gelbe Linien).
      type: MaterialType.transparency,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Container(
                decoration: BoxDecoration(
                  color: theme.flaeche,
                  borderRadius: BorderRadius.circular(theme.radius),
                  border: Border.all(
                    color: streifen.withAlpha(dunkel ? 210 : 170),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(dunkel ? 120 : 70),
                      blurRadius: 28,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(theme.radius - 2),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Kopf(
                        auswahl: a,
                        sprache: sprache,
                        theme: theme,
                        onSchliessen: () => _beenden(_PopupEnde.geschlossen),
                      ),

                      // ── Motiv und Texte (scrollen, wenn der Bildschirm knapp ist) ──
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (bild != null)
                                GestureDetector(
                                  onTap: _tippen,
                                  child: AspectRatio(
                                    aspectRatio: keschVerhaeltnis(a.bildFormat),
                                    child: KeschBildAnzeige(
                                      bild: bild,
                                      hintergrund: theme.rand,
                                      animiert: theme.animationen,
                                    ),
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (a.zielApp != null)
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 2),
                                        child: Text(
                                          a.zielApp!.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.meta.copyWith(
                                            color: theme.primaer,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    if (t.titel != null)
                                      Text(
                                        t.titel!,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.titel.copyWith(color: theme.text),
                                      ),
                                    if (text != null) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        text,
                                        maxLines: 8,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.fliesstext.copyWith(color: theme.text),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // ── Knopf, Kleingedrucktes, „Nicht mehr zeigen“ ──
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: KeschKnopf(
                          text: knopfText,
                          theme: theme,
                          icon: knopfSymbol,
                          onTap: _tippen,
                        ),
                      ),
                      if (t.kleingedrucktes != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                          child: Text(
                            t.kleingedrucktes!,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.meta.copyWith(color: theme.textLeise),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                        child: Center(
                          child: TextButton(
                            onPressed: _ausblenden,
                            style: TextButton.styleFrom(foregroundColor: theme.textLeise),
                            child: Text(
                              netz.text('nicht_mehr', sprache),
                              style: theme.meta.copyWith(color: theme.textLeise),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Farbiger Kopf wie der Absender-Streifen der Karte, mit Schließen-Kreuz.
class _Kopf extends StatelessWidget {
  final KeschAuswahl auswahl;
  final String sprache;
  final KeschTheme theme;
  final VoidCallback onSchliessen;

  const _Kopf({
    required this.auswahl,
    required this.sprache,
    required this.theme,
    required this.onSchliessen,
  });

  @override
  Widget build(BuildContext context) {
    final netz = KeschNetzwerk.instance;
    final farbe = theme.streifenTextWert;
    final logo = theme.absenderLogo;

    return Container(
      color: theme.streifenFlaecheWert,
      padding: const EdgeInsets.fromLTRB(14, 2, 2, 2),
      child: Row(
        children: [
          if (logo != null) ...[
            SizedBox(height: 16, child: logo),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              netz.absender ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.chip.copyWith(color: farbe, letterSpacing: 0.2),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: farbe.withAlpha(45),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              netz.text(auswahl.kampagne.kennzeichnung, sprache),
              maxLines: 1,
              style: theme.chip.copyWith(color: farbe),
            ),
          ),
          IconButton(
            icon: Icon(Icons.close_rounded, color: farbe),
            tooltip: netz.text('schliessen', sprache),
            visualDensity: VisualDensity.compact,
            onPressed: onSchliessen,
          ),
        ],
      ),
    );
  }
}
