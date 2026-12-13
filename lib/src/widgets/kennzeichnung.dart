import 'package:flutter/material.dart';

import '../kesch_netzwerk.dart';
import '../theme.dart';

/// Kleines Schild „Eigenwerbung“ / „Hinweis“ / „Anzeige“ über jeder
/// Empfehlung (Kennzeichnungspflicht, § 6 DDG).
class KeschKennzeichnung extends StatelessWidget {
  final String kennzeichnung;
  final String sprache;
  final KeschTheme theme;

  const KeschKennzeichnung({
    super.key,
    required this.kennzeichnung,
    required this.sprache,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: theme.kennzeichnungFlaeche,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        KeschNetzwerk.instance.text(kennzeichnung, sprache),
        maxLines: 1,
        style: theme.chip.copyWith(color: theme.kennzeichnungText),
      ),
    );
  }
}

/// Knopf im Stil der App (CTA).
class KeschKnopf extends StatelessWidget {
  final String text;
  final KeschTheme theme;
  final VoidCallback onTap;
  final bool kompakt;

  const KeschKnopf({
    super.key,
    required this.text,
    required this.theme,
    required this.onTap,
    this.kompakt = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: theme.primaer,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: kompakt
              ? const EdgeInsets.symmetric(horizontal: 14, vertical: 8)
              : const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.knopf.copyWith(color: theme.aufPrimaer),
          ),
        ),
      ),
    );
  }
}
