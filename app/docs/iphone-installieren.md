# Die App ohne Mac aufs iPhone bringen

Gebaut wird auf einem Mac in der Cloud von GitHub. Weil dieses Repository öffentlich ist, [kostet das nichts](https://docs.github.com/en/billing/concepts/product-billing/github-actions). Für die Installation gibt es zwei Wege.

| | Weg A: zum Ausprobieren | Weg B: TestFlight |
| --- | --- | --- |
| Kosten | 0 € | [99 US-Dollar im Jahr](https://developer.apple.com/support/enrollment/) |
| Du brauchst | Windows-PC, USB-Kabel, Apple-Account | Mitgliedschaft im Apple Developer Program |
| Läuft | [7 Tage](https://developer.apple.com/support/compare-memberships), dann neu installieren | 90 Tage je Version |
| Updates | Datei laden und am PC installieren | direkt auf dem iPhone |
| Andere testen lassen | nein | ja |

Empfehlung: mit Weg A anfangen und zu B wechseln, sobald du regelmäßig spielst. Für den App Store ist B ohnehin nötig.

## Weg A: kostenlos vom Windows-PC

[Sideloadly](https://sideloadly.io) unterschreibt die App mit deinem Apple-Account und installiert sie. Das Programm stammt nicht von Apple, und du meldest dich darin mit einem Apple-Account an. Laut Hersteller gehen die Zugangsdaten nur an Apple. Wer sichergehen will, legt dafür einen eigenen Apple-Account an.

1. Auf GitHub unter [Actions](https://github.com/GaBandi/FitRPG/actions/workflows/app.yml) den neuesten grünen Lauf öffnen und unten `FitnessRPG-iPhone` herunterladen. Dafür musst du bei GitHub angemeldet sein.
2. Die ZIP-Datei entpacken. Darin liegt `FitnessRPG.ipa`.
3. Sideloadly installieren, das iPhone per Kabel anschließen und auf dem iPhone „Vertrauen“ antippen.
4. Die IPA-Datei in Sideloadly ziehen, den Apple-Account eintragen und auf „Start“ klicken.
5. Auf dem iPhone unter Einstellungen > Allgemein > VPN und Geräteverwaltung dem eigenen Account vertrauen.
6. Unter Einstellungen > Datenschutz & Sicherheit den Entwicklermodus einschalten. Das iPhone startet dabei neu.

Nach 7 Tagen startet die App nicht mehr. Installiere sie dann mit demselben Apple-Account darüber, und lösche sie vorher nicht, sonst ist der Spielstand weg. Unter Einstellungen in der App kannst du ihn sichern.

## Weg B: TestFlight

Nur du kannst diese Schritte erledigen:

1. Für den Apple-Account die Zwei-Faktor-Anmeldung einschalten.
2. Dem Apple Developer Program als Einzelperson beitreten, über die App „Apple Developer“ auf dem iPhone oder [im Browser](https://developer.apple.com/programs/enroll/). Mit deinem echten Namen, sonst verzögert sich die Freigabe.
3. In App Store Connect die App anlegen und einen API-Schlüssel erstellen.
4. Den Schlüssel in GitHub unter Settings > Secrets and variables > Actions eintragen. Nie in eine Datei im Repository und nie in einen Chat.

Danach kommt ein zweiter Workflow dazu, der signiert und zu TestFlight hochlädt. Er ist noch nicht gebaut, weil er sich ohne Mitgliedschaft nicht testen lässt.
