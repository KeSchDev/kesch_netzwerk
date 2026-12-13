import 'package:flutter/material.dart';

import '../kesch_netzwerk.dart';
import 'kennzeichnung.dart';
import 'sichtbar.dart';

/// Schmale Textleiste (Platz-Art `leiste`), z. B. oben über der App.
/// Nur Text, mit Schließen-Knopf. Geschlossen bleibt sie für diese Sitzung
/// weg; die Häufigkeit regelt der Platz im Admin (`max_pro_tag`).
class KeschLeiste extends StatelessWidget {
  final String platz;

  /// Statusleisten-Abstand oben einrechnen (wenn die Leiste ganz oben sitzt).
  final bool obenSicher;

  const KeschLeiste({
    super.key,
    required this.platz,
    this.obenSicher = false,
  });

  /// Zeigt die Leiste gerade etwas? Für Layouts, die davon abhängen.
  static bool sichtbar(BuildContext context, String platz) {
    final sprache = Localizations.localeOf(context).languageCode;
    return KeschNetzwerk.instance.auswahl(platz, sprache) != null;
  }

  @override
  Widget build(BuildContext context) {
    final netz = KeschNetzwerk.instance;
    return ListenableBuilder(
      listenable: netz,
      builder: (context, _) {
        final sprache = Localizations.localeOf(context).languageCode;
        final a = netz.auswahl(platz, sprache);
        if (a == null) return const SizedBox.shrink();
        final theme = netz.theme(context);
        final t = a.texte;
        final zeile = [t.titel, t.kurztext].whereType<String>().join(' · ');

        return KeschSichtbar(
          erkennungsKey: ValueKey('kesch-$platz-${a.kampagne.id}-${a.variante.id}'),
          onGesehen: () => netz.ausspielungZaehlen(a),
          child: Material(
            color: theme.flaeche,
            child: InkWell(
              onTap: () => netz.klick(context, a),
              child: Padding(
                padding: EdgeInsets.only(
                  top: obenSicher ? MediaQuery.paddingOf(context).top : 0,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: theme.rand)),
                  ),
                  padding: const EdgeInsets.fromLTRB(12, 6, 0, 6),
                  child: Row(
                    children: [
                      KeschKennzeichnung(
                        kennzeichnung: a.kampagne.kennzeichnung,
                        sprache: sprache,
                        theme: theme,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          zeile,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.meta.copyWith(color: theme.text),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, size: 18, color: theme.textLeise),
                        tooltip: netz.text('schliessen', sprache),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => netz.schliessen(a),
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
