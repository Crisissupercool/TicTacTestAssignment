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

---

## Umsetzung: zwei Umgebungen (Auftrag 324-2)

### Ansatz

| Ansatz | Falsches `tofu destroy` | Übernahme der bestehenden Umgebung |
| --- | --- | --- |
| **Modul + Ordner pro Umgebung** (gewählt) | trifft nur die Umgebung des Ordners, in dem man steht. Der Ordnername (`envs/prod`) zeigt deutlich, wo man ist | State-Datei in `envs/staging/` kopieren, `moved`-Blöcke für die neuen Adressen (`module.tictactest.…`) |
| Ein Root-Modul + `.tfvars` | ein State für alles, wenn man nicht selbst getrennte Backends/State-Pfade angibt: Mit der falschen `-var-file` überschreibt oder zerstört man die andere Umgebung | wenig Aufwand, aber die Trennung hängt an der Disziplin beim Aufruf |
| Workspaces | trifft den gerade gewählten Workspace. Welcher das ist, sieht man nicht auf den ersten Blick (`tofu workspace show`) | bestehender State wird zum Workspace `default`, umbenennen ist umständlich |

**Entscheid: Modul + Ordner.** Getrennte States sind physisch getrennte Dateien, die Ressourcen stehen nur einmal im Modul ([`infra/modules/tictactest`](../infra/modules/tictactest)), und die Root-Module ([`envs/staging`](../infra/envs/staging), [`envs/prod`](../infra/envs/prod)) enthalten nur die Werte der Umgebung.

`lifecycle { prevent_destroy }` nur für prod geht mit diesem Ansatz **nicht**: `lifecycle` muss ein fester Wert sein und gilt für alle Aufrufe des Moduls. Ersatz: `disable_api_termination` ist für prod gesetzt. Die prod-Instanz lässt sich weder in der Konsole noch mit `tofu destroy` löschen, bis man den Schutz bewusst aufhebt.

### Übernahme der bestehenden Umgebung als staging

1. State gesichert, dann `infra/terraform.tfstate` nach `infra/envs/staging/terraform.tfstate` kopiert.
2. `moved`-Blöcke in [`envs/staging/main.tf`](../infra/envs/staging/main.tf) für alle 6 Ressourcen.
3. `tofu init`, `tofu plan`, dann `tofu apply`.

| Ressource | Plan | Begründung |
| --- | --- | --- |
| alle 6 | *has moved to module.tictactest…* | nur neue Adresse im State, in AWS keine Änderung |
| Security Group | **ersetzt** (neu vor alt) | neuer Namenspräfix `tictactest-staging-`. In Kauf genommen: weder URL noch Instanz ändern sich, die Instanz bekommt nur die neue Gruppe |
| Instanz, Elastic IP | geändert (in-place) | neue Tags `Environment = staging`, `Name = tictactest-staging` |
| `config.js` | geändert (in-place) | neuer Eintrag `environment: "staging"` für den Hinweis im Frontend |
| CloudFormation-Stack (Bucket) | unverändert | Der Name `tictactest-frontend` bleibt (`frontend_stack_name`). Ein neuer Name hätte Bucket und Frontend-URL neu erstellt |

Tatsächliche Ausgabe von `tofu plan` in `infra/envs/staging` (2026-12-09), wie erwartet:

```text
# aws_cloudformation_stack.frontend has moved to module.tictactest.aws_cloudformation_stack.frontend
# terraform_data.empty_bucket_on_destroy has moved to module.tictactest.terraform_data.empty_bucket_on_destroy
# module.tictactest.aws_eip.console will be updated in-place            (Tags)
# module.tictactest.aws_instance.console will be updated in-place       (Tags, neue Security Group)
# module.tictactest.aws_s3_object.config will be updated in-place       (+ environment: "staging")
# module.tictactest.aws_security_group.console must be replaced         (name_prefix tictactest- -> tictactest-staging-)
Plan: 1 to add, 3 to change, 1 to destroy.
```

Die Instanz (`i-095dd2f4e9e345e7b`), die Elastic IP (`52.86.209.251`) und der Bucket bleiben erhalten.

### Isolation

☐ staging mit `tofu destroy` / `tofu apply` neu aufgebaut, während prod erreichbar blieb (Zeitpunkt, Prüfung von prod).

## Checkliste

- [x] Diskussionsfragen aus Teil 1 beantwortet (☐ Ergebnisse aus dem Plenum ergänzen)
- [x] Matrix vollständig, mehr als zwei eigene Zeilen (☐ Vergleich mit anderer Gruppe)
- [x] Umgesetzte und konzeptionelle Anforderungen gekennzeichnet
- [x] Gemeinsamkeiten und Unterschiede von staging und prod begründet
