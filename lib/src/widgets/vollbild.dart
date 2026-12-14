import 'dart:async';

import 'package:flutter/material.dart';

import '../auswahl.dart';
import '../kesch_netzwerk.dart';
import 'bild.dart';
import 'kennzeichnung.dart';

/// Zeigt eine Kampagne als Vollbild (Platz-Art `vollbild`, Format `hoch`).
/// Wird über [KeschNetzwerk.vollbildZeigen] aufgerufen.
Future<void> zeigeVollbild(BuildContext context, KeschAuswahl a) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black87,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, _, __) => _Vollbild(auswahl: a),
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

class _Vollbild extends StatefulWidget {
  final KeschAuswahl auswahl;

  const _Vollbild({required this.auswahl});

  @override
  State<_Vollbild> createState() => _VollbildState();
}

class _VollbildState extends State<_Vollbild> {
  Timer? _zaehlUhr;

  @override
  void initState() {
    super.initState();
    // Vollbild ist ganz sichtbar: nach 1 s als Ausspielung zählen.
    _zaehlUhr = Timer(const Duration(seconds: 1), () {
      KeschNetzwerk.instance.ausspielungZaehlen(widget.auswahl);
    });
  }

  @override
  void dispose() {
    _zaehlUhr?.cancel();
    super.dispose();
  }

  void _schliessen() {
    KeschNetzwerk.instance.schliessen(widget.auswahl);
    Navigator.of(context).pop();
  }

  Future<void> _tippen() async {
    final netz = KeschNetzwerk.instance;
    final navigator = Navigator.of(context);
    await netz.klick(context, widget.auswahl);
    if (mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final netz = KeschNetzwerk.instance;
    final a = widget.auswahl;
    final theme = netz.theme(context);
    final sprache = Localizations.localeOf(context).languageCode;
    final bild = a.bild;
    final installiert =
        a.zielApp != null && netz.istInstalliert(a.zielApp!.schluessel);
    final knopfText =
        a.texte.cta ?? netz.text(installiert ? 'oeffnen' : 'laden', a.textSprache);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _schliessen();
      },
      // Material: ohne fehlt den Texten im Dialog der Schriftstil (gelbe Linien).
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            children: [
              // ── Kennzeichnung + Schließen ──
              Row(
                children: [
                  KeschKennzeichnung(
                    kennzeichnung: a.kampagne.kennzeichnung,
                    sprache: sprache,
                    theme: theme,
                  ),
                  const Spacer(),
                  Material(
                    color: Colors.black45,
                    shape: const CircleBorder(),
                    child: IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      tooltip: netz.text('schliessen', sprache),
                      onPressed: _schliessen,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // ── Motiv ──
              Expanded(
                child: Center(
                  child: bild == null
                      ? const SizedBox.shrink()
                      : GestureDetector(
                          onTap: _tippen,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(theme.radius),
                            child: AspectRatio(
                              aspectRatio: keschVerhaeltnis(a.bildFormat),
                              child: KeschBildAnzeige(
                                bild: bild,
                                hintergrund: theme.rand,
                                animiert: theme.animationen,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 16),

              // ── Knopf + Kleingedrucktes ──
              SizedBox(
                width: double.infinity,
                child: KeschKnopf(text: knopfText, theme: theme, onTap: _tippen),
              ),
              if (a.texte.kleingedrucktes != null) ...[
                const SizedBox(height: 8),
                Text(
                  a.texte.kleingedrucktes!,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.meta.copyWith(color: Colors.white70),
                ),
              ],
            ],
          ),
        ),
        ),
      ),
    );
  }
}
