/// KeSch-Netzwerk: gegenseitige Empfehlungen zwischen den KeSch-Apps.
///
/// Einstieg: [KeschNetzwerk.starten] einmal in `main()`, danach die
/// Widgets [KeschKarte], [KeschBanner], [KeschLeiste], [KeschMehrAppsSeite]
/// an den Werbeplätzen einbauen, Vollbilder über
/// [KeschNetzwerk.vollbildZeigen] und Popups über [KeschNetzwerk.popupZeigen].
library;

export 'src/kesch_netzwerk.dart' show KeschNetzwerk, KeschInternAktion;
export 'src/modelle.dart'
    show
        KeschStufe,
        KeschFeed,
        KeschPlatzierung,
        KeschApp,
        KeschKampagne,
        KeschVariante,
        KeschTexte,
        KeschBild,
        KeschAnimation,
        KeschZiel;
export 'src/auswahl.dart' show KeschAuswahl, KeschListenEintrag;
export 'src/theme.dart' show KeschTheme, KeschThemes;
export 'src/widgets/karte.dart' show KeschKarte;
export 'src/widgets/banner.dart' show KeschBanner;
export 'src/widgets/leiste.dart' show KeschLeiste;
export 'src/widgets/mehr_apps_seite.dart' show KeschMehrAppsSeite;
export 'src/widgets/bild.dart' show KeschBildAnzeige;
