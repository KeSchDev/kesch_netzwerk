import 'package:flutter/material.dart';

import '../auswahl.dart';
import '../kesch_netzwerk.dart';
import '../modelle.dart';
import '../theme.dart';
import 'bild.dart';
import 'glanz.dart';
import 'kennzeichnung.dart';
import 'sichtbar.dart';

/// Empfehlungskarte für Feeds und Startseiten (Platz-Art `karte`).
///
/// Oben ein farbiger Absender-Streifen mit Logo, App-Name und
/// Kennzeichnung – so ist auf einen Blick klar: Das kommt von der App
/// selbst, nicht von Google. Querformat (Format `karte`) steht über die
/// volle Breite, ein quadratisches Ersatzmotiv links neben dem Text. Ist die
/// Karte eine Sekunde sichtbar, läuft einmal ein Lichtstreifen über das Motiv.
/// Hat das Motiv eine Animation, spielt sie über dem Standbild.
///
/// Nimmt keinen Platz ein, wenn gerade nichts zu zeigen ist.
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
          child: _Karte(
            key: ValueKey('kesch-$platz-${a.kampagne.id}-${a.variante.id}'),
            auswahl: a,
            sprache: sprache,
            theme: netz.theme(context),
          ),
        );
      },
    );
  }
}

class _Karte extends StatefulWidget {
  final KeschAuswahl auswahl;
  final String sprache;
  final KeschTheme theme;

  const _Karte({
    super.key,
    required this.auswahl,
    required this.sprache,
    required this.theme,
  });

  @override
  State<_Karte> createState() => _KarteState();
}

class _KarteState extends State<_Karte> {
  /// Springt einmal auf true – nur dieser Wechsel startet den Glanz. Beim
  /// Neuaufbau (Zurückscrollen) bleibt er aus, weil die Auswahl ihn schon
  /// gezeigt hat.
  bool _glanz = false;

  void _gesehen() {
    final a = widget.auswahl;
    KeschNetzwerk.instance.ausspielungZaehlen(a);
    if (!a.glanzGezeigt && widget.theme.glanz) {
      a.glanzGezeigt = true;
      setState(() => _glanz = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final netz = KeschNetzwerk.instance;
    final a = widget.auswahl;
    final theme = widget.theme;
    final sprache = widget.sprache;
    final t = a.texte;
    final bild = a.bild;
    final verhaeltnis = keschVerhaeltnis(a.bildFormat);
    final quer = verhaeltnis > 1.2;
    final dunkel = Theme.of(context).brightness == Brightness.dark;
    final installiert =
        a.zielApp != null && netz.istInstalliert(a.zielApp!.schluessel);
    final knopfText =
        t.cta ?? netz.text(installiert ? 'oeffnen' : 'laden', a.textSprache);
    final streifen = theme.streifenFlaecheWert;
    final zielIcon = a.zielApp?.icon;
    final knopfSymbol = a.kampagne.ziel.art == 'intern'
        ? Icons.arrow_forward_rounded
        : (a.kampagne.ziel.art == 'url' || installiert)
            ? Icons.open_in_new_rounded
            : Icons.download_rounded;

    void tippen() => netz.klick(context, a);

    final texte = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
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

    Widget motiv(KeschBild b) => KeschGlanz(
          aktiv: _glanz,
          child: KeschBildAnzeige(
            bild: b,
            hintergrund: theme.rand,
            animiert: theme.animationen,
          ),
        );

    return KeschSichtbar(
      erkennungsKey: ValueKey('kesch-sicht-${a.platz.schluessel}-${a.kampagne.id}-${a.variante.id}'),
      onGesehen: _gesehen,
      child: Container(
        decoration: BoxDecoration(
          color: theme.flaeche,
          borderRadius: BorderRadius.circular(theme.radius),
          border: Border.all(
            color: streifen.withAlpha(dunkel ? 210 : 170),
            width: 2,
          ),
          boxShadow: theme.schatten
              ? [
                  BoxShadow(
                    color: streifen.withAlpha(dunkel ? 80 : 60),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(theme.radius - 2),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: tippen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Streifen(auswahl: a, sprache: sprache, theme: theme),

                // ── Querformat über die volle Breite ──
                if (bild != null && quer)
                  AspectRatio(
                    aspectRatio: verhaeltnis,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        motiv(bild),
                        // Icon der beworbenen App unten links auf dem Motiv
                        if (zielIcon != null)
                          Positioned(
                            left: 12,
                            bottom: 12,
                            child: Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: Colors.white, width: 2),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withAlpha(70),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: KeschBildAnzeige(bild: zielIcon, hintergrund: theme.rand),
                              ),
                            ),
                          ),
                      ],
                    ),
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
                                child: motiv(bild),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: texte),
                          ],
                        )
                      : texte,
                ),

                // ── Knopf über die volle Breite ──
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: KeschPuls(
                    aktiv: _glanz,
                    child: KeschKnopf(
                      text: knopfText,
                      theme: theme,
                      onTap: tippen,
                      icon: knopfSymbol,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Farbiger Streifen oben: Logo · Absender … Kennzeichnung · Menü.
class _Streifen extends StatelessWidget {
  final KeschAuswahl auswahl;
  final String sprache;
  final KeschTheme theme;

  const _Streifen({required this.auswahl, required this.sprache, required this.theme});

  @override
  Widget build(BuildContext context) {
    final netz = KeschNetzwerk.instance;
    final farbe = theme.streifenTextWert;
    final absender = netz.absender;
    final logo = theme.absenderLogo;

    return Container(
      color: theme.streifenFlaecheWert,
      padding: const EdgeInsets.fromLTRB(14, 4, 2, 4),
      child: Row(
        children: [
          if (logo != null) ...[
            SizedBox(height: 16, child: logo),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              absender ?? '',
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
          _Menue(auswahl: auswahl, sprache: sprache, farbe: farbe),
        ],
      ),
    );
  }
}

class _Menue extends StatelessWidget {
  final KeschAuswahl auswahl;
  final String sprache;
  final Color farbe;

  const _Menue({required this.auswahl, required this.sprache, required this.farbe});

  @override
  Widget build(BuildContext context) {
    final netz = KeschNetzwerk.instance;
    return PopupMenuButton<String>(
      icon: Icon(Icons.more_horiz, size: 20, color: farbe),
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
