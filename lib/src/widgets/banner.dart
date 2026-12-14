import 'package:flutter/material.dart';

import '../kesch_netzwerk.dart';
import 'bild.dart';
import 'kennzeichnung.dart';
import 'sichtbar.dart';

/// Schmales Bildbanner (Platz-Art `banner`, Format 320×50). Das Motiv
/// trägt die Botschaft; die Kennzeichnung liegt klein oben links darüber.
class KeschBanner extends StatelessWidget {
  final String platz;
  final EdgeInsets abstand;

  const KeschBanner({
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
        final bild = a?.bild;
        if (a == null || bild == null) return const SizedBox.shrink();
        final theme = netz.theme(context);
        return Padding(
          padding: abstand,
          child: KeschSichtbar(
            erkennungsKey: ValueKey('kesch-$platz-${a.kampagne.id}-${a.variante.id}'),
            onGesehen: () => netz.ausspielungZaehlen(a),
            child: Semantics(
              button: true,
              label: a.texte.titel,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: AspectRatio(
                  aspectRatio: keschVerhaeltnis(a.bildFormat),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      KeschBildAnzeige(
                        bild: bild,
                        hintergrund: theme.rand,
                        animiert: theme.animationen,
                      ),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(onTap: () => netz.klick(context, a)),
                      ),
                      Positioned(
                        left: 4,
                        top: 4,
                        child: IgnorePointer(
                          child: KeschKennzeichnung(
                            kennzeichnung: a.kampagne.kennzeichnung,
                            sprache: sprache,
                            theme: theme,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
