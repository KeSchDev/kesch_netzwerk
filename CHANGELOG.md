# Changelog

## 0.3.0

- Animierte Motive: Hat ein Motiv im Feed das Feld `animation` (animiertes WebP aus dem Admin), blendet `KeschBildAnzeige` die Animation über das Standbild, sobald sie geladen ist. Gilt für Karte, Banner und Vollbild.
- Das Standbild bleibt der Ersatz: bei „Bewegung reduzieren“, bei Ladefehlern und mit `KeschTheme.animationen: false` wird die Animation nicht geladen.
- Neu: `KeschBild.animation` (`KeschAnimation` mit `url`, `bytes`, `ms`), `KeschTheme.animationen`, `KeschBildAnzeige(animiert: …)`.
- Feed bleibt Format 1; ältere App-Versionen ignorieren das neue Feld.

## 0.2.0

- Karte auffälliger: farbiger Absender-Streifen oben (Logo, App-Name, Kennzeichnung), Rand und Schatten in der Streifenfarbe, Knopf über die volle Breite, Name der beworbenen App über dem Titel.
- Einmaliger Lichtstreifen über dem Motiv, wenn die Karte zum ersten Mal 1 s sichtbar war (aus bei abgeschalteten Animationen, `KeschTheme.glanz`).
- Icon der beworbenen App unten links auf dem Motiv, Knopf mit Symbol (Laden/Öffnen), der danach zweimal sanft pulsiert; Rand 2 px in der Streifenfarbe.
- Neu: `starten(absender: …)`, `KeschTheme.streifenFlaeche`, `streifenText`, `absenderLogo`.

## 0.1.0

- Erste Version: Feed laden (ETag, 7 Tage Zwischenspeicher, Uhrabgleich), Auswahl nach Priorität und Gewicht, Gerätegrenzen, Varianten 7 Tage fest.
- Widgets: KeschKarte, KeschBanner, KeschLeiste, KeschMehrAppsSeite, Vollbild über `vollbildZeigen`.
- Zähler mit versiegelten Paketen (`/api/v1/ereignisse`), Testmodus im Debug-Build.
