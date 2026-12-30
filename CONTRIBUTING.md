# Mitwirken / Contributing

[Deutsch](#deutsch) · [English](#english)

---

## Deutsch

Danke für Ihr Interesse an MKITS-ThinClient. Fehlermeldungen, Vorschläge und Code-Beiträge sind willkommen.

### Fehler und Vorschläge

- Fehler und Wünsche bitte als [Issue auf GitHub](https://github.com/MK-ITS/MKITS-ThinClient/issues) melden. Hilfreich sind Windows-Version und -Edition, Programmversion (Titelleiste) und, falls vorhanden, ein Auszug aus dem Debug-Log. Entfernen Sie vorher Kennwörter, Servernamen und andere vertrauliche Angaben.
- Sicherheitslücken bitte **nicht** öffentlich melden, sondern vertraulich über den Reiter **Security** → **Report a vulnerability** oder per E-Mail an <hello@mk-itsolutions.tech>.

### Code-Beiträge und Beitragsvereinbarung (CLA)

MKITS-ThinClient wird unter der PolyForm Noncommercial License 1.0.0 **und** unter einer kommerziellen Lizenz angeboten (siehe [`LICENSING.md`](LICENSING.md)). Damit Ihr Beitrag unter beiden Lizenzen weitergegeben werden darf, brauchen wir Ihre Zustimmung zur [Beitragsvereinbarung (`CLA.md`)](CLA.md). Ohne unterzeichnete Vereinbarung kann ein Pull Request nicht übernommen werden.

So stimmen Sie zu:

1. Lesen Sie [`CLA.md`](CLA.md).
2. Schreiben Sie in Ihren Pull Request den Kommentar:

   ```
   I have read the CLA Document and I hereby sign the CLA
   ```

   Die Zustimmung gilt für alle Ihre künftigen Beiträge. Wer im Auftrag eines Arbeitgebers beiträgt, klärt vorher, ob der Arbeitgeber zustimmen muss (siehe CLA, Abschnitt 4).

### Regeln für Code

- Zielplattform ist Windows PowerShell 5.1 auf Windows 10/11 (auch Home).
- `.ps1`, `.psm1` und `.psd1` werden als UTF-8 **mit** BOM und mit CRLF-Zeilenenden gespeichert.
- Jede neue Quelldatei bekommt den Lizenzkopf wie die vorhandenen Dateien (SPDX-Zeilen).
- Oberflächentexte gehören in `MKITS-ThinClient\MKITS-ThinClient_UICultureData.psd1`, in allen Sprachen.
- Das Hauptfenster muss mit dem Form Designer von PowerShell Pro Tools bearbeitbar bleiben (siehe README).
- `UnitTest\Run-AllTests.cmd` muss ohne Fehler und ohne PSScriptAnalyzer-Befunde durchlaufen.

---

## English

Thank you for your interest in MKITS-ThinClient. Bug reports, suggestions and code contributions are welcome.

### Bugs and suggestions

- Please report bugs and requests as an [issue on GitHub](https://github.com/MK-ITS/MKITS-ThinClient/issues). Helpful details are the Windows version and edition, the program version (title bar) and, if available, an excerpt of the debug log. Remove passwords, server names and other confidential data first.
- Please do **not** report security vulnerabilities in public; report them privately via the **Security** tab → **Report a vulnerability**, or by e-mail to <hello@mk-itsolutions.tech>.

### Code contributions and contributor license agreement (CLA)

MKITS-ThinClient is offered under the PolyForm Noncommercial License 1.0.0 **and** under a commercial license (see [`LICENSING.md`](LICENSING.md)). So that your contribution may be distributed under both licenses, we need your agreement to the [contributor license agreement (`CLA.md`)](CLA.md). A pull request cannot be merged without it.

How to agree:

1. Read [`CLA.md`](CLA.md).
2. Add this comment to your pull request:

   ```
   I have read the CLA Document and I hereby sign the CLA
   ```

   Your agreement covers all your future contributions. If you contribute on behalf of an employer, check first whether your employer has to agree (see CLA, section 4).

### Code rules

- Target platform is Windows PowerShell 5.1 on Windows 10/11 (including Home).
- `.ps1`, `.psm1` and `.psd1` files are saved as UTF-8 **with** BOM and CRLF line endings.
- Every new source file gets the license header of the existing files (SPDX lines).
- UI texts go into `MKITS-ThinClient\MKITS-ThinClient_UICultureData.psd1`, in all languages.
- The main window must stay editable with the PowerShell Pro Tools form designer (see README).
- `UnitTest\Run-AllTests.cmd` must pass without failures and without PSScriptAnalyzer findings.
