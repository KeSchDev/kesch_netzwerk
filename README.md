# kesch_netzwerk

Flutter-Paket für das KeSch-Netzwerk: Die KeSch-Apps empfehlen sich gegenseitig. Inhalte, Werbeplätze und Kampagnen werden auf admin.kesch.pro gepflegt. Jede App holt sich einen fertigen Feed von `https://netz.kesch.pro/feed/v1/{app}.json` und meldet Ausspielungen und Klicks zurück. Personenbezogene Daten werden nicht übertragen.

## Einbinden

`pubspec.yaml` der App:

```yaml
dependencies:
  kesch_netzwerk:
    git:
      url: https://github.com/KeSchDev/kesch_netzwerk.git
      ref: v0.4.0
```

Für die Entwicklung `pubspec_overrides.yaml` neben die `pubspec.yaml` der App legen (und in `.gitignore` eintragen):

```yaml
dependency_overrides:
  kesch_netzwerk:
    path: ../kesch_netzwerk
```

Dann wirkt jede Änderung am Paket sofort. Release-Builds (Codemagic) nehmen die Version mit dem Tag.

## Starten

Einmal in `main()`, ohne `await`:

```dart
KeschNetzwerk.starten(
  app: 'lostplace',                       // Schlüssel aus dem Admin
  stufe: () => KeschStufe.standard,       // standard | basic | premium
  stufeGeaendert: meinListenable,         // feuert bei Premium-Kauf, Moduswechsel …
  theme: KeschThemes(hell: …, dunkel: …), // aus AppColors / AppTextStyles
  absender: 'LostPlace.Club',             // steht im Streifen über der Karte
  onIntern: (context, aktion) async { … }, // Ziel „intern“, z. B. 'premium'
  appVersion: '2.4.0',
);
```

`testModus` steht im Debug-Build automatisch an. Dann gelten keine Häufigkeitsgrenzen, und Ereignisse werden nur in die Konsole geschrieben. Mit `testModus: false` lässt sich auch im Debug-Build echt senden.

## Werbeplätze

Der Platz-Schlüssel muss im Admin unter der App angelegt sein.

| Art im Admin | Widget |
|---|---|
| `karte` | `KeschKarte(platz: 'startseite_karte')`. Nimmt keinen Platz ein, wenn nichts da ist. |
| `banner` | `KeschBanner(platz: '…')` |
| `leiste` | `KeschLeiste(platz: '…', obenSicher: true)` |
| `vollbild` | `await KeschNetzwerk.instance.vollbildZeigen(context, 'level_ende')`. Nur an natürlichen Übergängen aufrufen, nie beim Start. |
| `popup` | `await KeschNetzwerk.instance.popupZeigen(context, 'nach_speichern')`. Karte mittig über der App, schließbar per Kreuz, Tippen daneben oder „Zurück“. Wie das Vollbild nur an natürlichen Übergängen aufrufen, nie beim Start. |
| `liste` | `Navigator.push(context, MaterialPageRoute(builder: (_) => const KeschMehrAppsSeite()))` |

Ob es „Mehr Apps“ gerade gibt: `KeschNetzwerk.instance.hatEintraege('mehr_apps', sprache)`. Die Abfrage in einen `ListenableBuilder(listenable: KeschNetzwerk.instance, …)` setzen.

## Animierte Motive

Im Admin kann jedes Werbe-Motiv zusätzlich eine Animation bekommen (animiertes WebP, Kampagne → Variante → „Animation hinzufügen“). Im Feed steht sie dann als `animation` neben `1x/2x/3x`:

```json
{"sprache": null, "1x": "…/m/12/2@1x.webp", "2x": "…", "3x": "…", "platzhalter": "…", "alt": "…",
 "animation": {"url": "https://netz.kesch.pro/m/12/a3.webp", "bytes": 761296, "ms": 5000}}
```

Karte, Banner, Vollbild und Popup zeigen erst das Standbild und blenden die Animation ein, sobald sie geladen ist. In der App ist dafür nichts zu tun. Es bleibt beim Standbild, wenn

- das Gerät „Bewegung reduzieren“ bzw. „Animationen entfernen“ eingeschaltet hat,
- die Animation nicht lädt,
- die App sie abschaltet: `KeschTheme(…, animationen: false)`.

Die Animation ist eine zweite Datei von bis zu 1,5 MB (Grenze im Admin unter Einstellungen). Sie wird wie die Bilder auf dem Gerät zwischengespeichert.

## Andere KeSch-Apps erkennen und öffnen

Ist die beworbene App schon installiert, öffnet ein Tipp sie direkt und blendet die Kampagne aus, wenn im Admin „installierte ausblenden“ gesetzt ist. Dafür braucht es zwei Dinge:

**1. Jede App registriert ihr eigenes Schema** (aus dem Admin, z. B. `kesch-lostplace`):

- Android: `AndroidManifest.xml`, in der Haupt-Activity:
  ```xml
  <intent-filter>
      <action android:name="android.intent.action.VIEW" />
      <category android:name="android.intent.category.DEFAULT" />
      <category android:name="android.intent.category.BROWSABLE" />
      <data android:scheme="kesch-lostplace" />
  </intent-filter>
  ```
- iOS: `Info.plist` → `CFBundleURLTypes` mit `CFBundleURLSchemes` = `kesch-lostplace`.

**2. Jede App darf die anderen Schemata abfragen:**

- Android: `AndroidManifest.xml`, auf oberster Ebene in `<manifest>`:
  ```xml
  <queries>
      <intent>
          <action android:name="android.intent.action.VIEW" />
          <data android:scheme="kesch-spielplatzradar" />
      </intent>
      <!-- je weitere App ein <intent> -->
  </queries>
  ```
- iOS: `Info.plist` → `LSApplicationQueriesSchemes` mit allen fremden Schemata.

Fehlt das, führt der Klick in den Store. Dort steht dann „Öffnen“. Es geht also nichts kaputt.

## Zählen

- Ausspielung: mindestens 50 % sichtbar für 1 Sekunde, höchstens einmal je Bildschirmaufruf. Eine neue Sitzung beginnt nach 10 Minuten im Hintergrund.
- Klick, Schließen, „Nicht mehr zeigen“ werden sofort gesendet.
- Gesendet wird außerdem beim Start, beim Wechsel in den Hintergrund und nach spätestens einer Stunde. Pakete haben eine feste `paket_id` und zählen nie doppelt.

Schnittstellen: siehe Projekt-Doc `kesch-netz-api.md`.
