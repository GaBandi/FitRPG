# step_history

Kleines Plugin nur für diese App. Es liest den Schrittverlauf, den iOS selbst führt (`CMPedometer`), abschnittsweise aus. Das Paket `pedometer` von pub.dev liefert nur Live-Werte und keinen Verlauf.

- `pigeon/messages.dart` beschreibt die Schnittstelle, `dart run pigeon --input pigeon/messages.dart` erzeugt den Code.
- Android: noch nicht umgesetzt. Dafür `StepHistoryApi` in Kotlin umsetzen (Health Connect oder Recording API) und die Plattform in `pubspec.yaml` eintragen. Bis dahin meldet die App dort "nicht verfügbar".
