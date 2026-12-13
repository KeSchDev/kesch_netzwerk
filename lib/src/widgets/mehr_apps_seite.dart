import 'package:flutter/material.dart';

import '../auswahl.dart';
import '../kesch_netzwerk.dart';
import '../modelle.dart';
import '../theme.dart';
import 'bild.dart';
import 'kennzeichnung.dart';
import 'sichtbar.dart';

/// Seite „Mehr Apps vom Entwickler“ (Platz-Art `liste`).
///
/// Zeigt die Apps aus dem Feed, Kampagnen für diesen Platz zuerst (mit
/// Kennzeichnung und ihren Texten), danach den übrigen Katalog. Jede Zeile
/// zählt als Ausspielung, sobald sie 1 s zu 50 % sichtbar war.
class KeschMehrAppsSeite extends StatefulWidget {
  final String platz;

  /// Überschrift; ohne Angabe der Text `mehr_apps` aus dem Feed.
  final String? titel;

  const KeschMehrAppsSeite({super.key, this.platz = 'mehr_apps', this.titel});

  @override
  State<KeschMehrAppsSeite> createState() => _KeschMehrAppsSeiteState();
}

class _KeschMehrAppsSeiteState extends State<KeschMehrAppsSeite> {
  List<KeschListenEintrag>? _eintraege;
  String? _sprache;

  /// Diese Zeilen sind in diesem Seitenaufruf schon gezählt.
  final Set<String> _gezaehlt = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sprache = Localizations.localeOf(context).languageCode;
    if (sprache != _sprache || _eintraege == null) {
      _sprache = sprache;
      _eintraege = KeschNetzwerk.instance.liste(widget.platz, sprache);
    }
    // Ältere Feeds beim Öffnen der Seite gleich auffrischen.
    KeschNetzwerk.instance.aktualisieren();
  }

  @override
  void initState() {
    super.initState();
    KeschNetzwerk.instance.addListener(_neu);
  }

  @override
  void dispose() {
    KeschNetzwerk.instance.removeListener(_neu);
    super.dispose();
  }

  void _neu() {
    final sprache = _sprache;
    if (!mounted || sprache == null) return;
    setState(() {
      _eintraege = KeschNetzwerk.instance.liste(widget.platz, sprache);
    });
  }

  void _gesehen(KeschListenEintrag e) {
    final netz = KeschNetzwerk.instance;
    final a = e.auswahl;
    final schluessel = a != null ? 'k${a.kampagne.id}' : 'a${e.app.schluessel}';
    if (!_gezaehlt.add(schluessel)) return;
    if (a != null) {
      netz.ausspielungZaehlen(a);
    } else {
      netz.katalogAusspielungZaehlen(widget.platz, e.app);
    }
  }

  void _tippen(KeschListenEintrag e) {
    final netz = KeschNetzwerk.instance;
    final a = e.auswahl;
    if (a != null) {
      netz.klick(context, a);
    } else {
      netz.katalogKlick(widget.platz, e.app);
    }
  }

  @override
  Widget build(BuildContext context) {
    final netz = KeschNetzwerk.instance;
    final theme = netz.theme(context);
    final sprache = _sprache ?? Localizations.localeOf(context).languageCode;
    final eintraege = _eintraege ?? const <KeschListenEintrag>[];

    return Scaffold(
      appBar: AppBar(title: Text(widget.titel ?? netz.text('mehr_apps', sprache))),
      body: eintraege.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Icon(Icons.apps_rounded, size: 48, color: theme.textLeise),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              itemCount: eintraege.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final e = eintraege[i];
                return KeschSichtbar(
                  erkennungsKey: ValueKey('kesch-liste-${widget.platz}-${e.app.schluessel}'),
                  onGesehen: () => _gesehen(e),
                  child: _Zeile(
                    eintrag: e,
                    sprache: sprache,
                    theme: theme,
                    onTap: () => _tippen(e),
                  ),
                );
              },
            ),
    );
  }
}

class _Zeile extends StatelessWidget {
  final KeschListenEintrag eintrag;
  final String sprache;
  final KeschTheme theme;
  final VoidCallback onTap;

  const _Zeile({
    required this.eintrag,
    required this.sprache,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final netz = KeschNetzwerk.instance;
    final app = eintrag.app;
    final a = eintrag.auswahl;
    final KeschBild? icon = app.icon;
    final installiert = netz.istInstalliert(app.schluessel);

    final titel = app.name;
    final untertitel = a?.texte.kurztext ??
        app.text('kurztext', sprache) ??
        app.text('untertitel', sprache);
    final knopf = a?.texte.cta ?? netz.text(installiert ? 'oeffnen' : 'laden', sprache);

    return Material(
      color: theme.flaeche,
      borderRadius: BorderRadius.circular(theme.radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: icon != null
                      ? KeschBildAnzeige(bild: icon, hintergrund: theme.rand)
                      : ColoredBox(
                          color: app.farbe ?? theme.rand,
                          child: Center(
                            child: Text(
                              app.name.characters.first,
                              style: theme.titel.copyWith(color: theme.aufPrimaer),
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (a != null) ...[
                      KeschKennzeichnung(
                        kennzeichnung: a.kampagne.kennzeichnung,
                        sprache: sprache,
                        theme: theme,
                      ),
                      const SizedBox(height: 4),
                    ],
                    Text(
                      titel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.titel.copyWith(color: theme.text),
                    ),
                    if (untertitel != null)
                      Text(
                        untertitel,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.meta.copyWith(color: theme.textLeise),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              KeschKnopf(text: knopf, theme: theme, onTap: onTap, kompakt: true),
            ],
          ),
        ),
      ),
    );
  }
}
