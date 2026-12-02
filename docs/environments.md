# Umgebungskonzept TicTacTest (Auftrag 324-1)

Stand: Entwurf der Gruppenarbeit. Abschnitte mit ☐ sind nach dem Plenum zu ergänzen.

**Kennzeichnung:** *umgesetzt* = gibt es im Projekt heute, *konzeptionell* = wird erst in einem späteren Auftrag gebaut (324-2 prod, 324-3 Promotion/Hotfix, 450-1 Quality Gates).

| Umgebung | Stand heute |
| --- | --- |
| dev | umgesetzt: Devcontainer / lokale Web-Konsole (Web-App-Auftrag 1) |
| staging | umgesetzt, aber noch unter dem Namen «die AWS-Umgebung»: EC2 und S3-Frontend mit OpenTofu (Auftrag 2), automatisches Deployment bei Tag `v*` (Auftrag 3) |
| prod | konzeptionell (entsteht in Auftrag 324-2) |

---

## Teil 1 – Wozu mehrere Umgebungen?

### 1. Was gehört zu unserer AWS-Umgebung?

| Bestandteil | Bei uns |
| --- | --- |
| **Infrastruktur** | EC2-Instanz (`t3.micro`, Amazon Linux 2023), Elastic IP, Security Group (nur Port 80), S3-Bucket mit Website (CloudFormation-Stack), nginx, ttyd, systemd-Dienst. Alles in `infra/` mit OpenTofu |
| **Konfiguration** | `config.js` im Bucket (URL der Web-Konsole, von OpenTofu geschrieben), OpenTofu-Variablen (Region, Instanztyp), Dienst-Optionen (`-m 5`, `-Xmx64m`), GitHub-Variablen (`INSTANCE_ID`, `S3_BUCKET`, `VERSION_URL`, `PLAY_URL`) |
| **Artefakt** | `tictactest-X.Y.Z.jar` und `tictactest-frontend-X.Y.Z.zip` aus dem GitHub-Release, dazu die feste ttyd-Version 1.7.7 |
| **Daten** | keine Spielstände. Es gibt nur `version.txt` und die Journal-Logs der Instanz |
| **Personen** | Spielende (nur Web-Konsole), Entwickelnde (GitHub, Pipeline), wer die AWS-Zugangsdaten und die Secrets besitzt (SSM-Zugriff, S3-Schreibrecht) |

### 2. Welche Probleme hätte eine zweite Umgebung verhindert?

**Verhindert (der Fehler wäre zuerst auf staging aufgetreten, nicht bei den Spielenden):**

- Der `AccessDenied`-Fehler beim ersten `tofu apply`, weil die Richtlinie des Labs `GetBucketObjectLockConfiguration` verbietet. Auf einer neuen Umgebung zeigt er sich beim Aufbau, bevor Nutzende betroffen sind.
- Ein Release, der im Browser nicht läuft, obwohl die Tests grün sind (z. B. WebSocket/nginx-Konfiguration, zu wenig Speicher bei mehreren JVMs, falsche `config.js`).
- Ein Frontend-Deployment, das `config.js` löscht: Das Frontend wäre leer. Auf staging fällt es auf, auf prod hätten es alle gesehen.
- Ein Rollback, den man nie ausprobiert hat.

**Nicht verhindert:**

- Abgelaufene Learner-Lab-Credentials. Sie betreffen die Pipeline, nicht die Applikation, und es kommen sogar mehr Secrets dazu.
- Fehler in den Workflows selbst, die nur bei einem echten Lauf sichtbar werden (zum Beispiel falsche Bedingungen). Die Pipeline wird auf staging und prod mit demselben Code ausgeführt, ein Fehler tritt also wieder auf.
- Fehler, die nur echte Nutzende auslösen (ungewöhnliche Eingaben, viele gleichzeitige Spielende). Dafür ist staging zu leer.
- Fehler, die auf Unterschieden zwischen staging und prod beruhen (z. B. unterschiedliche AMI- oder Java-Patch-Versionen), siehe Teil 2.

### 3. Warum genügt es nicht, lokal oder im Devcontainer zu prüfen?

Lokal läuft das Spiel nicht unter den Bedingungen von prod: anderes Betriebssystem (Alpine/Windows statt Amazon Linux), anderer Netzwerkweg (kein nginx, kein Internet-Zugriff über Security Group, kein S3 mit anderer Origin und CORS), andere Rechte (Dienstbenutzer statt eigener Benutzer), andere Ressourcen (1 GB RAM statt Laptop), anderes Artefakt (lokaler Build statt Release) und andere Konfiguration (`config.js`). Ein Fehler in diesen Punkten zeigt sich lokal nicht. Ausserdem prüft man lokal meist den eigenen Stand, nicht das veröffentlichte Artefakt.

### 4. Warum nicht direkt auf prod testen?

Jeder Fehler trifft sofort alle, die spielen (Spiel nicht erreichbar, falsche Version, Absturz). Man kann nicht gefahrlos ausprobieren, Rollbacks üben oder Infrastruktur ändern. Bei Daten könnten Tests echte Spielstände beschädigen. Und ein Fehler an prod ist öffentlich sichtbar und schadet dem Vertrauen.

### 5. Wer arbeitet wo, wer bemerkt was?

| Umgebung | Wer arbeitet dort | Wer bemerkt einen Fehler |
| --- | --- | --- |
| dev | die einzelne Entwicklerin bzw. der Entwickler | man selbst, sofort |
| staging | das Team, Abnahme/Testende, die Pipeline (Smoke-Test, Versionsprüfung) | Abnahme und automatische Prüfungen, **bevor** ein Release weiter darf |
| prod | Spielerinnen und Spieler; Betrieb nur zum Deployen und Überwachen | zuerst die Spielenden (Meldung), dann Überwachung (Versionsabfrage, Erreichbarkeit). Deshalb darf ein Fehler gar nicht erst nach prod kommen |

### 6. Was wird komplizierter? (mindestens drei Punkte)

1. **Mehr Infrastruktur und Kosten:** zweite Instanz, zweite Elastic IP, zweiter Bucket. Im Learner Lab gibt es Limits, und beide müssen aktuell gehalten werden (Betriebssystem-Updates).
2. **Konfiguration und Secrets pro Umgebung:** doppelte GitHub-Variablen, getrennte Zugangsdaten, getrennter OpenTofu-State. Mehr, was veralten oder verwechselt werden kann.
3. **Verschiedene Versionen gleichzeitig:** «Was läuft wo?» muss man jederzeit wissen. Die Änderungserkennung kann nicht mehr einfach mit dem vorherigen Tag vergleichen (Szenario B).
4. **Pipeline-Logik:** Promotion, Freigaben, Zielumgebung als Eingabe, unterschiedliche Rechte je Umgebung.
5. **Verwechslungsgefahr:** Man deployt oder testet auf der falschen Umgebung.
6. **Mehr Wege bei Störungen:** Hotfix, Rollback, parallele Branches (Szenario C und D).

### 7. Genügt manchmal eine einzige Umgebung?

Ja: bei Lern- und Hobbyprojekten ohne Nutzende, bei internen Werkzeugen mit geringem Schaden, bei Prototypen, oder wenn die Umgebung per Code in Minuten neu entsteht und niemand von einem Ausfall abhängt. Sobald echte Nutzende, Daten oder Verpflichtungen im Spiel sind, lohnt sich staging.

### ☐ Ergebnisse aus dem Plenum

- Die drei wichtigsten Gründe unserer Gruppe: …
- Eine Sache, die dadurch komplizierter wird: …
- Ergänzungen der Klasse: …

---

## Teil 2 – Umgebungsmatrix

| Kriterium | dev | staging | prod |
| --- | --- | --- | --- |
| **Zweck** | entwickeln, ausprobieren | ein Release unter prod-nahen Bedingungen prüfen und abnehmen, bevor Nutzende ihn sehen | TicTacTest für echte Spielende |
| **Wer benutzt die Umgebung?** | die einzelne Entwicklerin bzw. der Entwickler | Team, Abnahme, die Pipeline (Smoke-Test) | Spielerinnen und Spieler |
| **Wo läuft sie?** | Devcontainer, lokal | AWS (bestehende Umgebung) | AWS (neu) |
| **Was wird deployt?** | lokaler Build beim Entwickeln; zum Ausprobieren des Release-Wegs das Release-Artefakt | **Release-Artefakt** (Jar + Frontend-ZIP) | **dasselbe Release-Artefakt**, das auf staging abgenommen wurde, nie neu gebaut |
| **Was löst ein Deployment aus?** | manuell (Entwicklerin startet) | ein Release (Tag `v*`), automatisch | manuelle Freigabe einer Version, die auf staging läuft und abgenommen ist (konzeptionell: GitHub Environment mit Required Reviewers) |
| **Debug-Ausgaben, Fehlermeldungen, Log-Level** | ausführlich, Stacktraces sichtbar | wie prod, Logs aber ausführlich abrufbar | knapp, keine Stacktraces für Spielende (konzeptionell, das Jar bleibt unverändert) |
| **Daten: welche, Verlust erlaubt, Backup?** | Testdaten, Verlust egal, kein Backup | künstliche Daten, Verlust erlaubt (neu aufbaubar), kein Backup | echte Spielstände/Rangliste: nicht verlierbar, regelmässiges Backup, Wiederherstellung getestet (konzeptionell, heute gibt es keine Daten) |
| **Zugriff: Applikation, Logs, SSH** | alles, nur eigene Maschine | Team: App und Logs, Betrieb per SSM; **kein SSH** | App: alle Spielenden; Logs und SSM nur Betrieb; Deployment nur über die Pipeline mit Freigabe |
| **Grösse der Infrastruktur** | Laptop/Container | `t3.micro`, `-m 5`, `-Xmx64m` (**gleich wie prod**) | `t3.micro`, gleiche Einstellungen (spätere Skalierung zuerst auf staging prüfen) |
| **Darf jederzeit abgebaut werden?** | ja | ja, aus dem Code jederzeit neu aufbaubar (`tofu apply` + Deployment) | nein, nur geplant und mit Freigabe (konzeptionell: `prevent_destroy`) |
| **Woran erkennt man die Umgebung?** | `localhost` in der URL | Name im Frontend (Banner «STAGING»), Tag `Environment=staging` an den AWS-Ressourcen, eigene URL (konzeptionell, bisher nicht in `config.js`) | Name im Frontend ohne Banner, Tag `Environment=prod`, eigene URL |
| **Konfiguration (URLs, Umgebungsname)** *(eigene Zeile)* | `config.js` im Repository (`localhost`) | `config.js` von OpenTofu (Adresse der staging-IP, `environment: "staging"`) | `config.js` von OpenTofu (Adresse der prod-IP, `environment: "prod"`) |
| **Zugangsdaten/Secrets** *(eigene Zeile)* | keine | GitHub Environment `staging` mit eigenen Secrets und Variablen | GitHub Environment `prod` mit eigenen Secrets und Variablen, nur für freigegebene Deployments |
| **OpenTofu-State** *(eigene Zeile)* | – | eigener State (Workspace oder Ordner) | eigener State, damit `tofu destroy` auf staging prod nicht berührt |
| **Überwachung** *(eigene Zeile)* | keine | Versionsabfrage und Smoke-Test nach jedem Deployment | Versionsabfrage, Erreichbarkeitsprüfung, Benachrichtigung bei Ausfall (konzeptionell) |
| **Wer gibt frei?** *(eigene Zeile)* | niemand | automatisch nach grünen Tests, Abnahme durch Testende | Verantwortliche Person (Required Reviewer) |
| **Kosten** *(eigene Zeile)* | keine | läuft nur während der Abnahme, kann gestoppt werden | läuft dauerhaft |

**Mit einer anderen Gruppe verglichen:** ☐ (wo anders entschieden, wer die besseren Argumente hat, welche eigenen Zeilen übernommen wurden)

### Was muss auf staging und prod identisch sein?

| Was | Warum | Wie sicherstellen |
| --- | --- | --- |
| **Artefakt** (dasselbe Jar und Frontend-ZIP) | Was abgenommen wurde, muss das sein, was läuft | Es wird nur einmal gebaut. Die Pipeline deployt Release-Assets, optional Prüfsumme vergleichen |
| **Betriebssystem** (Amazon Linux 2023) | gleiches Verhalten von Dateisystem, Paketen, Diensten | gleiches Image. **Achtung:** Heute holt `data.aws_ami` das neueste Image. Zwei Umgebungen, die zu verschiedenen Zeiten entstehen, bekämen verschiedene AMIs. Die AMI-ID gehört deshalb als feste Variable in beide Umgebungen |
| **Java-Version** (Corretto 25) | Verhalten der JVM | die Installation in `user_data` nimmt das neueste Corretto 25. Zum Angleichen die genaue Version festlegen (`dnf install java-25-amazon-corretto-headless-25.x.y`) |
| **ttyd** (1.7.7 mit SHA-256) | Terminalverhalten, Eingaben | schon fest (Version und Prüfsumme in `variables.tf`) |
| **nginx-/systemd-Konfiguration, Dienstbenutzer, `tictactest-deploy`** | gleiche Wege und Rechte | dieselben Dateien aus `infra/files/` |
| **Netzwerk** (Security Group: nur Port 80, kein SSH) | gleiche Erreichbarkeit | dieselbe OpenTofu-Konfiguration |
| **Instanztyp und Limits** (`-m 5`, `-Xmx64m`) | Speicherverhalten ist aussagekräftig nur bei gleicher Grösse | gleiche Variablenwerte |

### Was darf oder muss sich unterscheiden?

| Was | Kommt aus … |
| --- | --- |
| Instanz-ID, Elastic IP, Bucket-Name, Stack-Name, Tags | **Infrastruktur** (OpenTofu erzeugt sie pro Umgebung) |
| URLs, Umgebungsname im Frontend (`config.js`) | **Konfiguration** (von OpenTofu geschrieben, nicht im Artefakt) |
| Zugangsdaten, Variablen, wer freigeben darf | **Konfiguration** (GitHub Environments) |
| Backup, `prevent_destroy`, Überwachung | **Infrastruktur** (nur prod) |
| Daten | **Umgebung selbst** |

Im **Artefakt** darf sich nichts unterscheiden. Sonst wäre das, was auf staging läuft, nicht das, was auf prod läuft.

### Wie verhindern wir, dass jemand auf prod testet, weil er glaubt, auf staging zu sein?

- Umgebungsname **sichtbar** im Frontend (Banner «STAGING», andere Hintergrundfarbe) und in den AWS-Tags.
- **Eigene URLs** und eigene Bucket-/Stack-Namen, die den Namen enthalten.
- **GitHub Environments** `staging` und `prod`: getrennte Secrets und Variablen. Ein Job für staging kennt die prod-Instanz gar nicht. Prod verlangt einen *Required Reviewer*.
- Das Deployment erwartet die **Zielumgebung als Eingabe** und zeigt sie im Lauf deutlich an («Deploy v1.3.0 → prod»). Beim manuellen Starten muss die Version bestätigt werden.
- Prod ist nur über die Pipeline änderbar, nicht von Hand («keine Experimente an prod»).

---

## Teil 3 – Szenarien

Notation: `v1.2.0` = Version, die in dieser Umgebung läuft. Ausgangslage in allen Szenarien: dev = lokal, staging und prod = `v1.2.0`.

### Szenario A – Normale Promotion

| Schritt | main | dev | staging | prod |
| --- | --- | --- | --- | --- |
| Ausgangslage | v1.2.0 + 3 Commits | lokal | v1.2.0 | v1.2.0 |
| Tag `v1.3.0` auf `main`, Release-Workflow läuft | v1.3.0 | lokal | v1.2.0 | v1.2.0 |
| ② Release erstellt, automatisches Deployment | v1.3.0 | lokal | **v1.3.0** | v1.2.0 |
| ③ Abnahme auf staging bestanden | v1.3.0 | lokal | v1.3.0 | v1.2.0 |
| ④ Freigabe, Deployment | v1.3.0 | lokal | v1.3.0 | **v1.3.0** |

- **Artefakt:** die Release-Assets von `v1.3.0` (`tictactest-1.3.0.jar`, `tictactest-frontend-1.3.0.zip`). Für prod wird **nicht neu gebaut**: Ein Neubau könnte anders ausfallen (andere Abhängigkeiten, anderer Zeitpunkt), und dann wäre die Abnahme auf staging wertlos. *Build once, deploy many.*
- **Auslöser:** staging: Tag `v*` (automatisch nach grünem Release-Workflow). prod: manueller Knopf mit Freigabe (Workflow mit Zielumgebung `prod` und Required Reviewer).
- **Entscheidungspunkte:** ① PR in `main` (CI: Tests, Quality Gates) darf gemergt werden. ② Release-Workflow: Tests grün, nur dann entsteht der Release. ③ Abnahme auf staging: darf der Release weiter? ④ Freigabe für prod. Was dort geprüft wird und wer entscheidet, legt Auftrag 450-1 fest (siehe unten).

### Szenario B – Abgelehnter Release

`v1.3.0` ändert nur das Backend und fällt auf staging durch. `v1.4.0` enthält die Korrektur und ändert (gegenüber `v1.3.0`) nur das Frontend. `v1.4.0` wird freigegeben.

| Schritt | main | dev | staging | prod |
| --- | --- | --- | --- | --- |
| Ausgangslage | v1.2.0 + 3 Commits | lokal | v1.2.0 | v1.2.0 |
| `v1.3.0` erstellt, deployt (nur Backend geändert) | v1.3.0 | lokal | v1.3.0 | v1.2.0 |
| Abnahme **abgelehnt** | Korrektur-Commits | lokal | v1.3.0 (fehlerhaft, bleibt bis Ersatz) | v1.2.0 |
| `v1.4.0` erstellt, deployt | v1.4.0 | lokal | v1.4.0 | v1.2.0 |
| Abnahme bestanden, Freigabe | v1.4.0 | lokal | v1.4.0 | **v1.4.0** |

- **Was muss nach prod?** **Beides.** Auf prod läuft noch das Backend von `v1.2.0`. Die Backend-Änderungen aus `v1.3.0` (mit Korrektur) wurden dort nie ausgeliefert. Würde man nur das Frontend deployen, bekäme prod ein Frontend ohne das passende Backend.
- **Funktioniert der Vergleich mit dem vorherigen Release-Tag noch?** Nein. `deploy.yml` vergleicht `v1.4.0` mit `v1.3.0` und findet nur Frontend-Änderungen. Das Backend würde nicht deployt, obwohl prod es nötig hat. Der vorherige Tag ist nicht die Version, die in der Zielumgebung läuft.
- **Womit künftig vergleichen?** Mit der **Version, die in der Zielumgebung tatsächlich läuft** (`v1.2.0` auf prod). Sie lässt sich bereits abfragen (`version.txt`). Das Diff `v1.2.0..v1.4.0` enthält Backend und Frontend, also werden beide deployt. Ist die laufende Version unbekannt oder kein Tag, wird alles deployt.

### Szenario C – Hotfix

Auf prod läuft `v1.2.0` und hat einen Fehler. `v1.3.0` liegt auf staging in der Abnahme, `main` hat Commits für `v1.4.0`. Weder `v1.3.0` noch `main` dürfen nach prod.

| Schritt | main | dev | staging | prod |
| --- | --- | --- | --- | --- |
| Ausgangslage | v1.3.0 + Commits für v1.4.0 | lokal | v1.3.0 (Abnahme läuft) | v1.2.0 (Fehler!) |
| Branch `hotfix/v1.2.x` von Tag `v1.2.0`, Fix committen | unverändert | Fix lokal prüfen | v1.3.0 | v1.2.0 |
| Fix auf staging testen (temporär) | unverändert | | **v1.2.1-rc** (Abnahme von v1.3.0 pausiert) | v1.2.0 |
| Tag `v1.2.1` auf dem Hotfix-Branch, Freigabe | unverändert | | v1.2.1 | **v1.2.1** |
| Fix zurück nach `main` (Cherry-Pick per PR) | **+ Fix** | | v1.2.1 | v1.2.1 |
| neuer Kandidat `v1.3.1` (= v1.3.0 + Fix), Abnahme | v1.3.1-Tag | | **v1.3.1** | v1.2.1 |
| Freigabe | | | v1.3.1 | **v1.3.1** |

```mermaid
gitGraph
   commit id: "..."
   commit id: "release 1.2" tag: "v1.2.0"
   branch "hotfix/v1.2.x"
   checkout main
   commit id: "feature A"
   commit id: "release 1.3" tag: "v1.3.0"
   commit id: "WIP für 1.4"
   checkout "hotfix/v1.2.x"
   commit id: "fix: Absturz"
   commit id: "release 1.2.1" tag: "v1.2.1"
   checkout main
   cherry-pick id: "fix: Absturz"
   commit id: "release 1.3.1" tag: "v1.3.1"
```

**Antworten:**

1. **Von welchem Stand korrigieren?** Vom **Tag, der auf prod läuft** (`v1.2.0`), in einem Branch `hotfix/v1.2.x`. Ein Fix auf `main` mit neuem Release würde alles mitnehmen, was auf `main` liegt: die unfertigen Commits für `v1.4.0` und die noch nicht abgenommenen Änderungen von `v1.3.0`. Das wäre ein ungeprüfter Release nach prod.
2. **Versionsnummer, Tag:** `v1.2.1` (Patch-Stelle, nur Fehlerbehebung). Der Tag liegt auf dem **Hotfix-Branch**, nicht auf `main`.
3. **Wo testen?**

   | Möglichkeit | Vorteil | Nachteil |
   | --- | --- | --- |
   | **staging vorübergehend belegen** (gewählt) | prod-nah, vorhandener Weg, kein neuer Aufbau | die Abnahme von `v1.3.0` wird unterbrochen. Danach `v1.3.1` oder `v1.3.0` wieder deployen |
   | **zusätzliche kurzlebige Umgebung** aus derselben OpenTofu-Konfiguration | staging bleibt unberührt | Aufbau dauert, Kosten und Lab-Limits, mehr zu verwalten |
   | **nur dev/lokal** | schnell | nicht prod-nah, genügt nicht (Teil 1, Frage 3) |

   Nach dem Test bekommt staging wieder den Stand, der abgenommen wird (`v1.3.1`).
4. **Zurück nach `main`:** per Cherry-Pick (`git cherry-pick -x <Fix>`) als PR. Wird es vergessen, fehlt der Fix im nächsten Release von `main`. Die Promotion von `v1.4.0` würde `v1.2.1` auf prod überschreiben und den **Fehler wieder einführen** (Regression).
5. **Fix in `v1.3.0` bzw. den nächsten Release:** `v1.3.0` darf ohne den Fix **nicht** nach prod, es würde den Fehler wieder bringen. Der Fix kommt per Cherry-Pick nach `main`, daraus entsteht `v1.3.1`, das erneut (kurz) abgenommen wird.
6. **Vermutungen: Was in unserem Release-Prozess geht davon aus, dass jeder Tag auf `main` liegt?** (in Auftrag 324-3 zu prüfen)
   - `release.yml` startet bei jedem Tag `v*`, egal auf welchem Branch. Es **sollte** also auch für einen Hotfix-Tag laufen. Verlangt aber die Workflow-Datei im getaggten Commit: Liegt `release.yml` dort nicht, startet nichts.
   - `deploy.yml` startet über `workflow_run` und nimmt die Workflow-Datei von `main`. Die **Änderungserkennung** (`git describe … <Tag>^`) folgt der Vorfahren-Kette und findet im Hotfix-Branch `v1.2.0`. Das passt, bleibt aber ein Vergleich mit dem Vorgänger, nicht mit der laufenden Version (Szenario B).
   - **GitHub-Changelog** (`--generate-notes`): Der Vorgängertag wird nach Erstellungsreihenfolge bestimmt. Beim Hotfix kann der Changelog die falschen Commits zeigen.
   - **«Latest release»** auf GitHub: `v1.2.1`, später als `v1.3.0` erstellt, könnte als neuester Release markiert werden, obwohl `v1.3.x` die höhere Version ist. Hotfix-Releases ohne `--latest` anlegen.
   - Der **Devcontainer-Bump-PR** läuft nur auf `main`. Der Hotfix-Branch behält die alte Image-Version (das ist für Reproduzierbarkeit sogar gut).

**Vergleich der Vorgehen für den Hotfix:**

| Vorgehen | Beschreibung | Vorteil | Nachteil |
| --- | --- | --- | --- |
| **A: Fix forward** (trunk-based) | Fix auf `main`, neuer Release von `main` | einfach, nur ein Branch | geht nur, wenn `main` jederzeit releasefähig ist. Bei uns nicht (unfertige Commits für `v1.4.0`) |
| **B: Hotfix-Branch ab Prod-Tag** (gewählt) | `hotfix/v1.2.x` von `v1.2.0`, Tag `v1.2.1`, Fix per Cherry-Pick zurück nach `main` | minimale Änderung auf prod, unabhängig vom Stand von `main` | Fix muss in zwei Branches landen (Gefahr der Regression, wenn vergessen) |
| **C: GitFlow** (dauerhafte `develop`/`release`-Branches) | feste Branches für Entwicklung und Release | klare Rollen bei grossen Teams | viel Overhead, mehr Merges, für ein kleines Projekt zu schwer |

Entscheid: **B**. Fix forward (A) bleibt der Normalfall, wenn `main` releasefähig ist. Der Hotfix-Branch ist der Weg für den Notfall.

### Szenario D – Rollback oder Hotfix?

Nach der Promotion von `v1.4.0` tritt auf prod ein Fehler auf.

| | Rollback auf `v1.3.x` | Hotfix |
| --- | --- | --- |
| **Wann?** | der Fehler ist **neu in `v1.4.0`**, `v1.3.x` ist bekannt gut, die Datenlage erlaubt es | der Fehler steckt schon in älteren Versionen, `v1.3.x` hat ein anderes Problem (z. B. Sicherheitslücke), ein Rollback ist wegen Daten oder Abhängigkeiten nicht möglich, oder `v1.4.0` enthält etwas Notwendiges |
| **Geschwindigkeit** | **schneller**: Das Artefakt existiert, die Pipeline deployt es in wenigen Minuten | langsamer: programmieren, testen, abnehmen, taggen, deployen |
| **Risiko** | gering, ein bereits bewährtes Artefakt | höher: neuer Code unter Zeitdruck, weniger Tests |

**Technischer Ablauf eines Rollbacks:** Der Workflow **Deploy** wird manuell mit der Version `1.3.x` und Zielumgebung `prod` gestartet. Backend und Frontend dieser Version werden aus dem bestehenden GitHub-Release deployt (Jar auf die Instanz, `s3 sync` fürs Frontend, `config.js` bleibt erhalten). Es wird nichts neu gebaut. Die Änderungserkennung wird dabei übergangen (gezielt = immer beides). **Danach** muss man wissen, dass prod `v1.3.x` läuft: Der nächste Vergleich geht von dieser laufenden Version aus, nicht vom neuesten Tag, sonst wird zu wenig deployt (Szenario B).

**Wenn TicTacTest Spielstände speicherte und `v1.4.0` das Datenformat geändert hätte:** Ein Rollback wäre gefährlich oder unmöglich. `v1.3.x` kann das neue Format womöglich nicht lesen, oder Daten, die `v1.4.0` schon geschrieben hat, gehen verloren. Nötig wären **rückwärtskompatible Migrationen** (erst erweitern, später aufräumen), ein **Backup vor der Promotion**, die Prüfung auf staging mit echten Altdaten und eventuell Feature-Flags. Dann wäre ein Hotfix nach vorne oft der sicherere Weg als ein Rollback.

---

## Teil 4 – Unser Ablauf (verbindliche Regeln)

### Promotion-Ablauf

```mermaid
flowchart LR
  PR["Commit / PR"] -->|"① CI: Tests, Coverage, Quality Gates"| M["main"]
  M -->|"Tag vX.Y.Z"| R["Release-Workflow<br/>② Tests grün → Release-Assets<br/>Jar + Frontend-ZIP"]
  R -->|"automatisch"| S["staging<br/>(Release-Artefakt)"]
  S -->|"③ Abnahme"| D{"abgenommen?"}
  D -->|"nein"| X["Release abgelehnt:<br/>Korrektur auf main,<br/>neuer Tag"]
  D -->|"ja"| A{"④ Freigabe<br/>(Required Reviewer)"}
  A -->|"manueller Knopf: Deploy vX.Y.Z → prod"| P["prod<br/>(dasselbe Artefakt)"]
  DEV["dev (lokal/Devcontainer)"] -.->|"Entwickeln, PR"| PR
```

- Das **Artefakt** ist der GitHub-Release (`tictactest-X.Y.Z.jar`, `tictactest-frontend-X.Y.Z.zip`). Es wird einmal gebaut und unverändert weitergereicht.
- **Auslöser:** staging: Tag. prod: manuell mit Freigabe.
- **Entscheidungspunkte** ① bis ④: Prüfungen, Zuständige und Bedingungen stehen im Testkonzept (**Auftrag 450-1**, `docs/testkonzept.md`, noch zu erstellen). Hier wird nur der Ort der Entscheidung festgelegt.

### Branching und Tagging

- **`main`** ist der Integrationsbranch. Änderungen nur per Pull Request mit grüner CI.
- **Releases** werden als `vMAJOR.MINOR.PATCH` auf `main` getaggt (SemVer). Ein Tag bedeutet: Dieses Artefakt darf auf staging.
- **Hotfix-Branches** heissen `hotfix/vMAJOR.MINOR.x` und entstehen **vom Tag, der auf prod läuft** (z. B. `hotfix/v1.2.x` von `v1.2.0`). Der Hotfix-Tag (`v1.2.1`) liegt auf diesem Branch.
- **Zurück nach `main`:** Der Fix wird per `git cherry-pick -x` als Pull Request nach `main` übernommen. Ein Hotfix gilt erst als abgeschlossen, wenn der Fix auf `main` liegt.
- Der Hotfix-Release wird **nicht** als «Latest» markiert, wenn er älter als der neueste Release ist.
- `v*`-Tags werden nur von Berechtigten gesetzt (Tag Protection, konzeptionell).

### Hotfix-Weg

```mermaid
flowchart TD
  F["Fehlerbericht von prod"] --> T{"Rollback genügt?<br/>(Szenario D)"}
  T -->|"ja"| RB["Rollback: Deploy vorherige Version → prod"]
  T -->|"nein"| B["Branch hotfix/vX.Y.x vom Prod-Tag"]
  B --> FX["Fix + Test lokal (dev)"]
  FX --> ST["Test auf staging<br/>(Abnahme des laufenden Release pausiert)"]
  ST --> TG["Tag vX.Y.(Z+1) auf dem Hotfix-Branch<br/>Release-Workflow baut die Assets"]
  TG --> AP{"Freigabe"}
  AP -->|"ja"| PR["Deploy → prod"]
  PR --> CP["Cherry-Pick des Fix nach main (PR)"]
  CP --> RC["Release-Kandidat enthält den Fix,<br/>staging wieder auf den Stand der Abnahme"]
```

### Rollback

Deploy-Workflow manuell mit Zielumgebung und früherer, bekannt guter Version starten (Backend und Frontend aus dem bestehenden Release, kein Neubau). Danach prüfen, dass die Versionsabfrage die alte Version meldet, und die **laufende Version** als Basis für den nächsten Vergleich verwenden. Bei Datenänderungen gilt Szenario D.

### Bezug zu anderen Aufträgen

- **Auftrag 324-2:** prod aufbauen, die heutige Umgebung wird zu staging (eigener State, eigene GitHub Environments, feste AMI- und Java-Version für Parität).
- **Auftrag 324-3:** Promotion und Hotfix in der Pipeline umsetzen, die Vermutungen aus Szenario C prüfen, Änderungserkennung gegen die laufende Version.
- **Auftrag 450-1 (Testkonzept, Quality Gates):** legt fest, welche Prüfungen an den Entscheidungspunkten ①–④ bestanden sein müssen und wer entscheidet. Verweis: `docs/testkonzept.md` (noch zu erstellen).

---

## Checkliste

- [x] Diskussionsfragen aus Teil 1 beantwortet (☐ Ergebnisse aus dem Plenum ergänzen)
- [x] Matrix vollständig, mehr als zwei eigene Zeilen (☐ Vergleich mit anderer Gruppe)
- [x] Umgesetzte und konzeptionelle Anforderungen gekennzeichnet
- [x] Gemeinsamkeiten und Unterschiede von staging und prod begründet
- [x] Szenarien A–D mit Versionstabellen
- [x] Hotfix: Ausgangsstand, Version, Testort, Rückführung nach `main`, drei Vorgehen verglichen
- [x] Rollback und Hotfix abgegrenzt
- [x] Promotion-Ablauf und Hotfix-Weg als Diagramme, Branching- und Tagging-Regeln
- [ ] Verweis auf das Testkonzept (Auftrag 450-1), sobald es existiert
