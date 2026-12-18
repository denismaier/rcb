# History — Entscheidungen & was gemacht wurde

Chronologische Bau-Historie des RCB-Projekts: welche Entscheidungen
getroffen wurden, warum, und welche Änderungen daraus folgten. Breiter als
reine ADRs — auch "was wurde gebaut". **Kein Plan** (Forward steht in
`docs/plans/roadmap.md`); **keine Reference** (Ist-Zustand steht in
`docs/specs/core.md` + `pub/docs/dev/architecture.md`).

Format je Eintrag: **Decision** / **Rationale** / **Changes**. Ältere
Einträge sind auf das Entscheidungs­relevante gestrafft.

---

## 2026-03 — Fundament

### 2026-03-09: Metadata vs. Konfiguration trennen
**Decision:** Info-Tasks lesen aus `metadata.yaml`, nicht aus CFG.
**Rationale:** Single Source of Truth, Redundanz weg.
**Changes:** CFG = Build-Config (paths, tools, flags); `metadata.yaml` =
Content-Metadata (Titel, ISSN, Autoren). Redundante CFG-Werte entfernt
(`journal_name`, `journal_issn`, `volume_number`, `article_title`).

### 2026-03-09: Architektur-Refactor (BUILD_DIR/OUTPUT_DIR)
**Decision:** `BUILD_DIR`/`OUTPUT_DIR` als Konstanten.
**Rationale:** DRY, einheitliche Pfade.
**Changes:** Alle Tasks nutzen `BUILD_DIR/"..."` bzw. `OUTPUT_DIR/"..."`;
redundante `mkpath`-Calls entfernt; `init`-Meta-Task.

### 2026-03-09: rcb-dev Wrapper
**Decision:** Bash-Wrapper in `~/.local/dev-bin` statt `gem install`.
**Rationale:** Dev-Modus, Änderungen sofort aktiv.

### 2026-03-23: Manifest als Single Source of Truth
**Decision:** Pre-Task-Phase generiert ein Manifest (Cascade-Struktur,
resolved CFG, Files, Metadata) nach `.build/manifest.yaml`.
**Rationale:** Tasks lesen aus dem Manifest statt selbst das Filesystem zu
walken — eindeutige Quelle, inspectable, DRY.
**Changes:** `rcb/lib/rcb.rb` Manifest-Generierung; `scan_*`-Erweiterungen.

### 2026-03-24: Pipeline auf file tasks umstellen
**Decision:** Imperative `task`-Blöcke → Rake-`file`-Tasks mit
Hash-basierten Step-Deklarationen.
**Rationale:** Inkrementalität (mtime), expliziter Daten-Flow-DAG,
Vorbereitung für declarative-Steps-DSL.
**Changes:** `rcb.rake` restrukturiert; assets/source/images/metadata
schrittweise migriert (bis 2026-04-24).

---

## 2026-04 — Config-Phase, Override, Filter-Anbindung

### 2026-04-24: Two-Phase-Loading via `rcb.config.rb`
**Decision:** CFG-Setup aus `rcb.rake` herauslösen in eigene
`rcb.config.rb` pro Cascade-Ebene; rcb lädt **alle** Configs zuerst,
**dann** alle Rakefiles.
**Rationale:** Pipeline-Tasks in `rcb.rake` lasen CFG-Werte zur Load-Zeit,
die erst durch später ladende Article-Rakefiles gesetzt wurden →
`nil`-Interpolation in file-task-Targets.
**Changes:** Two-Phase-Loader in `rcb.rb`; `rcb.config.rb` pro Ebene;
CFG-Defaults aus `rcb.rake` ausgelagert.

### 2026-04-24: Source-Format-Dispatcher als Lookup-Tabelle
**Decision:** `SOURCE_FORMATS`-Hash (Format → Register-Funktion) statt
`case`-when.
**Rationale:** Trennt Dispatch von Implementation. Neues Format =
Hash-Eintrag + Register-Funktion, kein Eingriff in den Dispatcher.
**Changes:** `source_to_md`-Block; Task-Rename `docx_to_md` →
`source_to_md` (breaking).

### 2026-04-24: Override-Fix via Lade-Zeit-Fork
**Decision:** Override-Logik in einen alternativen file task ziehen, nicht
im Alias-Task.
**Rationale:** Alias-Task stand in keiner Dependency-Chain; Lade-Zeit-Fork
hält Rake's file-task-DAG sauber und nutzt bestehende Inkrementalität.
**Changes:** `source_to_md`-Block; `.compare`/`.stale`-Sidefiles statt
reiner Log-Warnung; Stale-Check gegen Manifest-Origin-mtimes.

### 2026-04-24: Warnings statt Stoppen
**Decision:** Non-fatale Warnungen am Prozessende bündeln (`RCB.warn` +
`at_exit`-Summary), nicht interaktiv stoppen.
**Rationale:** CI/Automation bricht beim Prompten; Volume-Builds mit N
Artikeln würden N-mal fragen; paternalistisch für Autoren, die bewusst
Override setzen. `--strict` auf Backlog.
**Changes:** `RCB::WARNINGS` + `RCB.warn()` + `at_exit` in `rcb.rb`.

### 2026-04-24: Kein `--extract-media` in docx→md
**Decision:** Pandoc-Flag entfernen.
**Rationale:** Degradiert Lua-Filter-generierte Bildreferenzen zu
`.placeholder`. Embedded-images eh nicht supported — Autor liefert Bilder
via `source/images/` + image-markers.

### 2026-04-28: Lua-Filter-Audit + Pipeline-Anbindung
**Decision:** RCB band im `md_to_xml`-Step **keinen** der acht
Production-Lua-Filter ein — das war eine Feature-Lücke, kein Aufräumen.
Alle acht Production-Filter werden angebunden; `headings-refs-to-meta`
wird durch `auto-classify-refs` ersetzt (Refactor, kein Patch);
`ignore-content-abstract` gelöscht (bug-laden, Duplikat von
`abstract-to-meta`).
**Rationale:** Single canonical path über `cleanup.xsl` — kein
Konkurrenzverhältnis zwischen Lua-Extraktion und XSLT-Transformation.
Bug-laden Code (`print()`-Debug, toter Sprach-Fallback) fliegt raus;
`auto-classify-refs` ~30 Zeilen statt ~85.
**Changes:** Filterkette `md_to_xml` =
`author-notes-to-meta → abstract-to-meta → auto-classify-refs →
html-tables → pandoc-list-table → list-table → versify → classes-to-attr`.
**Reihenfolge kritisch:** `versify` setzt `content-type`;
`classes-to-attr` prependet und muss danach laufen.

**Filter-Inventar (12):**

| Filter | Decision |
|--------|----------|
| author-notes-to-meta, abstract-to-meta | behalten + eingebunden |
| auto-classify-refs (vormals headings-refs-to-meta) | refactored (nur Klassifikation, kein Extract) |
| html-tables, pandoc-list-table, list-table, versify, classes-to-attr | behalten + eingebunden |
| image-markers | behalten (RCB-only, `source_to_md`) |
| ignore-content-abstract | gelöscht |
| pandoc-parallel-tables | offen (kein Production-Einsatz) |
| pprint.lua | behalten (Debug-Library, kein Pipeline-Filter) |

### 2026-04-28: ConTeXt cwd-Wechsel via Subprozess-Option
**Decision:** `Open3.capture3`'s `chdir:`-Argument statt `Dir.chdir` im
Ruby-Prozess.
**Rationale:** Wechselt nur das cwd des ConTeXt-Subprozesses, der Parent
bleibt unberührt — löst das Thread-Safety-Problem mit minimaler Diff,
bestehende relative Pfade bleiben gültig (keine Windows-Pfad-Quirks).

---

## 2026-05 — Validierung, Typografie, Schematron

### 2026-05-19: XML-Validierung via RNG (jing) statt DTD (xmllint)
**Decision:** Phase 18a mit `jing` + JATS-RNG, nicht `xmllint --valid` +
DTD. DOCTYPE wird in einer Temp-Kopie für die Validation gestrippt;
Original bleibt unverändert.
**Rationale:** RNG expressiver als DTD, entkoppelt vom DOCTYPE-Lookup.
`jing` schon installiert, `xmllint` nicht. Jing will den DTD-Pfad auflösen
→ DOCTYPE-Strip in Temp-Kopie als kleinstmögliche Lösung.
**Changes:** `validate_xml_rng`-Step; `CFG['jing_jar']`; `jats-rng/`
committet; DTD-Bundle aufgeräumt.

### 2026-05-19: validate_xml_rng vor xml_final (statt nach xml_publish)
**Decision:** Validierung wandert zwischen `xml_clean` und `xml_final`;
`xml_final[:in]` → `validate_xml_rng[:out]`.
**Rationale:** Konvention `*_final` = Endpunkt einer Teil-Pipeline. Validate
hinter `xml_publish` brach das auf und nötigte explizite Alias-Deps.
Validate-before-final ist fail-fast. RNG akzeptiert ConTeXt-PIs.
**Changes:** `validate_xml_rng` verschoben; `xml_final[:in]` +
`xml_to_output[:in]` umgehängt; 4 Alias-Task-Arrays befreit.

### 2026-05-19: Typografie von Python nach XSLT migrationieren
**Decision:** `md_typo` (Python/pyenv) → `xml_typo` (XSLT/Saxon).
**Rationale:** Python-Dependency vermeiden; Typografie ist
XML-Transformation, passt in die XSLT-Pipeline; läuft nach Validierung,
da nur Textinhalte geändert werden.
**Changes:** `md_typo` entfernt; `xml_typo` zwischen
`validate_xml_schematron` und `xml_final`; `_typography.xsl` erstellt;
Python-Skript gelöscht. Bug-Fixes: Function-Namespace, `text()`-Priority,
korrekte Unicode-Spaces (NNBSP U+202F / NBSP U+00A0).

### 2026-05-20: Keine Re-Validation nach xml_typo
**Decision:** `xml_typo`-Output wird nicht erneut validiert.
**Rationale:** Typo-XSLT modifiziert nur `text()`-Nodes (Identity-Template
+ Override); Element-Struktur/Attribute/DOCTYPE unangetastet.
**Guard:** Wer Typo-Regeln auf Attribute/Element-Generierung/strukturelle
Transforms erweitert, MUSS einen zweiten Validation-Step einbauen.

### 2026-05-20: Typografie-Scope feiner gefasst
**Decision:** `text()`-Template excludet nicht mehr `ancestor::front`
ganz, sondern spezifische Elemente: Namen-Container (`name`,
`string-name`), Identifier (`article-id`, `pub-id`, `issn`, …), URLs
(`email`, `uri`, `ext-link`) + Code-Elemente.
**Rationale:** Pauschaler `<front>`-Ausschluss schloss auch `<abstract>`,
`<article-title>`, `<license-p>` von Typografie aus, obwohl das
Python-Original diese behandelte.

### 2026-05-20: Schematron-Regeln auf tiefstmögliche Cascade-Ebene
**Decision:** Schematron-Regeln gehören aufs Journal-Level, nicht aufs
Publisher-Level. Multi-Validation-Mechanismus (alle `.sch` additiv) erst
gebaut, wenn ein zweites Journal eigene Regeln braucht.
**Changes:** `jndf-basis.sch` → `<journal>/_assets/schematron/`.

### 2026-05-20: Schematron Multi-Validation via generated wrapper
**Decision:** `validate_xml_schematron` aggregiert alle `.sch` via
generiertem `_combined.sch`-Wrapper (ISO-2025-`<sch:extends href="…"/>`);
SchXslt2 1.10+ resolved extends bei der Transpile. Eine Invocation, ein
Report.
**Rationale:** Statt n×Saxon-Aufrufe + n SVRLs + Ruby-Aggregation nativ
in Schematron.
**Convention:** `.sch`-Files heißen `rules-<level>.sch`; `_*.sch` =
Prefix-Reserve für generated Files.

### 2026-05-19: JATS-DTD bleibt im Repo
**Decision:** "JATS-DTD auslagern" (Phase 23) zum Cleanup heruntergestuft —
DTD-Bundle bleibt unter `_assets/jats-dtd/`.
**Rationale:** Roadmap-Schätzung 74 MB war falsch — tatsächlich 1.9 MB.
Auslager-Mechanismus lohnt sich nicht. DTD wird von Saxons Katalog für
Entity-Auflösung im `xml_clean`-Step gebraucht.

### 2026-05-19: xml_to_zip als Reproduzierbarkeits-Bundle
**Decision:** Phase 19 als self-contained Bundle für OJS-XML-Upload, nicht
als OJS-Import-Format. Inhalt: XML + Web-Bilder flach + Originale in
`original-images/`.
**Rationale:** Use Case "XML allein ist nutzlos, Empfänger kommt nicht an
Bilder". PDF/HTML gehören nicht rein. Tool: Info-ZIP CLI (kein Gem-Dep).

### 2026-05-19: Phase 21a (Image specific-use) aufgeschoben
**Decision:** JATS `specific-use="print"/"online"`-Bildvarianten nicht
bauen bis konkreter Print-Use-Case.
**Rationale:** PDFs werden in der Praxis online konsumiert; niemand druckt
für den Verlag. Zwei Rendering-Ziele ohne konsumiertes zweites =
Over-Engineering. Trigger: Druckprodukt/Repro-Bundle.

### 2026-05-20: Image-Pipeline nimmt flat layout an
**Decision:** `convert_images`/`images_to_output`/`xml_to_zip` nutzen
`File.basename` — kein Subdir-Support.
**Rationale:** Bilder flach unter `source/images/<datei>`. Subdir-Support =
Komplexität ohne Use-Case (YAGNI).
**Guard:** Bei künftigen Subdirs: Target-Naming auf vollen `rel_path` +
Kollisions-Detection.

### 2026-05-20: aff/@id-Strip mit präzisem Predicate-Match
**Decision:** `aff`-Strip von `match="aff"` auf
`match="aff[@id='aff-' or @id='']"` verengt.
**Rationale:** Pauschal-Strip war zu aggressiv — würde künftige Template-
Erweiterungen mit YAML-`id`-Feldern still entfernen und xref-Verlinkung
kaputt machen. Legitime IDs bleiben byte-identisch.

### 2026-05-20: Keine Pre-Flight-Checks für Tool-Pfade
**Decision:** Tool-Verfügbarkeit wird nicht vor Task-Start geprüft.
Fehlt ein Tool, schlägt der Task mit der Tool-eigenen Fehlermeldung fehl
(let-it-crash).
**Rationale:** Existing Diagnose ist ausreichend; Aufwand/Nutzen für den
~1×/Jahr-Fall "mehrere Tools fehlen gleichzeitig" spricht für
let-it-crash.

### 2026-05-20: Phase 6 in drei Etappen
**Decision:** (1) Unit-Tests für rcb-Kern ✅, (2) manuelle Validation mit
echtem Artikel, (3) Integration-Tests erst nach (2).
**Rationale:** Pipeline ändert sich noch (Pandoc-Update, Phase 17, ggf.
DSL) — Integration-Tests jetzt zementieren würde Test-Updates triggern.
Core-Unit-Tests sind stabil (Cascade-Modell nicht in Bewegung).
**Trigger für (3):** Nach Pandoc-Update + Phase 17.

---

## 2026-06–07 — XProc-Migration (Phase 20a)

### 2026-06-25: Phase 20 weiter mit Morgana, Calabash zurückgestellt
**Decision:** XProc-Migration baut vorerst ausschließlich auf Morgana; die
offene Calabash-Frage blockiert nicht.
**Rationale:** Morgana-Suppress für DTD-Default-Expansion verifiziert
(`mox:expand-default-attributes=false()` am `<p:load>`). Für Calabash fehlt
das Äquivalent. Portabilitäts-Kosten gering: nur die `mox:`-Map ist
Morgana-spezifisch und isoliert am Load-Step.

### 2026-06-25: 20a-Architektur korrigiert (Auflösung statt Entry)
**Decision:** 20a-Ziel ist **nicht** ein `cleanup.xsl`-Entry mit
`xsl:import`, sondern die **Auflösung** von `cleanup.xsl`: jedes Modul
wird ein eigener `p:xslt`-Step; `cleanup.xsl` schrumpft pro Extraktion und
wird am Ende gelöscht.
**Rationale:** `_sections.xsl` war bereits eigener Step — eine
Include-in-Entry-Vision würde diesen Präzedenz brechen. Serialisierung
wandert nach `p:output serialization=…` (entkoppelt von Step-Reihenfolge).
**Anchor-Default aufgeschoben:** damit 20a byte-identisch bleibt und die
Semantik-Änderung separat verifizierbar ist.

### 2026-06-26: Migrations-Gate auf semantische Parität umdefiniert
**Decision:** "byte-identisch zum heutigen xml_clean-Output" wird
**fallengelassen**. Gate = **semantische Korrektheit**.
**Rationale:** Die zwei verbleibenden Differenzen sind keine
Semantik-Differenzen: (a) Serialisierung — Morgana `p:output` formatiert
DOCTYPE/Attribute anders als Saxon `xsl:output` (einzeilig vs.
mehrzeilig), InfoSatz identisch; (b) `generate-id()` pro-Transformation
nicht portabel (`d1e`- vs `d2e`-Prefix), Artefakt. Sandbox-gegen-Sandbox
`fc /b` bleibt als Regression-Test intakt.

### 2026-06-26: 20a abgeschlossen — Module extrahiert, `cleanup.xsl` gelöscht
**Decision:** Restliche `cleanup.xsl`-Blöcke als eigene `p:xslt`-Module
(`_back-moves`/`_sections`/`_figures`/`_tables`/`_blocks`); `cleanup.xsl`
gelöscht. Drei kleine Strips als **XProc-Primitive** (`p:unwrap`/
`p:delete`/`p:viewport`), nicht als XSLT.
**Rationale:** Große Content-Transforms bleiben XSLT-Steps; kleine Strips
zeigen XProc-native Primitive. PI/identity/article-Templates fallen via
`xsl:mode on-no-match="shallow-copy"` der Module. Bewiesen durch Case
`00-pi-survival`.
**Label-in-moved-content-Fix:** Reihenfolge in `cleanup.xpl` geflippt —
`_back-moves.xsl` läuft **vor** `_sections.xsl` (ref-list/app-secs am
Body-Ende werden vor dem Nummerieren entfernt).
**Verifiziert:** `tests.bat` 14/0.

### 2026-07-03: Anchor-Default für `boxed-text` (Prototyp)
**Decision:** Aufgeschobene Anchor-Default-Normalisierung als eigener
`_anchor-default.xsl`-Step — schreibt `position="anchor"` auf
`boxed-text` ohne `@position` (idempotent). Läuft nach `_blocks`, vor den
Strips. Scope nur `boxed-text` (Prototyp).
**Rationale:** JATS-Default für `@position` ist `float`; Suppress
verhindert das Inflaten → "kein `@position`" bedeutet implizit *anchored*.
Der Step macht es explizit. Nach `_blocks`/`_tables`, weil Wrapper, die dort
gestrippt/umgewandelt werden, fälschlich ein `anchor` bekämen.
**Verifiziert:** `tests.bat` 15/0.

### 2026-07-08: XProc-Cleanup-Pipeline nach Production portiert
**Decision:** In der Sandbox (`experiments/xproc-cleanup/`) entwickelte
Pipeline wird nach Production portiert: `cleanup.xpl` + sechs `.xsl`-Module
per `git mv` nach `_assets/xproc/`; `xml_clean`-Step auf Morgana/`cleanup.xpl`
umgewired; monolithische `cleanup.xsl` gelöscht. Sandbox → reine
Test-Harness (`tests.bat` referenziert Production-`.xpl`).

### 2026-07-08: `nonumheadings` verdrahtet — beide Seiten jointly aus einem CFG-Flag
**Decision:** `nonumheadings` (Section-Heading-Nummerierung abschalten) von
"deklariert aber ungesetzt" auf "verdrahtet" gehoben. **Ein**
`CFG['nonumheadings']` (Default `false`) treibt XSLT *und* ConTeXt jointly.
**Rationale:** Legacy-Makefile gab die Variable an Saxon; ConTeXt-Seite
wurde dort manuell über separate `context-mode`-Variable gefahren
("doppelt angeben, nicht elegant"). RCB ersetzt die Doppel-Spec durch ein
Flag. Touch-Points: XSLT-Seite (`_sections.xsl` überspringen → keine
`<label>`-Nummern); ConTeXt-Seite (`--mode=…,nonumheadings` aktiviert
`\startmode[nonumheadings]`).
**Nuance:** Figure/Table-Labels unangetastet (nur Section-Numbering).
**Caveat:** Flag-Wechsel triggert keinen Rake-Rebuild (Cmd-String kein
file-task-Dep) → Source `touch` oder `clean_build`.

---

## 2026-08 — ConTeXt-Modularisierung, Standalone-Fixes, Pandoc-Update

### 2026-08-24: ConTeXt `layout.tex` in 21 Module modularisiert (Phase 5)
**Decision:** `layout.tex` (~873 Zeilen) → 21 `\environment`-Module;
Driver wird zum dünnen Orchester (21 bare `\environment[_<modul>]`-Aufrufe).
Namens-Schema: `_layout_doc_*` (12 generelle Settings) /
`_layout_element_*` (9 Content-Elemente), namespace `layout`. Override =
reines **Ersetzen** auf Modul-Granularität (gleichnamiges `_modul.tex` auf
tieferer Ebene gewinnt per `scan_assets` last-wins).
**Rationale:** Pro-Journal/pro-Artikel-Anpassung war bisher nur als
ganzer-Datei-Override möglich (journal_2 spiegelte den kompletten
Monolithen). Modul-Granularität: ein Journal überschreibt nur z.B.
`_layout_doc_fonts`, ohne den Rest zu duplizieren. ConTeXt löst
`\environment` relativ zum **cwd** auf (empirisch 2026-07-10) — Driver
deklariert Pfad per `\usepath`. Stilles No-Op bei nicht existierender Datei
macht Driver↔Datei-Cross-Check zur verlässlichen Prüfung.
**Naming-Entscheidungen:** `_layout_doc_*`/`_layout_element_*` über
3-Tier-`_settings_*` und `_misc` (Junk-Drawer). `_layout_doc_legacy` als
status-ge scopetes dormant-Referenz-Modul. Footer-Info + Pagenumbering
zusammengeführt in `_layout_doc_page_header_footer`. flow + modes in einem
Modul (`_layout_doc_flow`). `doiafterauthor` entfernt (repo-weit nie
referenziert).
**journal_2-Override-Demo:** 876-Zeilen-Monolith-Override → einzelnes
`_layout_doc_paragraph.tex`-Modul (beweist Modul-Override end-to-end).
**jats.tex zurückgestellt:** Per-Element-Override braucht evtl. feinere
Granularität (ConTeXt-XML-Override-System erst klären).
**Verification:** Cross-Check 21/21, `xml_to_pdf_test` grün, content-neutral.
Gate = "build green + inhaltlich identisch" (ConTeXt-PDF nicht
byte-deterministisch — Timestamp+UUID in XMP/Info).

### 2026-08-24: Standalone Pipeline-Tasks self-sufficient nach `clean_build`
**Decision:** Drei Gaps, die standalone Task-Aufrufe nach `clean_build`
brachen und von `build_all` maskiert wurden, werden geschlossen — ohne
`:setup_build`/`:prepare_assets` als Krücke. Jeder Pipeline-File-Task wird
selbstgenügend.
**Gaps & Fixes:**
1. **mkdir-Gap:** ~19 Pipeline-File-Tasks legten ihr Output-Verzeichnis
   nicht selbst an → `mkdir_p(File.dirname(t.name))` am Block-Anfang.
2. **Asset-Staging-Gap:** Catalog/RNG-resolvierende Tasks dependierten nur
   auf ihrem primären File, nicht dem Asset-Baum (`xml_clean` braucht
   ganzen `jats-dtd/`, `validate_xml_rng` ganzen `jats-rng/`) →
   Load-Zeit Asset-Closure-Deps.
3. **Schematron-Skip-Gap:** `validate_xml_schematron` raise-te hart bei
   leerem `.sch`-Set (Journal ohne eigene Regeln ist legitim) → Passthrough
   + `RCB.warn`.
**Diagnose-Heuristik:** standalone nach `clean_build` + Task liefert Success
aber keinen Output → fehlende Asset-Closure.

### 2026-08-28: Pandoc-Update auf master gemerged (3.1.2 → 3.10.2)
**Decision:** Pandoc 3.1.2→3.10.2, Binary-Pinning via `CFG['pandoc_cmd']`,
JATS-Template-Rebase auf den 3.10.2-baked-in-Partial + 3 JNDF-Mods
re-applied. Merge 213e8f2.
**Dep-Wiring verifiziert:** `md_to_xml` deklariert Template + Lua-Filter +
Metadata als file-task-Deps → Template-Rebase triggert XML-Rebuild;
inkrementelle Builds lügen nicht.
**Validation (Clean-Rebuild am Produktionsartikel jndf-2026-3-necker):**
Komplette Pipeline grün; ConTeXt-Log sauber; User-Augenschein HTML/PDF "sieht
gut aus".
**Scope:** Post-Merge-Sanity, NICHT der RCB-vs-Legacy-Makefile-Comparison
(bleibt offen, Trigger s. Phase 6).

### 2026-08-28: Image-Manual-Override (`images-web/`)
**Decision:** Analog zum MD-Override bekommt die Image-Pipeline einen
Override: eine vorbereitete Web-Bild-Version in `source/images-web/`
überspringt die automatische ImageMagick-Konversion für diese Datei.
**Convention:** `source/images/` = Originale (auto-konvertiert);
`source/images-web/` = vorbereitete Web-Bilder (Override, 1:1 kopiert).
`images-web` mit Bindestrich matcht das Build-Verzeichnis `.build/images-web/`.
**Matching:** pro Bild wird das Target berechnet (TIFF→JPG-Rename, sonst
Basename); existiert `images-web/<target>` im Manifest → Copy-Task statt
Convert-Task.
**Stale-Check:** analog MD-Override — Original neuer als Override →
`RCB.warn` mit STALE OVERRIDE. Kein Compare-File (Bilder nicht
text-comparbar).
**Manifest-Integration:** `scan_source` walkt `source/` rekursiv, also
erscheint `source/images-web/photo.jpg` natürlich als Key `images-web/photo.jpg`.

### 2026-08-28: Plain-Text-Referenzen für Crossref/OJS (`xml_to_refs`)
**Decision:** Neuer Pipeline-Step `xml_to_refs` + `refs_to_output`
extrahiert pro Artikel die `<ref>`-Liste als reinen Text (eine Referenz pro
Zeile) für den Crossref-Deposit/OJS-Upload. Output:
`output/refs/<basename>-references.txt`, in `build_publish` verdrahtet.
**XSLT `jats2refs.xsl`** (`method="text"`): `//ref-list/ref[mixed-citation]`
→ `normalize-space(mixed-citation)`. `<italic>` fällt über text-Methode weg.
Keine Ref-Nummer, kein Sektionstitel. Mehrere ref-lists flach in
Dokumentreihenfolge. Siglen inkludiert (label-frei, da `mixed-citation`
selektiert wird, nicht das `ref`-Ganze). Leerer Artikel → 0-Byte-Datei.
**Caveat (ext-link):** `normalize-space()` nimmt den Link-Text, nicht
`xlink:href` — in den Daten ist der Link-Text die URL selbst.

### 2026-08-28: Bibliography Handling Review abgeschlossen (Phase 25)
**Decision:** Refs-Handling nach Pandoc-Update + Phase 25 angeschaut.
Layering-Kette `auto-classify-refs.lua` → `classes-to-attr.lua` →
`_back-moves.xsl` ist **bewusst gewachsen** — löst das Mehrebenen-Problem
(Quellen + Sekundärliteratur + Siglen), das der ältere direkte
Überschrift→`ref-list`-Filter nicht abdeckte. **Keine Vereinfachung möglich
ohne Rücknahme in den Broken-Zustand.** CSL bewusst nicht gewollt ("aktuelles
Setup reicht, kein CSL im Moment, eventuell später") — kein Blocker.
**Dead-Code-Template entfernt:** `<xsl:template match="ref-list">` in
`_back-moves.xsl` — Überbleibsel vom gedroppten `headings-refs-to-meta`-Filter,
wrappte ein präexistentes `<ref-list>`, das in der aktuellen Pipeline nie als
Input existiert. Entfernt, byte-identischer Output.

### 2026-08-28: Subtitle-Rendering in HTML + PDF (Template-Followup 1)
**Decision:** Erster Folge-Task nach Pandoc-Template-Rebase: `<subtitle>`
aus JATS `title-group` wird in **beiden** Renderern sichtbar (vorher nur
`article-title` gelesen, `<subtitle>` unsichtbar).
**Renderer-Änderungen (jeweils nach `article-title`):**
- **HTML** (`jats2html.xsl`): `<p class="subtitle">` bei vorhandenem
  `title-group/subtitle` (`.node()`-apply, Inline-Markup erhalten).
- **PDF** (`jats.tex` + `_layout_doc_flow.tex`): neues
  `\xmlsetsetup …subtitle` (flush-only) + `subtitle=`-Documentvariable +
  `\startsetups placesubtitle` (mode-aware `\tfa`/`\tf`), verdrahtet im
  `\setuphead[title] after=`. Idempotent via `\doifnot{subtitle}{}`.
**Demo-Nutzung:** `dhr-2026-001-musterfrau/metadata.yaml` mit `subtitle:`.
**Offen (Folgetask 2):** Rezensionen — besprochenes Werk als
`<product>`/`<related-object>`, Angabe aus dem Titel raus.

### 2026-08-31: Alle externen Tools pfad-konfigurierbar (CFG `*_cmd`)
**Decision:** Alle fünf verbleibenden hartcodierten Tool-Aufrufe in
`pub/rcb.rake` auf CFG-Keys umstellen: `morgana`, `context`, `zip`,
`java`, `transform` (Saxon-CLI) → `CFG['xproc_cmd']`/
`CFG['context_cmd']`/`CFG['zip_cmd']`/`CFG['java_cmd']`/
`CFG['xslt_cmd']`, analog zum bestehenden `pandoc_cmd`-Muster mit
bare Default + ENV-Fallback (`RCB_XPROC_CMD` usw.). Der XProc-Runner
(Default: Morgana) und der XSLT-Runner (Default: Saxons `transform`)
sind **funktionsbenannt**, die übrigen toolbenannt: der Key benennt,
was der Schritt tut (XProc/XSLT anwenden) — passt auch für einen
künftigen anderen Prozessor (Calabash, Phase 20c). Caveat: die
Aufruf-Flags in `rcb.rake` bleiben tool-spezifisch (Morganas
`-catalogs=`/`-option:`, Saxons `-xsl:`/`-catalog:`) — der Name ist
Intent, keine Portabilitätsgarantie.
**Rationale:** Clone-freundlichkeit: kein Tool muss auf PATH liegen —
pinned Versionen (z. B. Pandoc 3.10.2) oder absolute Pfade sind pro
Maschine über `rcb.config.local.rb` bzw. ENV setzbar, ohne rcb.rake zu
editieren. Vorher waren nur Pandoc/ImageMagick + JAR/XSL-Pfade
konfigurierbar; die fünf restlichen waren bare Literale (gleiche
PATH-Risiken). Damit ist jetzt **jedes** externe Tool einheitlich
konfigurierbar. `zip` rückte dabei zusätzlich ins idiomatische
Task-Hash-Muster (`xml_to_zip[:tool]` statt Inline-Literal); die beiden
`java`-Literale in `validate_xml_schematron` (Transpile + Validation)
waren zuvor am Hash-Key vorbei direkt in den cmd-Arrays.
**Changes:** `pub/rcb.config.rb` (+5 Keys),
`pub/rcb.config.local.example.rb` + `docs/setup.md` ergänzt
(ENV-Liste, Tool-Tabelle, Beispiele). Verifikation: kaltes
`build_all` auf dem Demo-Artikel (`jds-2026-001-mustermann`)
vollständig grün (xproc/java/xslt/context);
`xml_to_zip` separat mit temporärem Testbild verifiziert (Demo-Artikel
hat keine Bilder — Task ist load-zeit-gated), danach Rückbau.

### 2026-08-29: Catalog-DOCTYPE entfernt (xml_typo/Saxon-Catalog-Bug)
**Decision:** DOCTYPE aus der Catalog-Datei
`pub/_assets/jats-dtd/catalog-jats-v1-2-no-base.xml` entfernen.
**Rationale:** Die Catalog trug eine DOCTYPE, die die OASIS-Catalog-DTD
über's Netz referenzierte (`http://www.oasis-open.org/…/catalog.dtd`).
Saxons Apache-Catalog-Resolver parst die Datei per SAX; der Parser versucht
die DOCTYPE-SYSTEM-id zu holen → oasis-open.org redirectet http→https →
der Resolver-URL-Handler kann kein `https` → `unknown protocol: https`
→ Catalog-Parsing bricht ab → JATS-DTD (`JATS-publishing1.dtd`) wird nicht
aufgelöst → alle Saxon-Schritte mit `-catalog:` scheitern
(xml_typo, xml_to_refs, xml_to_html, xml_to_html_test). Die DOCTYPE ist
rein deklarativ (Catalog braucht keine DTD zum Parsen), Entfernen ist
verlustfrei. Gleiche Fehlerklasse wie die DOCTYPE-Strips in
`validate_xml_rng` (2026-05-19) und im `xml_to_html`-Bereich — nur dass
sie hier die Catalog-Datei selbst, nicht die Inhalts-XML betraf.
**Changes:** Einzeilige Quelländerung an der Catalog-Datei (DOCTYPE
durch erklärenden Kommentar ersetzt). Kaltes `build_all` auf dem
Demo-Artikel (`jds-2026-001-mustermann`) danach vollständig grün.

### 2026-08-31: Kleine Lücken geschlossen (Post-Produktivreife-Sweep)
**Decision:** Repo-Sweep nach Produktivreife-Check: keine dringenden
Blocker, aber fünf kleine Lücken schließen. (1) Stale CLI-Hinweise
(`rvw run rcb list` → `rcb-dev list`; `rcb extract_metadata` → `rcb-dev`)
und Kommentarpfad (`docs/user/article-workflow.md`). (2) Toten
`when 'xml'`-Branch in `extract_metadata` entfernt — referenzierte das
nie existierende Template `metadata-extract-xml.txt` und einen
Dateinamen, den die Pipeline nie schreibt; `source_format = 'xml'`
fällt jetzt auf den klaren else-Raise. (3) basename-Guard: neuer
`require_article`-Task, der an allen Pipeline-Alias-Tasks als erstes
Prerequisite hängt und fail-fast raised, wenn `CFG['basename']` fehlt
(Aufruf von Journal-/Publisher-Ebene), statt `nil` in file-task-Namen
zu interpolieren. (4) `load_manifest`-Test auf echte tmp-Fixture
umgebaut (statt still-skipendem Verweis auf nicht existierendes
`publisher/.build/`). (5) `image_tool` bekommt als letzter Tool-Key den
`RCB_IMAGE_TOOL`-ENV-Fallback; Beispiel-Config um Behavior-Flags
ergänzt.
**Rationale:** Zu (3): Load-Zeit-Raise mit Whitelist geht nicht —
`pub/rcb.rake` lädt vor den Journal-/Volume-Rakefiles und kennt deren
Custom-Tasks (`volume_info`, `full_article_info`) nicht; ein
Prerequisite-Guard läuft vor dem file-task-Chain, greift nur bei
tatsächlich angeforderten Pipeline-Tasks und lässt Custom-Tasks
unberührt. Zu (2): XML-Source ist ohnehin aufgeschoben (Single-Entry
by design, Memory `project_pipeline_entry_model.md`).
**Changes:** `pub/rcb.rake`, `rcb/test/test_rcb.rb`,
`pub/rcb.config.rb`, `pub/rcb.config.local.example.rb`, `docs/setup.md`.
Nicht gewählt und stattdessen als Roadmap-Nebeneinträge gesichert:
ConTeXt-Layout-TODOs (Ed./Hrsg., Tabulate-Breite) + RTL-Alternative in
`jats2html.xsl`. Verifikation: `rake test` 16 runs / 48 assertions /
0 skips (load_manifest läuft jetzt); Guard negativ von `pub/` (klare
Raise-Meldung) und positiv am Demo-Artikel (`build_all` grün).

---

## 2026-09 — Start Resolution, Template-Metadaten, Demo-Typografie

### 2026-09-10: Buildable-Start via `resolve_start` (Auto-Relokation)
**Decision:** rcb relokationiert vor dem Cascade-Walk zum nächsten
buildbaren Verzeichnis, wenn das cwd keines ist. Buildable = enthält
mindestens eine Per-Level-Datei (`rcb.rake`, `rcb.config.rb`,
`metadata.yaml`, als `PER_LEVEL_FILES`-Konstante). Neue Methode
`resolve_start(cwd)` liefert `[root, start_dir]` und trägt alle
Guards; `find_cascade(start_dir, root)` ist danach ein reiner Walker
ohne `exit`, Signatur von 1 auf 2 Argumente geändert, Rückgabe von
`[root, rakefiles, cascade_dirs]` auf `[rakefiles, cascade_dirs]`
verkleinert. `run` macht das `Dir.chdir` + Hinweiszeile
`→ running in <dir>` bevor irgendetwas Relatives aufgelöst oder
geschrieben wird.
**Rationale:** Problem: `rcb` aus einem Nicht-Ebenen-Ordner (z.B.
Artikel-`source/`) lief heute *nicht* auf einen Fehler, sondern
lieferte eine plausible Task-Liste (Exit 0) und schrieb `.build/`
inkl. Manifest ins falsche Verzeichnis — alle relativen Task-Pfade
hätten gegen das falsche cwd aufgelöst. Der `.rcbroot`-Guard griff
nicht, weil das Root ja oberhalb liegt. Kriterium bewusst *nicht*
`metadata.yaml` allein (das wäre Pipeline-Wissen — andere Pipelines
oder Volume-Builds könnten anderes brauchen) und *nicht* `rcb.rake`
allein (spec: pro Ebene optional), sondern das generische
„trägt irgendetwas zur Kaskade bei". Schichten-Trennung: Das Gem
entscheidet *wo* gebaut wird (Struktur), die Pipeline *was*
(`require_article` bleibt der semantische Guard — von Journal- oder
Publisher-Ebene aus scheitert `build_all` weiterhin sauber). Kein
Fallback aufs Root bei beitragslosem Baum bis hinauf zum `.rcbroot`
— dann ist die Struktur kaputt, Fehlermeldung statt Vermutung
(stilistisch konsistent mit dem bestehenden `.rcbroot`-Guard).
**Changes:** `rcb/lib/rcb.rb` (`PER_LEVEL_FILES`, `resolve_start`,
`find_cascade`-Refaktorierung, `run`-Verdrahtung), `rcb/test/
test_rcb.rb` (5 neue `resolve_start`-Tests, 2 `find_cascade`-Tests
an neue Signatur angepasst), `docs/specs/core.md` (neuer Abschnitt
„Start Resolution", Per-Level-Files um Buildable-Rolle ergänzt,
Zeilen-Referenzen aktualisiert). TDD: Spec → rot (7) → grün.
Verifikation: `rake test` 20 runs / 55 assertions / 0 failures;
Smoke: `rcb-dev list` aus Artikel-`source/` relokationiert mit
Hinweis und hinterlässt kein `.build/`; von der Artikelebene No-op
(keine Zeile); von `demoverlag/` Sprung nach `pub/` (219 Tasks);
außerhalb: bestehender „Not in an RCB project"-Fehler, Exit 1.
Gem-Version 0.1.0 → 0.2.0 (neues Feature + `find_cascade`-
Signaturbruch; `rcb`-Aufrufe gegen das installierte Gem zeigten
vorher die alte Version — Relokation greift erst nach `gem build` +
`gem install`).

### 2026-09-28: ConTeXt-Journalname aus Metadaten statt hardcoded
**Decision:** Die ConTeXt-Templates holen den Journalnamen aus dem
JATS-`<journal-meta>` statt ihn hart zu codieren. `jats.tex`
registriert `journal-meta` (neues Setup `xml:journal-meta`) und füllt
`\documentvariable{journal-title}` aus `<journal-title>` sowie
`\documentvariable{journal-abbrev}` aus `<abbrev-journal-title>`.
Der Titelblock (`journalinfostitle`) zeigt den vollen Namen, die
Footer-Variante ver2 die Kurzform; ver1 (unbenutzt) mitgefixt.
**Rationale:** Der Name stand an drei Stellen hart in den Layouts,
obwohl er via Metadaten-Layering (pub → Journal → Volume → Artikel)
längst bis ins JATS-XML fließt — `jats2html.xsl` liest ihn dort
schon, ConTeXt übersprang `journal-meta` mangels Registrierung. Ein
anderes Journal (jds, dhr) hätte falsch betitelte PDFs erzeugt.
Kurzform im Footer bewusst aus `abbrev-title` (Platzgründe,
Kürzel-Design); kein TeX-Fallback bei fehlendem `abbrev-title`, da
alle Layer es setzen.
**Changes:** `pub/_assets/context/jats.tex` (Registrierung +
`xml:journal-meta`-Setup, ohne `\xmlflush` — daraus wird nichts
gerendert, anders als `article-meta`, wo der Flush die
`contrib`-Setups für die `\AuthorList` triggert),
`_layout_doc_flow.tex:164`, `_layout_doc_page_header_footer.tex:17,24`.
Verifikation: jds-Demo-Build zeigt „Journal of Demo Studies" statt
„Judaica: Neue digitale Folge". Hinweis: `footer=chapterfooter`
bleibt in beiden Modi auskommentiert — der Footer läuft aktuell
nicht mit, zieht bei Aktivierung aber automatisch die Kurzform.

### 2026-09-28: Demo-Typografie auf gebindete Fonts, Publisher-Ebenen-Shadowing
**Decision:** Die Demoverlage bekommt eine eigene Font-Ebene:
`demoverlag/_assets/context/_layout_doc_fonts.tex` definiert die
Schrift komplett aus ConTeXt-gebindeten Fonts (TeX Gyre Pagella rm /
Heros ss / LM Math mm / Gyre Cursor tt), Default-Style rm
(Pagella-Body). dhr überschattet per vollständiger Kopie mit
`\setupbodyfont[mainface,ss,11pt]` (Heros-Body — idiomatischer
Stil-Switch statt rm-Redefinition, weil die rm-Fallbacks bei
ss-Body ohnehin nicht griffen) plus eigenem
`_layout_doc_paragraph.tex` (Blockabsätze: `\setupindenting[never]`
+ `\setupwhitespace[medium]`). jds erbt die Demoverlag-Ebene
unverändert: Pagella-Body + Baseline-Einzug. Demo-Rezensionstitel
vereinfacht.
**Rationale:** Demo vs. Produktion sauber trennen: die Baseline
(Cardo/Myriad/SBL-Fallbacks, lokal installierte Fonts) bleibt der
JNDF-Produktion vorbehalten; die Demo läuft auf jedem ConTeXt ohne
Installation (TeX Gyre). Der harte jds/dhr-Kontrast zeigt die
Multi-Journal-Fähigkeit: Serif+Indent (Pagella) vs.
Grotesk+Blockabsätze (Heros). Skript-Fallbacks (Hebräisch etc.)
bewusst raus — kein Demo-Content. Shadowing ersetzt ganze Dateien,
deshalb vollständige Kopie auf dhr-Ebene (einziger Unterschied: ss
im `\setupbodyfont`).
**Changes:** Neu `demoverlag/_assets/context/_layout_doc_fonts.tex`
und `dhr/_assets/context/_layout_doc_paragraph.tex`; `dhr/.../
_layout_doc_fonts.tex` wird ss-Variante der Demoverlag-Datei; Demo-
Metadaten (Titel). `demoverlag/` braucht dafür keine Per-Level-Datei:
`find_cascade` nimmt alle Verzeichnisse im Pfad in `cascade_dirs`
auf (rcb.rb:91), `scan_assets` liest `_assets` je Ebene — last
wins. Verifikation: Builds beider Demo-Artikel (User) — jds
Pagella+Indent, dhr Heros+Blockabsätze, beide grün.

---

## 2026-12 — JUDAICA-Transfer (A1)

### 2026-12-04: Rezensions-`<product>` — Angabe abgeleitet aus dem Titel, self-gating
**Decision:** Die bibliografische Angabe des besprochenen Werks wird
maschinenlesbar als `<product>` in article-meta (RNG-Position: nach
volume/page-Nummern, vor history/permissions) geführt, ohne Doppel-
Tippung und ohne Render-Redundanz. Single Entry bleibt: die kompakte
Angabe „Autor. *Werk-Titel*. Verlag, Jahr." (ab 2027 ohne ISBN/Preis/
Seiten) wird wie bisher als `title:` eingetragen. Zwei Wege zum
`<product>`: (a) **Ableitung** aus `$title$` im Pandoc-Template, opt-in
per Kaskaden-Flag `product_from_title: true` (Volume-/Journal-Ebene) und
Typ-Gate `article.type ∈ {book-review, review-essay}` — das Gate wird in
`prepare_metadata` zu `product_from_title_active` aufgelöst (pandoc
kann `article.type` nicht per Wert testen); (b) **explizit** via
`# product`-Heading im Manuskript (Adaption von abstract-to-meta.lua,
`product-to-meta.lua`: EIN Heading, ein Absatz je Werk →
`pandoc.MetaInlines`), das die Ableitung ersetzt.
**Rationale:** `<product>` ist im JATS-1.2-Publishing-Modell ein Inline-
Wrapper (`zeroOrMore(text | product-elements)`), Prosaausdruck inkl.
Kursiv also legal — kein Feld-Schema nötig; Rich-Tagging (person-group/
isbn/size …) ist Tag-Library-1.4-Empfehlung und bräuchte die 1.2→1.4-
Migration → Backlog. Rendern folgt dem Prinzip self-gating: Annotation
im XProc-Cleanup (`_product-display.xsl`, neuer p:xslt-Step nach
_anchor-default): je `<product>` Textvergleich gegen article-title —
abweichend → `@specific-use="display"` (Erste) / `"display-further"`
(weitere; separates Marker-Wert-Paar macht den "Rez.-von"-Prefix
statisch setzbar ohne Trailing-Stripping im Documentvar) — identisch
(inkl. Ableitung) bleibt unmarkiert und wird in beiden Renderern
keinesfalls gerendert. Beide Renderer konsumieren nur das Marker-
Attribut; im JATS bleiben es getrennte `<product>`-Elemente, der Merge
zum EINEN Block ("Rez. von: A; B") passiert im Render. Schematron-Gurt
`product-only-in-reviews` (jndf + jds/dhr) sichert das Typ-Gate ab.
Kein Stolperfall: abgeleitetes `<product>` wächst mit dem Titel mit;
der Block erscheint nur bei explizitem Heading (dort ist Divergenz
gewollt). JNDF-2026 bleibt im alten Modell: kein Flag → kein
`<product>` → byte-identische Builds; Umstieg 2027 je Volume (roadmap).
**Changes:** `pub/_assets/pandoc-lua-filters/product-to-meta.lua` (neu),
`rcb.rake` (filter-Wiring, prepare_metadata-Gate, xproc_modules),
`pub/_assets/xproc/_product-display.xsl` (neu) + `cleanup.xpl` (Step),
`article.jats_publishing` (product-Block +
Ableitungs-Branch), `jats2html.xsl` (reviewed-work-Block),
`jats.tex` (product-display-Documentvar + 2 Setups),
`_layout_doc_flow.tex` (Labeltexte rezvon, placeproduct, beide
after=-Chains), Schematron ×3. Demo: jds journal `product_from_title:
true` + Titel als Angabe (Ableitungsfall, ungerendert); dhr MD-Override
mit 2-Werke-Heading (gemergter Block "Rez. von: A; B"). Verifikation:
jds- und dhr-Builds grün (RNG+Schematron) mit Annotation korrekt
(display/display-further), HTML `p.reviewed-work` nach Titeln,
PDF-Block 9pt nach Titel/Subtitle mit Separator und kursiv; jndf-2026-18
clean_rebuild mit byte-identischem 99-xml-final (md5). Schematron-
Negativtest: research-article+`<product>`-Tamper → failed-assert
(product-only-in-reviews). Unterwegs gefixt: `${it}` mit MetaBlocks
wrappete `<p>` um die Angabe → RNG-Bruch beim ersten dhr-Durchlauf;
Angabe jetzt als Inlines (MetaInlines) gesammelt. Konvention
dokumentiert in `pub/docs/user/article-workflow.md`. **Nachsteuerung
2026-12-04 (User):** Ableitung umgestellt auf **DEFAULT AKTIV** —
Opt-in-Flag („Volumes ohne Flag bauen ohne `<product>`") hatte den
Fehler, dass auch nachgereichte 2026-Rezensionen im Alten Modell
hingeblichen. Jetzt: Review-Typen leiten immer ab; `product_from_title:
false` als Kaskaden-Opt-out. Keine Ausnahme-Schalter für publizierte
2026-Artikel (Rebuilds gewinnen das neue, korrekte, ungerenderte
`<product>`); review-essay ohne Headings gilt als Konventionsverstoß —
keine Code-Sonderbehandlung dafür. jds-Flag-Zeile entfernt (inherited). Nachschau aus der
Demo: „2026.; Erika" hässlich — **Interpunktions-Konvention**:
product-Absätze ohne Schlusse-Punkt tippen, Renderer setzt `; ` +
Schluss-Punkt am Block-Ende (title behält seinen Punkt als
eigenständige Zeile); implementiert in placeproduct (Suffix `.`)
+ jats2html (Text-Knoten nach dem Join), dhr-Demo entsprechend. Der
Serializer-Umbruch in Mixed-Content (Saxon, ~80 Spalten;
suppress-indentation kontrolliert nur die Einrückung, nicht den Wrap)
ließ `<product>` mehrzeilig — funktional harmlos (alle Renderer
whitespace-tolerant), aber als Datenelement am Exchange-Punkt
normalisierbar: `xml_publish` glättet internes Whitespace von
`<product>…</product>` → ein Space, Publish-Artifact einzeilig;
Intermediate/Final bleiben umgebrochen. Invariante dahinter (geklärt
2026-12): konforme Serialisierung bricht Text nur an EXISTIERENDEM
Whitespace (Run wird zum Umbruch), nie an Elementgrenzen — „…</italic>.
…"-Grenzen kleben daher durch alle Stufen; Grenze-Umbrüche wären nur
per boundary-umbrechenden Tools (z. B. `xmllint --format`) machbar, die
JATS-Artefakte deshalb niemals pretty-printen. jndf re-run:
byte-identisch
(inert), jds/dhr-Publish-Dateien einzeilig (Marker-Attribute intakt).

### 2026-12-04: A1 — dynamische CC-Lizenzzeile (Port aus der CISS-Runde)
**Decision:** Die Hartkode-Zeile „cc by 4.0" im Titelblock
(`journalinfostitle`) wird durch eine dynamische Lizenzzeile ersetzt:
`jats.tex` extrahiert `permissions/license/@xlink:href` als Documentvar
`license` (neues Setup `xml:article-meta:license:href`), der Lua-Helper
`userdata.licenseccline` baut aus der CC-URL die Logosequenz + Kürzel +
Version (z. B. „Ⓒ Ⓘ Ⓝ — CC BY-NC 4.0"), `_layout_doc_flow.tex` ruft sie
für die Zeile auf. Fallback (kein href/kein CC-URL-Pattern): die alte
Hartkode-Zeile — Alt-Artikel visuell unverändert.
**Rationale:** Patch stammt aus der CISS-Umsetzung und wird an die
Basis-Templates zurückübertragen (Liefer-Artefakte der JUDAICA-Runde
`A1-lizenzzeile.patch` + README bleiben ungetrackt). `jats.tex`/
`_layout_doc_flow.tex` sind nicht geschattet → Basis ist der einzige
Eingriffsort; alle heutigen Artikel sind by/4.0 → regressionsfrei.
Tabellen-Hebel aus derselben Runde bewusst nicht umgesetzt → Backlog
„Tabellen-Gestaltung" in `docs/plans/roadmap.md`.
**Changes:** `pub/_assets/context/jats.tex` (license-Documentvar,
`userdata.licenseccline`-Lua-Block, `xml:article-meta:license:href`-Setup);
`pub/_assets/context/_layout_doc_flow.tex:184` (Zeile ersetzt);
`docs/plans/roadmap.md` (Backlog-Eintrag). Verifikation: Builds
`jndf-2026-18-kalczewiak` (Produktion) und `jds-2026-001-mustermann`
(Demo, Demoverlag-Fonts) grün, Lizenzzeile visuell identisch
(„Ⓒ Ⓐ — CC BY 4.0"); by-nc-href-Test im `.build`-XML →
„Ⓒ Ⓘ Ⓝ — CC BY-NC 4.0"; fehlender href → Fallback-Zeile; beide
`99-xml-final`-Dateien vor/nach byte-identisch (md5-gate, Rebuild-Rand:
jds `.build` per clean_build + rebuild exakt reproduziert). Kein
XML-/Schema-Änderung. 2026-12-18: Patch-Artefakte
(`A1-lizenzzeile.patch`, `Judaica-patch-readme.md`) aus dem Repo-Root
gelöscht — der Fix liegt auf der Quell-Seite (dort entwickelt), der
Backport ist hier am 04.12. eingearbeitet; keine weiteren Verbraucher.

### 2026-12-15: ConTeXt-Versions-Pinning (`context_cmd` + `context_path`)
**Decision:** Parallele ConTeXt-Installationen laufen über
`CFG['context_cmd']` (exe-Pfad) + `CFG['context_path']` (zugehöriges
bin-Verzeichnis); nach einem Setup-Update ist der Workflow auf
ConTeXt 2024.06.14 gepinnt, das frische 2026.10.31 bleibt parallel
installiert.
**Rationale:** ConTeXt-Stubs spawnen Unterprozesse (Format-Make,
Dokument-Runner) mit nacktem Engine-Namen — die Engine kommt via PATH.
Bei Parallel-Installationen löst der Spawn auf die falsche Version auf;
Engine und `.fmt` passen dann nicht zusammen und das Make bricht vor dem
Dump ab (Symptom: „invalid format input file" trotz generierbarem
Format). 2026.10.31 bricht zusätzlich beim Tagging
(`\setuptagging` in `_layout_doc_pdf`) — Analyse bewusst ausgesetzt,
Decided-Workaround: Downgrade via Pin. Liste-Rückmeldung (selbst 2026-12-15,
Hans Hagen): „some order issue … writes to the pdf file which is not open yet —
not going to touch that code now" → kein Fix in Sicht, Re-Check bei nächstem
Release (Roadmap).
**Changes:** `pub/rcb.config.rb` (`context_path`, ENV
`RCB_CONTEXT_PATH`); `pub/rcb.rake` (`context_run_env`, PATH-Prepend an
den zwei ConTeXt-Open3-Stellen); `pub/rcb.config.local.example.rb`
(Beispielzeilen, Pfade auf `texmf-win64`-Layout korrigiert); Pins lokal
in `rcb.config.local.rb`. Verifikation: `cont-en.fmt` im 2024-Baum via
`context --make` (2024-bin vor PATH) generiert; Artikel-Build
`jndf-2026-23-endelman` mit Engine 2.11.03 grün. Offen: One-time
`context --make` bei Erstinstallation eines parallelen Baums (texmf-cache
ist maschinenlokal).

### 2026-12-16: ConTeXt-Driver-Architektur (`xml_to_pdf`/`xml_to_pdf_test`)
**Decision:** Artikel-PDF-Läufe laufen über einen pro Lauf generierten
Driver (`.build/pdf/<basename>.tex`, Test-Variante `<basename>-test.tex`)
statt `--environment=`: `\enablemode` pro Eintrag (CFG `context_mode`,
ggf. `nonumheadings`), `\setdocumentargument{imagedir}`, dann
`\environment[jats.tex]`/`\environment[layout.tex]` und
`\xmlprocessfile{main}{../xml/99-xml-final-…xml}{}`. CLI reduziert auf
`context <basename>.tex` (`--environment`/`--mode`/`--imagedir`/
`--result` entfallen; `--result` papiererte bisher nur den
XML-Zwischenstand-Namen, Driver-Namen liefern die Artefakt-Namen
`.pdf/.log/.tuc` konstruktionsbedingt). Lokale Pins wechseln auf
2026.10.31 (`C:/tools/context/current`); Pinning-Grundsatz-Diskussion
(default current vs. fixe Versionen) vertagt.
**Rationale:** `\setupbackend[format=pdf/a-*,intent=]` aus der CLI-
`--environment=`-Runtime-Phase crasht auf ConTeXt >= 2026.10.31
(lpdf-lmt `upvalue 'flush'` — PDF-Handle in dieser Phase noch nicht
offen; H. Hagen 2026-12-15: "some order issue … not going to touch that
code now"), identische Setups als Dokument-Code laufen (MWE-Serie,
19 Env-Varianten). Der XML-Main-File-Weg war der einzige Grund für die
CLI-Phase (cont-run.lmt:268-280 wrappt XML-Main in
`starttext`/`xmlprocess`); Driver = Dokument-Code ⇒ Crash-Pfad
strukturell weg, Upgrade-Pfad offen, TeX-Main ist der normale
ConTeXt-Weg. Mechanik-Beweis: `xml:process` →
`\xmlregistereddocumentsetups{#1}{#1}` (lxml-ini.mkxl:220-221) — die
`\xmlregistersetup`-Registrierungen werden unabhängig vom
Verarbeitungsweg geflusht; jats.tex/layout.tex sind id-agnostisch.
Nebenwirkung: Mechanik-Basis für Issue-/Volume-Driver (Roadmap,
Phase-Idee 2026-12-16).
**Changes:** `pub/rcb.rake` (write_context_driver-Helper; cmd in beiden
ConTeXt-Rules reduziert), `pub/docs/dev/architecture.md` (§ConTeXt),
`pub/README.md` (xml_to_pdf-Absatz). Keine Unit-Tests (rake-Pipeline
— wie bisher build-verifiziert).
**Verification:** Baseline auf 2024.06.14 vs. Driver-Mechanik:
dhr-2026-001-musterfrau 1 S. / endelman 3 S. (wie Baseline),
pdftotext whitespace-normalized IDENTISCH zur Baseline (je 6154
Zeichen, beide PDF-Varianten); 14 backend-Logzeilen wie Baseline.
Image-Probe (MWE, echte Staged-Assets): `probe.png` resolved via
`\setdocumentargument{imagedir}`→`\getdocumentargument` (Kontrolllauf
mit fehlendem imagedir: kein File-Access-Eintrag); PDF/A-Triple aus
`_layout_doc_pdf` im Probe-Lauf enthalten. Gate B auf 2026.10.31
(direkt): beide Artikel grün, Seitenzahlen wie Pin. Gate A+ via rake
(build_publish/build_test, Pin auf `current`): beide Artikel grün,
Engine-Ver 2026.10.31 im Log, Sizes identisch zu den direkten Läufen.
Cross-Engine-Delta (dokumentiert, kein Blocker): Komposita-Bindestriche
extrahieren auf 2024.06.14 als SOFT HYPHEN (U+00AD) vs. auf
2026.10.31 als '-' — Glyph-/ToUnicode-Delta, visuell identisch.

### 2026-12-17: PDF-Tagging zurück auf der Driver-Route (CISS-Port)

**Decision:** `\setuptagging[state=start]` aus `_layout_doc_pdf.tex`
entfernt; der generierte Driver (rcb.rake `write_context_driver`) schreibt
die Zeile pro Lauf in den TEX-Main-Preamble, nach den
`\environment`-Loads für jats/layout. Taggewirksam ist dort die Position
wie an der ENV-Load-Position des Legacy-Wrappers; in der ENV-Kette unterhalb
`layout.tex` (Dokumentcode des Drivers) ist `\setuptagging` wirkungslos
(CISS-MWE-Matrix 2026-12-15, Struktur-Handler attachet dort nie). Parallel
PDF/A `1b` → `1a` in `_layout_doc_pdf.tex:5`: auf Engines >= 2026.10.31
forciert das `pdf/a-1b`-Spec-Modul `tagging=false`, tagged-Ausgabe braucht
dort `1a` — auf dem Pin 2026.10.31 gehören beide Zeilen zusammen (Positions-
Fix allein reicht nicht, Vor-Build bestätigt `Tagged: no` trotz
`\setuptagging` in der Kette). Port aus der CISS-Liste (12/17, Punkt 1);
der 2026-12-15 offene Punkt „2026.10.31 bricht zusätzlich beim Tagging —
Analyse bewusst ausgesetzt" ist damit auf der Driver-Route geschlossen.
**Rationale:** bis zum 12/16-Umbau lief Tagging unbemerkt mit (ENV-Route:
`\setuptagging` an ENV-Load-Position wirksam, 1b auf dem 2024-Pin harmlos);
der Umbau verlegte die ENV-Dateien in Dokumentcode — dieselbe Zeile wurde
wirkungslos, alle PDFs seit dem Umbau untagged. `_layout_doc_pdf.tex` bleibt
ENV-kompatibel (Rückfallpfad; dort gilt weiterhin der ENV-Backend-Crash auf
2026.10.31, s. 2026-12-16 — nicht angetastet). Zwischen 12/16-Umbau und
diesem Fix entstandene 1b-PDFs sind untagged; der Asset-Deps-Rebuild
(context_modules) holt Tagging für alle Artikel automatisch nach.
**Changes:** `pub/_assets/context/_layout_doc_pdf.tex` (Zeile 5 1b→1a mit
Pointer-Kommentar, Zeile 16 → Pointer-Kommentar), `pub/rcb.rake`
(`write_context_driver`: eine Zeile nach den `\environment`-Loads; gilt für
Haupt- wie Test-Variante). Keine Unit-Tests (rake-Pipeline —
build-verifiziert, wie 12/16).
**Verification:** endelman (Pin 2026.10.31, frische Vor/Nach-Rebuilds je per
Touch auf 99-xml-final + `pdf_to_output`): pdfinfo `Tagged: no → yes`;
Binary-Marker `StructTreeRoot`/`MarkInfo: no → yes` (`OutputIntent`/`pdfaid`
bleiben vorhanden); XMP `pdfaid:part>1</pdfaid:part>`,
`pdfaid:conformance>A`; Pages 3 wie Vor; pdftotext byte-identisch (md5,
je 7483 Bytes) — kein Layout-Drift. Demo-Cross-Check:
dhr-2026-001-musterfrau grün, `Tagged: yes`.

### 2026-12-17: ConTeXt-Update-Doktrin — gefrorene Baum-Pins + Update-Ritual (erste Zeremonie 2026.10.31 → 2026.12.16, grün)

**Decision:** Pipeline pinnt einen **gefrorenen, versionierten
ConTeXt-Baum**, niemals `current` (`rcb.config.local.rb` leitet
`context_cmd`/`context_path` aus dem Baumnamen ab — `texmf-win64`-Layout —
mit `RCB_CONTEXT_TREE`-Env-Override pro Lauf und Fail-fast-Guard bei
unbekanntem Baum; ENV-Switcher-Idee 2026-12-15 damit realisiert).
`current` bleibt global installiert (PATH) für Ad-hoc-/MWE-Nutzung und
dient im Ritual als Test-Baum; wöchentliche Upstream-Updates sind damit
konstruktiv folgenlos für die Pipeline. Update-Ritual (deliberat,
2–3×/Jahr; Spielbuch `docs/setup.md` §7): `install.bat` in `current` →
Corpus-Sweep (`clean_build` + `build_all` je Artikel, 
`RCB_CONTEXT_TREE=current`) → Checks (Exit-Codes; Seitenzahlen vor/nach
via pdfinfo; **md5-Gate als Run-vs-Run** (Doppel-Sweep); Log-Delta;
visuelle Stichprobe bei Befunden) → grün: robocopy `current → <version>/`
(Baumname existiert erst nach install.bat — rückwirkende Benennung),
Re-Pin, history-Zeile; rot: nichts bewegt sich. Per-Artikel-Pins/
Init-Lockfile verworfen: Rebuilds alter Artikel wollen fast nie die
Original-Engine (Erratum = neuer Inhalt, Template-Refresh = bewusst
neue Engine, Volume konsumiert XMLs), ein Engine-Pin allein friert nur
eine Hälfte der Inputs (Assets wandern corpus-geteilt weiter) und
splittet die Corpus-Einheitlichkeit; Escape-Hatch bleibt der ENV-Override.
Provenance intervallbasiert (Wechseldaten hier + git-Bautermine);
per-Build-Stamps gehören zu Phase 7.
**Rationale:** `install.bat` hebt `current` in place — mit Pin auf
`current` würde die Engine unsichtbar wechseln, und mtime-getriebene
Tasks werden nicht allein deshalb neu, sodass Folgen erst beim
zufällig nächsten Build sichtbar würden (Präzedenz: Tagging-/lpdf-
Crash-Kette 2026-12-15/16, dann als unsichtbarer Downgrade-Pin auf
2024.06.14). Der Sweep verlegt die Validierung an den Update-Zeitpunkt —
der Moment, wo die Engine die **einzige Variable** ist (Sources/Templates
eingefroren) und alt wie neu nebeneinander liegen; danach gilt die
Invariante „gesamter Corpus baut grün auf der gepinnten Version“.
Artikel-Rake bleibt single-article by design (`require_article`-Kontext,
Manifest per Traversal); der Sweep ist ein **Outer Driver** über die
Artikel-Bäume (18 `rcb.rake`-Dateien ≠ 9 Artikel — Cascade-Level tragen
eigene; Artikel = Leaf-Dirs + Exclusion-Liste, „… - Kopie“-Falle).
**Changes:** `pub/rcb.config.local.rb` (Baum-Ableitung + Guard, 
Pin-Default 2026.10.31 → 2026.12.16), `pub/rcb.config.local.example.rb`
(Baum-Pattern statt Pfad-Paar), `docs/setup.md` (§7 Ritual-Spielbuch),
`docs/plans/roadmap.md` (ENV-Entry erledigt/entfernt, neuer
Sweep-Driver-Entry). Maschinen-Beräumung: `jndf-2026-23-endelman -
Kopie` gelöscht (184 Dateien, untracked). Kein gem-/rake-Code verändert.
**Verification (Zeremonie 1, 2026-12-17, ad hoc per PowerShell-Loop;
Sweep-Driver folgt als Roadmap-Entry):** Baseline 23 Einträge
(pdfinfo-Seitenzahlen + output-XML-md5, 9 Artikel). Sweep mit
`RCB_CONTEXT_TREE=current` (2026.12.16): **8/9 OK** —
`jndf-2027-1-reich` FAIL, aber artikelbezogen (fehlender
`source/*.docx`, klassifiziert, kein Engine-Problem); Seitenzahlen
identisch; kaufmann-Main-PDF erstmals materialisiert (3 S. = Test-PDF).
md5: 5 reale Artikel vs. Publikationsstand geändert → Doppel-Rebuild
kalczewiak/oepping: run1 == run2 byte-identisch ⇒ XML-Layer
deterministisch; die 5 Deltas = Source-Lag (Outputs refresh’d), kein
Engine-Effekt. Daraus die Gate-Protocol-Verfeinerung: **md5-Vergleich
immer run-vs-run, nicht gegen publizierte Kopien** (Publikations-Kopien
dürfen gegen Sources laggen). Adoption: robocopy `current →
C:/tools/context/2026.12.16/` (649 MB, Dateilisten identisch; robocopy
exit 9 = unkopierbares Mojibake-0-Byte-Artefakt in `bin\`, neutral);
Re-Pin + `xml_to_pdf` ohne Env grün — erster Lauf aus dem neuen Baum
brauchte **kein** one-time `--make` (kopierter Cache funktionierte
direkt); frisches Main-Log bestätigt Tree-Pfad
`C:/tools/context/2026.12.16/...`. ICC (CISS-Restbefund 12/17):
Registry löst auf 2026.12.16 — `default_cmyk`/`default_rgb`/`default_gray`
+ `ISO coated v2 300% (ECI)` aus `colorprofiles.xml` (endelman-Log,
Produktion); OutputIntent-/PDF-Check + RGB-Zell-MWE bleiben offen nach
CISS-Rezept. `.tuc`/`.tua`-Räumung (CISS Punkt 4) durch die
clean-Sweep-Struktur gedeckt.

---

### 2026-12-18: Corpus-Sweep-Driver v0 — Outer-Driver-Skript, Outputs aus der Publikations-Ebene

**Decision:** Der Sweep des Update-Rituals läuft als eigenständiges
Skript im Repo-Root (`sweep.rb` + `sweep_test.rb`), nicht als
Gem-Feature (Platzierungsfrage aus dem 2026-12-17-Entry damit
entschieden): das Gem ist artikel-scoped by design und öffentlich, der
Sweep ist Pipeline-Ritual (Outer Driver über die Artikel-Bäume). Der
rcb-Aufruf ist Parameter (`--rcb rcb-dev` = Working-Tree-Prüfung,
Default `rcb` = installiertes Gem); Engine- und Pipeline-Codestand sind
entkoppelt — `rcb-dev` tauscht nur den Engine-Layer, der Pipeline-Code
liegt immer im Tree und wird von beiden geladen. **Publikations-Outputs
werden per Konstruktion nie angefasst:** neuer `RCB_OUTPUT_DIR`-Hook in
`pub/rcb.config.rb` (gleiches ENV-Fluchtpunkt-Muster wie
`RCB_CONTEXT_TREE`); der Sweep schreibt nach
`<article>/.sweep/<run-name>/` (run-scoped, Runs koexistieren → das
run-vs-run-md5-Gate wird korrekt, ohne Capture-Wettlauf), gitignored.
**Keine `.build`-Erhaltung:** clean-first bleibt (mtime-Lücke); der
„Before“-Zustand geht ins Protokoll als Run 1 des Gates, nicht als
veralteter `.build`-Inhalt — Zeremonie 1 hatte sich den Baseline-Zustand
noch aus gemischtem Stale-Output besorgt, das ist damit formalisiert.
Enumeration über Leaf-Regel (Dir mit `rcb.rake`, keine weitere `rcb.rake`
darunter; 17 rakefiles ≠ 9 Artikel — bop 7 + Demo 2), „… - Kopie“-Subtrees
werden gepruned (endelman-Falle 2026-12-17; Guard bleibt). Fail-
Klassifizierung: FAIL ohne Entry-Datei in `source/` (md/docx/odt/tex =
SOURCE_FORMATS-Menge) → artikelbezogen (WIP-Fall, reich-Prototyp),
sonst *unclassified* und möglicher Engine-Befund → Sweep-Exit 1.
Summary mit Provenienz-Header (Run-Name, rcb cmd, Context-Tree).

**Changes:** `sweep.rb`, `sweep_test.rb` (TDD: 7 runs/27 assertions),
`pub/rcb.config.rb` (Hook), `pub/docs/dev/sweep-driver.md` (Spec),
`docs/setup.md` §7 (Ritual-Schritte 1/3/4 auf den Driver gesteckt),
`docs/plans/roadmap.md` (Driver-Entry raus, schlankes
Increments-Entry rein), `.gitignore` (`.sweep/`).

**Verification:** Enumeration am echten Corpus: `--list` = 9 Artikel.
Demo-Sweep (`--root pub/demoverlag --name smoke-v0 --rcb rcb-dev`):
2/2 OK in 45s, GREEN; `output/` belegt unangetastet (neueste mtimes
2026-12-17, vor dem Sweep), `.sweep/smoke-v0/` je Artikel 7 Dateien
inkl. Publish- und Test-PDF. Offen (Roadmap): md5-Double-Run-Gate,
pdfinfo pro Run, Parallel-Fanout.

---

## Abgeschlossene Phasen (Übersicht)

Kern- und Pipeline-Phasen, die in die obigen Entscheidungen mündeten:
Phase 0 (Bug Fixes), 1 (Core System), 2/2b (Lower-Level Cleanup +
Typografie-XSLT), 4/4b (Image Handling + Marker-Syntax), 5 (Template-
Modularisierung), 8 (Scaffold), 9/9b (Stale Detection + Warnings
Framework), 10 (Manual Override), 14 (Manifest Architecture), 15 (File-Task
Pipeline), 16 (Per-Level CFG), 18 (XML Validation), 19 (Output Packaging),
20a (XProc-Migration), 24 (Lua-Filter Audit), 25 (Bibliography Review).
Offene Phasen stehen in `docs/plans/roadmap.md`.