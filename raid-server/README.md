# Raid-Server

Hält bei einem Raid alle auf demselben Stand: ein Lebensbalken, eine Uhr, bis zu fünf Leute. Läuft als Cloudflare Worker, jeder Raid ist ein eigenes Durable Object. Das kostenlose Konto reicht dafür.

- `src/room.js`: die Regeln eines Raids, ohne Netz und Uhr
- `src/index.js`: Verbindungen, Speichern und das Ende nach Ablauf der Zeit

## Ausprobieren

```sh
npm install
npm test                 # Regeln
npm run dev              # Server auf Port 8787
node test/live.mjs       # fünf Spieler gegen den laufenden Server
```

Die App dazu bekommt die Adresse beim Bauen:

```sh
cd ../app
flutter build web -t lib/main_web.dart --dart-define=RAID_SERVER=ws://127.0.0.1:8787
```

Ohne `RAID_SERVER` zeigt die App nur den Übungsraid mit simulierten Mitstreitern.

## Veröffentlichen

Im Cloudflare-Dashboard ein Worker aus diesem Repo, Stammverzeichnis `raid-server`, Deploy-Befehl `npx wrangler deploy`. Danach steht jede Änderung auf `main` von selbst online, und im Repo liegt kein Schlüssel. Die Adresse kommt anschließend als Vorgabe von `raidServer` in `app/lib/features/raid/raid_link.dart`.

## Regeln

- Gestartet wird, wenn mindestens zwei da und alle bereit sind, nach 20 Sekunden Vorlauf.
- Drei Runden zu 45 Sekunden mit je einer Minute Pause, danach 10 Sekunden für die letzten Treffer. Die Zeiten stehen auch in `app/lib/features/raid/raid_boss.dart`.
- Der Schaden kommt aus der App. Der Server kappt unmögliche Werte und zählt doppelte Treffer einmal. Gegen gezieltes Schummeln hilft das nicht.
- Gespeichert werden nur Spitzname, eine zufällige Kennung und der Stand. Nach 24 Stunden wird alles gelöscht.
