# MKITS-ThinClient

Macht aus einem Windows-PC einen RDP-Thin-Client: Nach dem Start verbindet sich das Programm (optional automatisch) per `mstsc.exe` mit einem Remotedesktop-Server und fährt den PC nach dem Ende der Sitzung herunter. Ein geschützter Admin-Bereich enthält Werkzeuge, um den PC als Kiosk-Gerät einzurichten.

Version 2.5.0.0 · Windows PowerShell 5.1 · Windows 10/11 (auch Home) · Lizenz: [PolyForm Noncommercial 1.0.0](LICENSE) (kostenlos, nicht-kommerziell) oder [kommerziell](COMMERCIAL-LICENSE.md)

## Start

| Weg | Aufruf |
|---|---|
| Doppelklick / Verknüpfung | `MKITS-ThinClient.bat` |
| Direkt | `powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File MKITS-ThinClient.ps1` |
| Als Kiosk-Shell | wird über *Installation → Konfiguriere Autostart* eingerichtet |

## Aufbau

```
MKITS-ThinClient.ps1                  Einstiegspunkt: Start (STA, Assemblys, Fehlerbehandlung, Texte), lädt die Anwendungsfunktionen und das Hauptfenster, Hauptschleife
MKITS-ThinClient.bat                  Starter
MKITS-ThinClient_Settings.json        Einstellungen (wird beim ersten Start angelegt)
MKITS-ThinClient\                     Ressourcendateien (Ordner heißt wie das Programm):
  MainForm.ps1                        Code-Behind des Hauptfensters: Event-Handler ($control_Event = { ... }), Laufzeit-Setup
  MainForm.designer.ps1               Layout des Hauptfensters, wird mit dem Form Designer von PowerShell Pro Tools bearbeitet
  MKITS-ThinClient_UICultureData.psd1 Texte: de, en, it, nl, zh, zh-Hans, ja, tlh (Klingonisch)
  Help\<Sprache>\help.md             Hilfe (F1 / ?-Button) als Markdown, eine Datei pro Sprache
  Anwendungsfunktionen (per Dot-Sourcing in den Skript-Scope geladen, Zugriff auf die Steuerelemente):
  Logging.ps1                         Debug-/Aktivitätslog
  UiHelpers.ps1                       Texte, Meldungen, Button-Stil
  SystemHelpers.ps1                   Adminprüfung, Registry, elevierte Modulaufrufe, Hilfe
  Settings.ps1                        Einstellungen <-> Steuerelemente
  AdminPin.ps1                        Admin-PIN, Admin-Tabs
  RdpClient.ps1                       Verbindung, Zertifikate, mstsc-Einstellungen
  UiState.ps1                         Sprache, Geräteinfo, Countdowns, Herunterfahren, Aufräumen
Modules\
  ThinClient.Core.psm1                UI-freie Kernfunktionen (RDP-Ziel, Einstellungen, PIN, mstsc-Standardeinstellungen)
  Common-UiHelpers.psm1               gemeinsame Dialoge, lokalisierte Meldungen, Registry-Helfer
  Set-SystemNameAndWorkgroup.psm1     PC-Name / Arbeitsgruppe
  Set-SystemPowerOptions.psm1         Energieschema, Standby, Ruhezustand, Bildschirmschoner
  Set-WindowsAutoLogon.psm1           Auto-Login (Passwort als LSA-Secret)
  Set-WindowsAutostartAndKioskMode.psm1  Kiosk-Shell pro Benutzer oder für alle
  Set-WindowsUpdates.psm1             Windows Update deaktivieren / wiederherstellen
UnitTest\                             Pester-5-Tests, Testlauf-Skript und Run-AllTests.cmd
PSScriptAnalyzerSettings.psd1         Regeln für die statische Analyse
LICENSE                               PolyForm Noncommercial License 1.0.0 (Originaltext, wird im Info-Dialog angezeigt)
LICENSING.md                          Überblick: kostenlos nicht-kommerziell / kommerzielle Lizenz
COMMERCIAL-LICENSE.md                 Kommerzielle Lizenz: wer sie braucht, wie man sie anfragt
CONTRIBUTING.md, CLA.md               Regeln für Beiträge und Beitragsvereinbarung
```

## Hilfe

Im Hilfefenster öffnet **Info & Lizenz** (unten links) einen Dialog mit Version, Copyright, Kurzfassung der Lizenz in der eingestellten Sprache und dem vollständigen Lizenztext aus `LICENSE`. Adressen sind dort wie in der Hilfe nur markierbarer Text, damit aus dem Kiosk kein Browser oder Mailprogramm geöffnet werden kann. Fehlt `LICENSE`, zeigt der Dialog die offizielle Adresse des Lizenztexts.

Die Hilfe (F1 oder `?`) steht als Markdown in `MKITS-ThinClient\Help\<Sprache>\help.md` (`de`, `en`, `it`, `nl`, `zh`, `zh-Hans`, `ja`, `tlh`). Fehlt die Datei der eingestellten Sprache, wird die englische angezeigt. Die Dateien sind UTF-8 und lassen sich mit jedem Editor bearbeiten; angezeigt werden sie ohne Neustart beim nächsten Öffnen der Hilfe.

Unterstützt werden: Überschriften (`#`, `##`, `###`), Absätze (harter Zeilenumbruch mit zwei Leerzeichen oder `\` am Zeilenende), Aufzählungen (`-`, `*`, `+`, auch eingerückt) und nummerierte Listen (`1.`), Zitate (`>`), Trennlinien (`---`), Codeblöcke (```` ``` ````), **fett**, *kursiv*, `Code` und Links. Links werden als Text angezeigt und sind nicht anklickbar, damit man aus dem Kiosk keinen Browser öffnen kann. Tabellen und Bilder werden nicht unterstützt.

## Oberfläche bearbeiten (PowerShell Pro Tools)

Das Hauptfenster wird mit dem Windows-Forms-Designer von **PowerShell Pro Tools** in Visual Studio Code bearbeitet (nur unter Windows; Erweiterung *PowerShell Pro Tools* von Ironman Software).

1. `MKITS-ThinClient\MainForm.ps1` in VS Code öffnen (nicht die `.designer.ps1`).
2. Befehlspalette (Strg+Umschalt+P) → **PowerShell Pro Tools: Show Windows Forms Designer**. Der Designer lädt `MKITS-ThinClient\MainForm.designer.ps1`.
3. Steuerelemente verschieben, Größe, Farben und Schrift ändern, neue Steuerelemente hinzufügen, speichern.
4. Ein neues Ereignis (Eigenschaftenfenster → Blitz-Symbol) legt der Designer als leere Variable `$<control>_<Event> = { }` **oben** in `MKITS-ThinClient\MainForm.ps1` an; dort den Code eintragen.

Regeln, damit Designer und Programm zusammenpassen:

- `MainForm.designer.ps1` wird beim Speichern vollständig neu geschrieben: dort **nichts von Hand** ändern. Alles, was nicht reines Layout ist, gehört nach `MKITS-ThinClient\MainForm.ps1` (Abschnitt *Runtime setup*) oder in die Anwendungsfunktionen unter `MKITS-ThinClient\`.
- Texte im Designer sind nur Platzhalter. Die angezeigten Texte kommen zur Laufzeit aus `MKITS-ThinClient_UICultureData.psd1` (`Set-Language` in `MKITS-ThinClient\UiState.ps1`). Für ein neues Steuerelement mit Text: Schlüssel in allen Sprachen der Sprachdatei anlegen und in `Set-Language` zuweisen.
- In Designer-Texten keine typografischen Apostrophe (’) verwenden: Sie beenden in PowerShell einen Text in einfachen Anführungszeichen.
- Die Tabs *Einstellungen* und *Installation* sind im Designer sichtbar und werden beim Start ausgeblendet (erst nach Strg+F2/F3 und Admin-PIN).
- Nicht im Designer, sondern Code in `MKITS-ThinClient\MainForm.ps1`: Tooltips (`Register-TooltipHover`), abgerundete Buttons (`Set-ButtonStyle`), Sprachliste, Timer.
- Der Test *Form designer (PowerShell Pro Tools)* in `UnitTest\Project.Tests.ps1` prüft, dass die Designer-Datei nur Konstrukte enthält, die der Designer lesen kann, und dass jeder verdrahtete Handler in `MainForm.ps1` existiert.

## Bedienung

| Taste | Funktion |
|---|---|
| Enter | Verbinden |
| Esc | laufenden Countdown (Verbinden / Herunterfahren) abbrechen |
| F1 | Hilfe |
| Strg+F2 | Einstellungen öffnen (Admin-PIN, falls gesetzt) |
| Strg+F3 | Installation öffnen (Admin-PIN, falls gesetzt) |
| Strg+F1 oder Schaltfläche *Sperren* | Admin-Bereich wieder sperren |

Der Admin-Bereich sperrt sich außerdem beim Start einer RDP-Sitzung und nach 5 Minuten ohne Tastatur- oder Mauseingabe von selbst. Die Admin-PIN wird unter *Installation → Übersteuerung → Admin-PIN festlegen* gesetzt oder entfernt (beide Felder leer). Läuft das Programm mit einem **Administratorkonto** und ist noch keine PIN gesetzt, verlangt es beim Start zuerst eine PIN (sonst lässt es sich nur beenden). Nach drei Fehlversuchen sind weitere Versuche gesperrt: 60 Sekunden, bei jeder weiteren Sperre doppelt so lange, höchstens 15 Minuten. Die Sperre gilt nur im Arbeitsspeicher, ein Neustart des Programms setzt sie zurück.

Das Programm läuft je Windows-Sitzung nur einmal. Ein zweiter Start holt das laufende Fenster nach vorn.

**Ablauf einer Verbindung:**
- *Auto-Verbinden:* Nach dem Countdown prüft das Programm im Hintergrund (TCP, 3 s), ob der Server antwortet. Ist er nicht erreichbar (Netz nach dem Einschalten noch nicht bereit, Server startet noch), zeigt es das unter dem Adressfeld an und versucht es nach 10 Sekunden erneut. Esc bricht ab.
- *Nach der Sitzung:* Heruntergefahren wird nur nach einer echten Sitzung. Endet `mstsc` vor `App.MinSessionSeconds` (Standard 60 s; Verbindung gescheitert, falsches Kennwort, abgebrochen), kehrt das Programm zum Startbildschirm zurück und zeigt den Grund an. Mit `App.ShutdownSeconds = 0` wird nie automatisch heruntergefahren.

## Einstellungen (`MKITS-ThinClient_Settings.json`)

Die Datei wird bei jeder Änderung in der Oberfläche atomar geschrieben (temporäre Datei + Austausch), sodass ein Stromausfall keine halb geschriebene Datei hinterlässt. Unbekannte Schlüssel werden beim Laden verworfen, ungültige Werte durch Standardwerte ersetzt. Ist die Datei nicht lesbar, wird sie als `*.invalid-<Zeitstempel>` gesichert und mit Standardwerten neu angelegt.

| Schlüssel | Typ | Standard | Bedeutung |
|---|---|---|---|
| `App.Language` | Text | `de` | `de`, `en`, `it`, `nl`, `zh`, `zh-Hans`, `ja`, `tlh` |
| `App.DefaultHost` | Text | leer | RDS-Adresse (`host`, `host:port`, `[IPv6]:port`) |
| `App.FixedHost` | bool | `false` | Adressauswahl auf `DefaultHost` sperren; ohne `DefaultHost` wirkungslos |
| `App.AutoConnectSeconds` | Zahl | `10` | Countdown bis zum automatischen Verbinden (0 = aus) |
| `App.ShutdownSeconds` | Zahl | `15` | Countdown bis zum Herunterfahren nach der Sitzung: 0 = nicht automatisch herunterfahren, sonst 5–3600 |
| `App.MinSessionSeconds` | Zahl | `60` | Mindestdauer einer Sitzung, damit danach heruntergefahren wird (0–3600, nur in der JSON-Datei) |
| `App.DebugLog` | bool | `false` | Debug-Log in `%TEMP%\MKITS-ThinClient_debug.log` |
| `App.RecentHosts` | Liste | `[]` | zuletzt verwendete Adressen (max. 20) |
| `Rdp.Fullscreen` | bool | `true` | Vollbild |
| `Rdp.AdminSession` | bool | `false` | Admin-/Konsolensitzung (`/admin`) |
| `Rdp.MultiMonitor` | bool | `true` | alle Monitore nutzen (hat Vorrang vor `SpanMonitors`) |
| `Rdp.SpanMonitors` | bool | `false` | Sitzung über Monitore spannen |
| `Rdp.PromptForCredentials` | bool | `true` | Anmeldedaten immer abfragen |
| `Rdp.PublicMode` | bool | `true` | `/public` (keine Daten zwischenspeichern; wirkt nicht zusammen mit `IgnoreCertificateErrors`) |
| `Rdp.RestrictedAdmin` | bool | `false` | `/restrictedAdmin` |
| `Rdp.IgnoreCertificateErrors` | bool | `false` | Zertifikatswarnungen unterdrücken (siehe Sicherheit) |
| `Rdp.RedirectClipboard` | bool | `true` | Zwischenablage umleiten |
| `Rdp.RedirectPrinters` | bool | `false` | Drucker umleiten |
| `Rdp.AudioPlayback` | Text | `Local` | Ton: `Local` (am Thin Client), `Remote` (auf dem Server), `None` (kein Ton) → `audiomode` |
| `Rdp.RedirectMicrophone` | bool | `true` | Mikrofon durchleiten → `audiocapturemode` |
| `Rdp.RedirectCameras` | bool | `true` | alle Kameras/Webcams durchleiten, auch später angeschlossene → `camerastoredirect:s:*` |
| `Rdp.RedirectSmartCards` | bool | `true` | Smartcards (Kartenleser) durchleiten → `redirectsmartcards` |
| `Rdp.RedirectWebAuthn` | bool | `true` | Passkeys, Windows Hello, Sicherheitsschlüssel → `redirectwebauthn` |
| `Rdp.Resolution` | Text | `Auto` | `Auto` oder `1024x768`, `1280x720`, `1366x768`, `1600x900`, `1920x1080` (nur im Fenstermodus) |
| `Installation.AutoLogonUserName` | Text | `Remote` | Vorschlag im Auto-Login-Dialog |
| `Security.AdminPinHash` | Text | leer | PBKDF2-Hash der Admin-PIN (nie die PIN selbst) |
| `Security.PinnedCertificates` | Objekt | `{}` | gemerkte Server-Zertifikate bei *Zertifikatsfehler ignorieren*: `"<host>:<port>": "<SHA-256>"` |

Die Zahlenbereiche stehen an einer Stelle im Kernmodul (`Get-ThinClientSettingRange`); die Felder der Oberfläche übernehmen sie beim Start.

Laufwerke, COM-Ports, USB-/PnP-Geräte und Kassengeräte werden nie umgeleitet; das steht ausdrücklich in der `Default.rdp`, damit nicht die Standardwerte von `mstsc` gelten.

Die Datei enthält gerätespezifische Werte und den PIN-Hash und ist deshalb in `.gitignore` eingetragen.

### Ton, Mikrofon, Kamera

In den Einstellungen (Gruppe RDP) gibt es dafür drei Häkchen. *Ton wiedergeben* hat drei Zustände: an = Ton am Thin Client, aus = kein Ton, ausgefüllt = Ton auf dem Server (nur über die JSON-Datei einstellbar). Der RDS-Server muss die Umleitung zulassen. Zuständig sind die Gruppenrichtlinien unter *Computer Configuration → Administrative Templates → Windows Components → Remote Desktop Services → Remote Desktop Session Host → Device and Resource Redirection*: „Allow audio and video playback redirection“ (Ton), „Allow audio recording redirection“ (Mikrofon) und „Do not allow video capture redirection“ (Kamera; darf nicht aktiviert sein). Auf dem Server muss der Dienst *Windows-Audio* laufen.

### Verbindung ohne .rdp-Datei (ab 2.3)

Seit dem Windows-Sicherheitsupdate vom April 2026 (CVE-2026-26151) zeigt `mstsc` bei **jeder geöffneten `.rdp`-Datei** ein Sicherheitsfenster („Vorsicht: Unbekannte Remoteverbindung“). Darin sind alle Weiterleitungen, auch Mikrofon und Kamera, abgewählt. Bis 2.2 hat das Programm für jede Verbindung eine `.rdp`-Datei in `%TEMP%` geöffnet; das Fenster erschien deshalb vor jeder Verbindung.

**Entscheidung:** Das Programm öffnet keine `.rdp`-Datei mehr. Es schreibt die Verbindungsoptionen in die mstsc-Standardeinstellungen des angemeldeten Benutzers (`Dokumente\Default.rdp`) und startet `mstsc /v:<Server>` mit den Schaltern für Bildschirm, Monitore und Sitzungsart (`/f`, `/w` `/h`, `/multimon`, `/span`, `/public`, `/admin`, `/restrictedAdmin`). Das Sicherheitsfenster gilt nur für geöffnete `.rdp`-Dateien, nicht für `mstsc /v:`. Die bisherige `Default.rdp` wird vorher als `Default.rdp.MKITS-ThinClient.backup` gesichert und nach der Sitzung zurückgeschrieben, nach einem Absturz oder Stromausfall beim nächsten Start.

**Verworfen:**
- *`.rdp`-Datei signieren* (`rdpsign.exe` und Richtlinie mit den Fingerabdrücken vertrauenswürdiger Herausgeber): braucht auf jedem Gerät ein Codesignatur-Zertifikat mit privatem Schlüssel und eine Richtlinie; ob das Fenster dann ganz entfällt oder nur den Herausgeber nennt, ist widersprüchlich dokumentiert.
- *Registry-Richtlinie `RedirectionWarningDialogVersion = 1`*: laut Microsoft nur eine vorübergehende Rückkehr zum alten Fenster, die ein späteres Update entfernen kann; das alte Fenster warnt bei unsignierten Dateien ebenfalls.

Es wird kein Windows-Schutz abgeschaltet: Das Fenster schützt vor `.rdp`-Dateien aus unbekannter Quelle (E-Mail, Download), und das Programm öffnet keine solche Datei. Die ausführliche Begründung steht als Kommentar am Anfang von `MKITS-ThinClient\RdpClient.ps1`.

## Installationswerkzeuge

Alle Werkzeuge brauchen Administratorrechte und laufen immer in einer eigenen PowerShell: mit Administratorrechten direkt, sonst mit UAC-Abfrage. Die Parameter werden dabei als kodierte Literale übergeben (`-EncodedCommand`), nicht als zusammengesetzter Befehlstext.

- **Auto-Login:** Das Passwort wird als LSA-Secret `DefaultPassword` gespeichert (wie bei Sysinternals Autologon), nicht im Klartext unter `Winlogon`. Bei einem bestehenden Benutzer wird das Passwort geprüft; zurückgesetzt wird es nur nach Rückfrage.
- **Autostart / Kiosk:** Standard ist die Shell **für einen Benutzer** (Richtlinie *Benutzerdefinierte Benutzeroberfläche*, `HKU\<SID>\Software\Microsoft\Windows\CurrentVersion\Policies\System\Shell`). Administratoren behalten den Explorer. Alternativ für alle Benutzer über `HKLM\…\Winlogon\Shell`; die ursprüngliche Shell wird einmalig gesichert und beim Wiederherstellen zurückgeschrieben.
  Zusätzlich werden im selben Richtlinien-Schlüssel **Task-Manager** (`DisableTaskMgr`), **Sperren** (`DisableLockWorkstation`) und **Kennwort ändern** (`DisableChangePassword`) abgeschaltet. Sonst könnte man über Strg+Umschalt+Esc → *Neuen Task ausführen* eine Eingabeaufforderung öffnen. Es sind Registry-Richtlinien, sie wirken also auch unter Windows 10/11 **Home** (dort gibt es keinen Gruppenrichtlinien-Editor). Beim Wiederherstellen der Explorer-Shell werden nur die Werte entfernt, die das Programm selbst gesetzt hat (Liste im Wert `MKITSThinClientKioskPolicies`). Bei „für alle Benutzer“ gelten die Einschränkungen über `HKLM` auch für Administratoren. Bitte nach dem Einrichten einmal mit dem Kiosk-Benutzer prüfen, ob Task-Manager und Sperren wirklich gesperrt sind.
- **Windows-Updates:** Empfohlen ist *Updates gesteuert*: Updates bleiben an, werden aber nachts um 3 Uhr installiert, und Windows startet nicht neu, solange jemand angemeldet ist (`AUOptions = 4`, `ScheduledInstallTime = 3`, `NoAutoRebootWithLoggedOnUsers = 1`); zusätzlich Nutzungszeit 6–23 Uhr. Windows Home beachtet die Nutzungszeit, die Update-Richtlinien (Installationszeitpunkt) wirken dagegen nur unter Pro/Enterprise. Vor dem vollständigen Abschalten erscheint eine Warnung: Ohne Updates bekommt das Gerät keine Sicherheitskorrekturen mehr, auch nicht für den Remotedesktop-Client. Die Starttypen der Dienste `wuauserv`, `UsoSvc`, `BITS`, `DoSvc` werden vor dem Deaktivieren gesichert (`HKLM\SOFTWARE\MK-ITSolutions\MKITS-ThinClient\ServiceStartBackup`) und beim Aktivieren wiederhergestellt. `WaaSMedicSvc` ist von Windows geschützt und wird nicht verändert. Das Ergebnis wird je Dienst angezeigt.
- **Energieoptionen, PC-Name/Arbeitsgruppe:** mit Eingabeprüfung und Ergebnismeldung.

## Sicherheit

- Bei *Zertifikatsfehler ignorieren* wird nur der Zertifikats-Hash des Servers im mstsc-Cache (`HKCU\…\Terminal Server Client\Servers`) hinterlegt und für die Dauer der Sitzung `AuthenticationLevelOverride` gesetzt. Es wird **kein** Zertifikat mehr in einen Zertifikatspeicher importiert. Die vorherigen Werte werden in der Registry gesichert und nach der Sitzung bzw. beim nächsten Start (nach Absturz oder Stromausfall) wiederhergestellt.
- Damit ein ausgetauschtes Zertifikat (Man-in-the-Middle) trotzdem auffällt, merkt sich das Programm bei der ersten Verbindung den SHA-256-Fingerabdruck je Server (`Security.PinnedCertificates`). Ändert er sich, wird die Verbindung angehalten; übernommen wird das neue Zertifikat nur nach Bestätigung **und** Admin-Freigabe. Kann das Zertifikat nicht gelesen werden, werden die Warnungen nicht unterdrückt, dann prüft `mstsc` selbst. Wird die Option abgeschaltet, werden die gemerkten Zertifikate gelöscht. Das Zertifikat wird im Hintergrund gelesen (je Schritt höchstens 3 s), das Fenster bleibt bedienbar.
- Die Verbindungsoptionen in `Default.rdp` enthalten keine Anmeldedaten; die ursprüngliche `Default.rdp` des Benutzers wird nach der Sitzung wiederhergestellt.
- Die Admin-PIN schützt vor Bedienung am Gerät. Wer Schreibzugriff auf die Einstellungsdatei hat, kann den PIN-Hash entfernen; die Datei sollte daher in einem Ordner liegen, den der Kiosk-Benutzer nicht über andere Wege (z. B. Netzwerkfreigabe) erreicht.

## Tests

```powershell
Install-Module Pester -MinimumVersion 5.5.0 -Scope CurrentUser -Force -SkipPublisherCheck
Install-Module PSScriptAnalyzer -Scope CurrentUser -Force   # optional
```

Voraussetzung ist Pester 5; Windows bringt nur Pester 3.4 mit. Fehlen Pester 5 oder PSScriptAnalyzer, bietet der Testlauf an, sie für den angemeldeten Benutzer aus der PowerShell Gallery zu installieren (ohne Administratorrechte, Internetzugang nötig). Mit `Run-AllTests.cmd -InstallPrerequisites` geschieht das ohne Rückfrage; manuell mit den beiden Befehlen oben.

Tests starten: `UnitTest\Run-AllTests.cmd` per Doppelklick (das Fenster bleibt am Ende offen) oder in der Konsole. Argumente werden an `Invoke-Tests.ps1` weitergereicht, z. B. `Run-AllTests.cmd -SkipAnalyzer`. Rückgabewert 0 = alle Tests bestanden. Mit `set CI=1` entfällt die Pause am Ende (für automatische Läufe).

- `UnitTest\ThinClient.Core.Tests.ps1`: RDP-Ziele (auch IPv6), Einstellungen (Laden, Normalisieren, Grenzwerte, atomares Speichern), Zertifikats-Merkliste, Admin-PIN, RDP-Optionen und Weiterleitungen, mstsc-Argumente, Sichern/Wiederherstellen der `Default.rdp`, sichere Befehlserzeugung.
- `UnitTest\Application.Tests.ps1`: Abläufe der Anwendung mit Attrappen (Mocks) statt echter Prozesse: Verbinden (auch wenn `Default.rdp` nicht geschrieben werden kann), Sitzungsende mit und ohne Herunterfahren, Zertifikats-Merkliste, Umzug der Einstellungsdatei, Wiederherstellen beim Start, Leerlaufsperre; Registry-Tests der Installationsmodule (Kiosk-Einschränkungen, gesteuerte Updates) gegen einen Test-Schlüssel unter `HKCU`.
- `UnitTest\Project.Tests.ps1`: Syntax aller Skripte, UTF-8-BOM, Designer-Kompatibilität von `MKITS-ThinClient\MainForm.designer.ps1`, Vollständigkeit und Platzhalter der Sprachdatei, verwendete Textschlüssel, Einstellungsdatei.

## Lizenz

Copyright © 2026 MK-ITSolutions, Marvin Kamm

MKITS-ThinClient ist quelloffen und steht unter zwei Lizenzen:

- **[PolyForm Noncommercial License 1.0.0](LICENSE)** (`PolyForm-Noncommercial-1.0.0`) – kostenlos für jede nicht-kommerzielle Nutzung: Privatpersonen, Bildungseinrichtungen, gemeinnützige Organisationen und Vereine, Forschungseinrichtungen und Behörden.
- **[Kommerzielle Lizenz](COMMERCIAL-LICENSE.md)** – für Unternehmen, Selbstständige und jede andere kommerzielle Nutzung, auch rein interne.

Weil die kostenlose Lizenz kommerzielle Nutzung ausschließt, ist MKITS-ThinClient keine Open-Source-Software im Sinne der Open Source Initiative.

Einzelheiten: [`LICENSING.md`](LICENSING.md). Beiträge nur mit Beitragsvereinbarung: [`CONTRIBUTING.md`](CONTRIBUTING.md), [`CLA.md`](CLA.md).
Jede Quelldatei trägt `SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial`.

## Änderungen in 2.5.0.0

- **Fix:** Die Option sperrt das Adressfeld nur noch, wenn eine RDS-Adresse gespeichert ist. Ohne Adresse erscheint beim Einschalten ein Hinweis, und die Option bleibt aus. Wird die RDS-Adresse gelöscht, schaltet sich *Fix* mit ab.
- **Schließen:** Der Tooltip sagt jetzt in allen Sprachen, dass die Schaltfläche das Programm beendet.

## Änderungen in 2.4.0.0

- **Sicherheit:** Administratorkonto ohne Admin-PIN muss beim Start eine PIN festlegen. Schaltfläche *Sperren* und automatische Sperre nach 5 Minuten ohne Eingabe. PIN-Sperre nach Fehlversuchen steigt (60 s bis 15 min, nur im Arbeitsspeicher).
- **Kiosk:** Task-Manager, Sperren und Kennwortänderung werden für den Kiosk-Benutzer abgeschaltet (auch Windows Home).
- **Zertifikate:** Bei *Zertifikatsfehler ignorieren* merkt sich das Programm das Zertifikat je Server und hält bei einer Änderung an. Abruf im Hintergrund mit 3-s-Timeouts statt bis zu 30 s Stillstand.
- **Ablauf:** Herunterfahren nur nach einer echten Sitzung (`App.MinSessionSeconds`). Auto-Verbinden wartet, bis der Server erreichbar ist. `App.ShutdownSeconds = 0` heißt jetzt „nicht automatisch herunterfahren“, sonst mindestens 5 s. Ende von `mstsc` per Ereignis statt Abfrage-Timer.
- **Weiterleitungen:** Smartcards und WebAuthn als Einstellungen; Laufwerke, COM, USB/PnP und Kassengeräte ausdrücklich aus.
- **Updates:** neue empfohlene Option *Updates gesteuert*; Warnung vor dem vollständigen Abschalten.
- **Korrekturen:** IPv6-Adressen ohne Port werden in Klammern an `mstsc` übergeben. Grenzwerte der Zahlenfelder kommen aus dem Kernmodul. Kann `Default.rdp` nicht geschrieben werden, wird trotzdem verbunden. Startparameter bleiben beim STA-Neustart erhalten.
- **Technik:** Installationswerkzeuge laufen immer in einem eigenen Prozess; nur eine Instanz je Sitzung; Absturz-Handler für andere Threads; IP-Adresse über .NET statt `Get-NetIPConfiguration` und nur nach Netzwerkänderungen; Einstellungen werden verzögert (500 ms) gespeichert; alle Meldungen über `Show-AppMessage`; DPI-Skalierung für hochauflösende Bildschirme; doppelte Registry-Helfer, Ersatz-Sprachliste und ungenutzte Texte entfernt.
- **Hilfe:** Abschnitt *Bedienung* in allen Sprachen.
- **Lizenz:** quelloffen unter der PolyForm Noncommercial License 1.0.0 (kostenlos für nicht-kommerzielle Nutzung) oder unter einer kommerziellen Lizenz (bisher GPL v3). Neue Dateien `LICENSE`, `LICENSING.md`, `COMMERCIAL-LICENSE.md`, `CONTRIBUTING.md`, `CLA.md`; SPDX-Kennzeichnung und neue Kontaktadresse in allen Quelldateien; Lizenzabschnitt der Hilfe in allen Sprachen angepasst.
- **Info & Lizenz:** neuer Dialog, erreichbar über die Hilfe (Version, Copyright, Lizenz-Kurzfassung, vollständiger Lizenztext).
- **Hauptfenster:** Versionsnummer steht im Titel statt unten links. Uhrzeit und Hilfe-Schaltfläche sind rechtsbündig mit Abstand angeordnet und vertikal zentriert.
- **Tests:** neue Ablauf- und Modultests (`UnitTest\Application.Tests.ps1`).

## Änderungen in 2.3.0.0

- Hauptfenster (`MainForm.ps1`, `MainForm.designer.ps1`) aus `UI\` und Anwendungsfunktionen aus `Source\` in den Ressourcenordner `MKITS-ThinClient\` verschoben; die Ordner `UI\` und `Source\` entfallen.
- Testordner `Tests\` in `UnitTest\` umbenannt; neu: `UnitTest\Run-AllTests.cmd` startet alle Tests per Doppelklick und bietet fehlende Testmodule (Pester 5, PSScriptAnalyzer) zur Installation an.
- Einstellungsdatei `MKITS-ThinClient_Settings.json` liegt wieder im Hauptordner neben `MKITS-ThinClient.ps1`. Eine Datei im Unterordner `MKITS-ThinClient\` (Version 2.2) wird beim ersten Start automatisch zurückverschoben.
- Standardwert für das automatische Herunterfahren nach der Sitzung: 15 statt 30 Sekunden.
- Verbindung ohne `.rdp`-Datei: Optionen über `Default.rdp`, Start mit `mstsc /v:`. Damit entfällt das Sicherheitsfenster „Unbekannte Remoteverbindung“ (siehe *Verbindung ohne .rdp-Datei*).
- Fehler behoben: Das Speichern über eine vorhandene Einstellungsdatei schlug mit „Der Pfad hat ein ungültiges Format.“ fehl.

## Änderungen in 2.2.0.0

- Ressourcendateien (Einstellungen, Sprachdatei, Hilfe) im Unterordner `MKITS-ThinClient\`. Eine vorhandene Einstellungsdatei neben dem Skript wird beim ersten Start automatisch dorthin verschoben.
- Hilfe: Aufzählungszeichen als echte RTF-Aufzählung (Symbol-Schrift), unabhängig von der Schrift des Textes.
- Hilfe: Kontakt auf mk-itsolutions.tech geändert.

## Änderungen in 2.1.0.0

- Hilfe als Markdown-Dateien `Help\<Sprache>\help.md` statt als Text in der Sprachdatei; Anzeige formatiert (Überschriften, Listen, fett/kursiv).
- Klingonische Hilfe: doppelte Apostrophe korrigiert.

## Änderungen in 2.0.0.0

- Oberfläche mit dem Form Designer von PowerShell Pro Tools bearbeitbar: Layout in `UI\MainForm.designer.ps1`, Event-Handler in `UI\MainForm.ps1`.
- `MKITS-ThinClient_UILayout.psd1` und die Layout-Hilfsfunktionen entfallen; die Werte stehen jetzt in der Designer-Datei.
- Hauptskript aufgeteilt: Einstiegspunkt `MKITS-ThinClient.ps1`, Funktionen in `Source\*.ps1`.
- Ungenutzte Steuerelemente (`labelConnectionTitle`, `labelInstallationTitle`) entfernt.
- Neue Tests: Designer-Kompatibilität und Handler-Abgleich.

## Änderungen in 1.2.0.0

- Ton, Mikrofon und Kameras/Webcams werden an die RDP-Sitzung durchgeleitet (Standard: an), einstellbar in den Einstellungen und in der JSON-Datei.

## Änderungen in 1.1.0.0

- Einstellungen als JSON statt INI (validiert, atomar gespeichert, Adressverlauf wird gespeichert).
- Kein Standardpasswort mehr im Code oder in den Einstellungen; Auto-Login-Passwort als LSA-Secret.
- Kein Import von Serverzertifikaten in den Stamm-Zertifikatspeicher mehr.
- Herunterfahren durch Windows wird vom Fenster nicht mehr blockiert; der Button *Herunterfahren* funktioniert auch ohne vorherige Verbindung.
- mstsc-Client-Einstellungen werden nach jeder Sitzung und nach einem Absturz zuverlässig zurückgesetzt.
- Admin-PIN für Einstellungen und Installation; Admin-Bereich sperrt beim Verbinden.
- Kiosk-Shell pro Benutzer; Sicherung der ursprünglichen Shell wird nicht mehr überschrieben.
- Windows-Update-Dienste werden auf ihre vorherigen Starttypen zurückgesetzt.
- Energieoptionen: vertauschte Schemata (Höchstleistung/Energiesparmodus) korrigiert.
- Elevierte Modulaufrufe ohne `Invoke-Expression`, mit `-EncodedCommand`.
- Tooltips funktionieren (vorher durch `GetNewClosure()` wirkungslos).
- Immer RDP-Datei (UTF-16) statt teils Kommandozeile: Zwischenablage/Drucker wirken immer, Pfade mit Leerzeichen funktionieren.
- Sprachdatei vollständig, alle Modulmeldungen lokalisiert; Sprachcode Klingonisch `tlh` statt `tl`.
- Registry-Schlüssel werden nicht mehr mit `New-Item -Force` neu angelegt (konnte vorhandene Werte löschen).
- Log-Rotation behält höchstens 3 Archive.
- Pester-Tests und PSScriptAnalyzer-Einstellungen.
