import 'package:flutter/material.dart';

import '../auswahl.dart';
import '../kesch_netzwerk.dart';
import '../theme.dart';
import 'bild.dart';
import 'kennzeichnung.dart';
import 'sichtbar.dart';

/// Empfehlungskarte für Feeds und Startseiten (Platz-Art `karte`).
///
/// Nimmt keinen Platz ein, wenn gerade nichts zu zeigen ist – kann also
/// fest in eine Liste eingebaut werden. Querformat (Format `karte`) steht
/// oben über die volle Breite, ein quadratisches Ersatzmotiv links neben dem
/// Text.
class KeschKarte extends StatelessWidget {
  final String platz;

  /// Außenabstand, nur wenn die Karte sichtbar ist.
  final EdgeInsets abstand;

  const KeschKarte({
    super.key,
    required this.platz,
    this.abstand = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final netz = KeschNetzwerk.instance;
    return ListenableBuilder(
      listenable: netz,
      builder: (context, _) {
        final sprache = Localizations.localeOf(context).languageCode;
        final a = netz.auswahl(platz, sprache);
        if (a == null) return const SizedBox.shrink();
        return Padding(
          padding: abstand,
          child: KeschSichtbar(
            erkennungsKey: ValueKey('kesch-$platz-${a.kampagne.id}-${a.variante.id}'),
            onGesehen: () => netz.ausspielungZaehlen(a),
            child: _KarteInhalt(auswahl: a, sprache: sprache, theme: netz.theme(context)),
          ),
        );
      },
    );
  }
}

class _KarteInhalt extends StatelessWidget {
  final KeschAuswahl auswahl;
  final String sprache;
  final KeschTheme theme;

  const _KarteInhalt({
    required this.auswahl,
    required this.sprache,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final netz = KeschNetzwerk.instance;
    final a = auswahl;
    final t = a.texte;
    final bild = a.bild;
    final verhaeltnis = keschVerhaeltnis(a.bildFormat);
    final quer = verhaeltnis > 1.2;
    final installiert =
        a.zielApp != null && netz.istInstalliert(a.zielApp!.schluessel);
    final knopfText = t.cta ??
        netz.text(installiert ? 'oeffnen' : 'laden', a.textSprache);

    void tippen() => netz.klick(context, a);

    final texte = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (t.titel != null)
          Text(
            t.titel!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.titel.copyWith(color: theme.text),
          ),
        if (t.kurztext != null) ...[
          const SizedBox(height: 4),
          Text(
            t.kurztext!,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.fliesstext.copyWith(color: theme.text),
          ),
        ],
        if (t.kleingedrucktes != null) ...[
          const SizedBox(height: 6),
          Text(
            t.kleingedrucktes!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.meta.copyWith(color: theme.textLeise),
          ),
        ],
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: theme.flaeche,
        borderRadius: BorderRadius.circular(theme.radius),
        boxShadow: theme.schatten
            ? [
                BoxShadow(
                  color: Colors.black.withAlpha(
                      Theme.of(context).brightness == Brightness.dark ? 70 : 20),
                  blurRadius: 14,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(theme.radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: tippen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Kennzeichnung + Menü ──
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                child: Row(
                  children: [
                    KeschKennzeichnung(
                      kennzeichnung: a.kampagne.kennzeichnung,
                      sprache: sprache,
                      theme: theme,
                    ),
                    if (a.zielApp != null) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          a.zielApp!.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.meta.copyWith(color: theme.textLeise),
                        ),
                      ),
                    ] else
                      const Spacer(),
                    _Menue(auswahl: a, sprache: sprache, theme: theme),
                  ],
                ),
              ),

              // ── Querformat über die volle Breite ──
              if (bild != null && quer)
                AspectRatio(
                  aspectRatio: verhaeltnis,
                  child: KeschBildAnzeige(bild: bild, hintergrund: theme.rand),
                ),

              // ── Text (bei quadratischem Motiv daneben) ──
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                child: bild != null && !quer
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 88,
                              height: 88 / verhaeltnis,
                              child: KeschBildAnzeige(bild: bild, hintergrund: theme.rand),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: texte),
                        ],
                      )
                    : texte,
              ),

              // ── Knopf ──
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: KeschKnopf(text: knopfText, theme: theme, onTap: tippen, kompakt: true),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Menue extends StatelessWidget {
  final KeschAuswahl auswahl;
  final String sprache;
  final KeschTheme theme;

  const _Menue({required this.auswahl, required this.sprache, required this.theme});

  @override
  Widget build(BuildContext context) {
    final netz = KeschNetzwerk.instance;
    return PopupMenuButton<String>(
      icon: Icon(Icons.more_horiz, size: 20, color: theme.textLeise),
      padding: EdgeInsets.zero,
      tooltip: '',
      onSelected: (wert) {
        if (wert == 'aus') netz.ausblenden(auswahl);
      },
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          value: 'aus',
          child: Text(netz.text('nicht_mehr', sprache)),
        ),
      ],
    );
  }
}
