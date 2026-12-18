# RCB Roadmap — Forward-Only

**Stand:** 2026-12-17

Nur offene/geplante/Backlog-Items. Fertige Phasen, Entscheidungen und
Bau-Historie stehen in [`docs/history.md`](../history.md). Der Ist-Zustand
des Systems ist in [`docs/specs/core.md`](../specs/core.md) (Gem) und
[`pub/docs/dev/architecture.md`](../../pub/docs/dev/architecture.md)
(Pipeline-Komponenten) dokumentiert.

Status-Legende: 📝 pending · 🟡 partial · 💡 idea · ⏸️ deferred · 🎯 Zielarchitektur

---

## Offene Phasen

### Phase 2a: Cascade Task Override Demo 📝

**Priority:** Medium · **Effort:** ~2-4h

Rake erlaubt Task-Redefinition durch erneute Deklaration — tiefere
Cascade-Level können Eltern-Tasks überschalten (Core-Feature, in
`docs/specs/core.md` → Overriding a Task dokumentiert). Was fehlt: Demo-
Overrides auf Journal/Volume/Article-Ebene, die das Feature sichtbar machen
und als Vorlage dienen.

**Offen:**
- Demo: Journal-Override (`xml_to_html` für eigenes Branding), Volume-Skip
  (`xml_to_pdf` no-op), Article-Extend (pre/post-Actions).
- Optionaler `override_task`-Helper (`Rake::Task[name].clear`-Pattern).
- Test-Coverage (Override gewinnt, Skip, Extend).

### Phase 3: Pipeline Configuration via CFG 📝

**Priority:** Medium · **Effort:** 1-2d

Pipeline-Verhalten über CFG steuerbar machen.

**Geplant:** `CFG['skip_pdf']`, `CFG['skip_html']`, `CFG['enable_typo']`
(Feature-Flags); Tool-Konfiguration (`pandoc_from`, `context_mode`).
Conditional Task-Execution + dynamische Dependency-Chains.

### Phase 6: Testing & Validation 🟡

**Priority:** High · **Effort:** 2-3d (rest)

**Erledigt:** Unit-Tests (Core Logic, 2026-05-20, 16 runs/46 assertions);
manuelle Validation (Post-Merge-Sanity am necker-Artikel, 2026-08-28).

**Offen:**
- Integration-Tests (volle Pipeline auf Produktionsartikel).
- RCB-vs-Legacy-Makefile-Vergleich (Trigger: nach Phase 17).
- Feature-spezifische Tests (XSLT, Schematron, Lua-Filter).
- Begründung für Aufschub: Pipeline ändert sich noch (Pandoc-Update,
  Phase 17, ggf. Phase 22) — Tests jetzt zementieren würde ständige
  Test-Updates triggern. Siehe `docs/history.md` (2026-05-20).

### Phase 7: Asset Versioning 📝

**Priority:** Medium · **Effort:** ~4-6h

Reproduzierbare Builds + Traceability: welche Assets (Templates, XSLT,
Lua-Filter) wurden für einen veröffentlichten Artikel verwendet?

**Optionen:** Git-basiert (`git rev-parse`), Asset-Pin-File (`rcb.pin`),
Asset-Manifest im Build-Output. Empfehlung: Git-basiert.

### Phase 11: CI/CD Pipeline 📝

**Priority:** Medium · **Effort:** ~2-4h

Automatische Tests + Qualitätssicherung bei Push.

**Geplant:** CI-Workflow für `bundle exec rake test`; Test-Matrix (Ruby
3.0–3.3); Gem-Build-Validierung; optional RuboCop (aktuell deaktiviert wegen
Windows-Inkompatibilität).

### Phase 13: Watch Mode & Live Preview 💡

**Priority:** Low · **Effort:** ~2-3d

Komfort-Feature: `rcb watch` (Auto-Rebuild bei Dateiänderungen) + `rcb
preview` (lokaler HTTP-Server für HTML-Vorschau). Nutzt `listen`/`filewatcher`.

### Phase 17: Source-Format-Dispatcher 🟡

**Priority:** Medium · **Effort:** ~2h Scaffolding + N×~½d pro Format

**Erledigt:** Dispatcher als `SOURCE_FORMATS`-Hash (Format → Register-Funktion),
`docx` aktiv, Task-Rename `docx_to_md` → `source_to_md`.

**Offene Formate:**
- `odt` (Pandoc, vermutlich trivial).
- `tex` (Pandoc, evtl. mit Lua-Filter).
- `md` (Identitäts-Konversion; Override-Konzept entfällt — Source IST die MD).
- `xml` (möglicher Direct-Entry, würde MD-Pipeline umgehen; siehe Memory
  `project_pipeline_entry_model.md` — Single-Entry by design, Multi-Entry
  aufgeschoben).

### Phase 20b: `jats2html.xsl` modularisieren 📝

**Priority:** Medium · **Effort:** ~1-2d

Aktuell ~980 Zeilen, vermischt TOC/Front/Body/Back/Tabellen/Verse, plus
auskommentierte Code-Leichen.

**Target:** modularer Entry + Import-Module (`_toc`, `_frontmatter`, `_body`,
`_back`, `_tables`, `_figures`, `_verse`, `_rtl`); Code-Leichen entfernen.
(Phase 20a — `cleanup.xsl` als `p:xslt`-Steps auflösen — ist erledigt; siehe
`docs/history.md`.)

### Phase 20c: Calabash DTD-Default-Suppress ⏸️

**Priority:** Low (nicht blockierend)

DTD-Default-Expansion-Risk: jeder DTD-aware Loader, der die JATS-DTD via
Catalog auflöst, infliert Defaults (`position="float"`, `dtd-version`, …).
Suppress ist pro Tool zu setzen. **Morgana verifiziert**
(`mox:expand-default-attributes=false()` am `<p:load>`, 2026-06-25);
Saxon `-expand:off` aktiv. **Calabash**-Äquivalent offen (xproc-dev-Liste
2026-05-22, keine Antwort). Nicht blockierend — Pipeline läuft auf Morgana;
nur die `mox:`-Map ist Morgana-spezifisch und isoliert am Load-Step. Siehe
`docs/history.md` (2026-06-25).

### Phase 21a: Image specific-use ⏸️

**Priority:** Low (aufgeschoben)

JATS `<graphic specific-use="print"/"online">` für unterschiedliche
Auflösungen. **Aufgeschoben (2026-05-19):** kein konkreter Print-Use-Case.
PDFs werden online konsumiert und nutzen dieselben Web-Bilder wie HTML;
Artikel gehen nicht zum Verlag. Trigger: Druckprodukt/Repro-Bundle, das
hires-Bilder braucht.

### Phase 22: Declarative Steps DSL 🎯

**Priority:** Medium-High (richtungsentscheidend) · **Effort:** ~1-2W

Zielarchitektur: RCB von imperativen Rake-Tasks zu deklarativer
Step-basierter DSL. Steps als reine Daten (`from`/`to`-Ports, Tool,
Parameter), Pipeline als Komposition, DAG ergibt sich automatisch
(XProc-inspiriert).

**Sub-Phasen (Entwurf):**
- 22a Step-Registry — generische Anmeldungs-API statt ad-hoc
  `SOURCE_FORMATS`-Hash.
- 22b DAG-Resolver — automatische Verkettung statt manueller
  Hash-Key-Verdrahtung (`md_to_xml[:in] = md_final[:out]`).
- 22c Composite Steps — Pipeline ist selbst ein Step
  (`build_publish` = Composite).
- 22d Cascade-Override auf Step-Ebene — Ablösung des
  `Rake::Task[name].clear`-Patterns.

**Grundlage gelegt:** Hash-basierte Step-Deklarationen (Phase 15),
Source-Format-Dispatcher als Registry-Prototyp (Phase 17).

---

## Nebeneinträge (keine eigene Phase)

### Produktion 2027: Rezensions-Titel-Konvention umstellen 📝

Mechanik ist gebaut und **default-on** (2026-12): kompakte Angabe als
`title:`, `<product>` wird für Review-Typen automatisch abgeleitet
(`product_from_title: false` als Opt-out) bzw. per `# product`-Heading
explizit gesetzt; gerendert wird nur Abweichung von Titel
(„Rez. von"-Block). Demo in dem jds (Ableitung) + dhr (zwei explizite
Werke, gemergter Block). Offen: **2027-Umstieg ist reine Redaktions-
Konvention** — Titel je Artikel ohne ISBN/Preis/Seiten schreiben.
Bereits publizierte 2026-Artikel bauen bis auf das neue, ungerenderte
(`<product>` unverändert weiter (bewusst keine Ausnahme-Schalter).

### jats.tex-Modularisierung ⏸️

`jats.tex` (XML→TeX-Mapping, ~1426 Zeilen) bleibt Monolith. Per-Element-
Override braucht evtl. feinere Granularität als Modul-Ersetzen —
ConTeXt-XML-Override-System (`\xmlsetsetup`/`\startxmlsetups`) erst klären.
Zurückgestellt (2026-08-24). Siehe `docs/history.md`.

### CSL + tiefere Refs-Strukturierung 💡

CSL-Anbindung (Zitationsstil-Steuerung) und tiefere Strukturierung der
Referenzen (typisierte `<mixed-citation>` mit Element-Awareness statt
Plain-Text). **Bewusst nicht gewollt** (2026-08-28): aktuelles Setup reicht,
kein Blocker, eventuell später. Siehe `docs/history.md` (Phase 25).

### Anchor-Default — Rest-Display-Elements 📝

`_anchor-default.xsl` schreibt `position="anchor"` nur auf `boxed-text`
(Prototyp, 2026-07-03). Die übrigen display-atts-Elemente (`fig`,
`fig-group`, `table-wrap`, `table-wrap-group`, `chem-struct-wrap`,
`supplementary-material`, `graphic`, `media`, `code`, `preformat`, `array`,
`chem-struct`) bleiben unangetastet, bis ihre downstream-Implikationen
geprüft sind. `@orientation` (Default `portrait`) wird nicht
mit-normalisiert.

### Tabellen-Gestaltung — Levers aus der CISS-Runde 💡

Feinsettings/Boote an `xml:table` bzw. `xml:table:tbody:tr:td`
(`jats.tex`) — bewusst nicht umgesetzt (JUDAICA-Transfer-Runde 12/2026,
„nur nach Bedarf"; Hebel aus der CISS-Umsetzung). Kandidaten
bei Bedarf:

- Feinsettings: `offset` (Zellpolster), `spaceinbetween`, `distance`,
  `rulethickness` (booktabs-Blöcke), Spaltenbreiten,
  `split=repeat` (Header-Wdh. bei Split), `frame=off`/
  `top/bottomframe` (booktabs-Nur-Linien-Look).
- Mechanik aus CISS (alle konditional): td/@align → `\xmlmapvalue{tdalign}`;
  colspan via `nc=` (leere Expansion vermeiden); Zellkanten aus
  Styles (`border-bottom` → `bottomframe=`) via `\xmlmapvalue{tdstyle}`;
  `colgroupalign` (rtl/ltr) ist Original-Mechanismus.
- booktabs-Setup als vorbereitete Alternative zu `table-teststyle`
  vorhanden; für große Tabellen `location={split,here}` statt `{top}`.
  Ganze Tabelle mittig: nur für kurze Tabellen `\midaligned{…}` (Box
  verhindert Split), sonst als Float (`\startplacetable[location=top]`).

### Sweep-Driver-Inkremente 📝

v0 des Corpus-Sweep-Drivers ist gebaut (`sweep.rb`, Repo-Root; Decision
2026-12-18, `docs/history.md`; Spec `pub/docs/dev/sweep-driver.md`) —
Artikel-Enumeration (Leaf-Regel + Kopie-Trappe), clean + build per
Artikel, Fail-Klassifizierung, Outputs nach `.sweep/<run-name>/`
(`RCB_OUTPUT_DIR`-Hook), Publikations-`output/` unangetastet. Offen als
Inkremente: **md5-Double-Run-Gate** (md5s der Sweep-Output-XMLs pro Run
einsammeln und run-vs-run vergleichen — der eigentliche
Engine-Invarianz-Test; Protokoll history 2026-12-17), **Seitenzahlen via
pdfinfo pro Run**, optionaler **Parallel-Fanout** der Artikel-Subprozesse.

### CISS-Restbefunde für den nächsten ConTeXt-Versionswechsel 📋

Port-Liste 2026-12-17 aus der CISS-Runde (Update 2026.10.31 → 2026.12.16,
gleiche Template-Familie). Punkt 1 (Tagging/PDF/A-1a) erledigt
(s. history 2026-12-17); beim JNDF-Versionswechsel fällig:
**ICC-Registry-Check** (`default_rgb.icc` nicht ungeprüft übernehmen — das
2026.12.16-Release hat die Stock-ICC-Profile entfernt, Auflösung über
`colors/icc/context/colorprofiles.xml`; MWE 1b/1a + RGB-Zelle bauen,
Log-Zeile "loaded from ... colorprofiles.xml" prüfen, notfalls Profil-Liste
auf cmyk-only). **install.bat:** Bootstrap braucht seit >= 2026.10.31
`--socket` nach `bin\mtxrun` (merged luasocket-Layer, Engine-Flag), sonst
stirbt sogar `mtxrun --version`. **Jobdaten:** nach JEDEM in-place-Update
`*.tuc`/`*.tua` in allen .build-PDF-Verzeichnissen löschen (cross-engine
Jobdaten → Phantombefunde: CISS sah „invalid nesting" + stille Tree-Drops).
**Umbruch-Drift:** Seitenzahl-Abweichungen nach Update per
pdftotext-Wortvergleich verifizieren (U+00AD + '-' strippen, Whitespace
kollabieren — bleiben nur Silbentrennungs-Varianten = Inhaltserhalt).
**Ligatur-Normalisierung** (U+FB00–FB04 → ff/fi/fl/ffi/ffl,
Soft-Hyphen-Warnung) ist Redaktions-Aufgabe an der XML-Quelle, kein
Pipeline-Task.

### Issue-Driver: Issue-PDF über Collection-Cascade-Level 📝

**Decision-Design (2026-12-18, Diskussion; setzt die offenen Fragen der
ersten Fassung ein):** Das Issue wird als **eigene Cascade-Ebene**
(Issue-Dir unterhalb Volume) gebaut: Quelle ist ein **Issue-XML/Manifest**
(Teil-Reihenfolge, per-Teil-IDs für `\xmlprocessfile`, Frontmatter-Daten,
Hooks-Liste); `rcb.config.rb` dieser Ebene trägt den Collection-Mode;
require-Guard = Issue-Manifest statt `require_article` — kein
CLI-Branching, Level-Property.

**Pipeline-Kette:** (1) Teile up-to-date — per Artikel-Subprozess
`build_publish` (Sweep-Driver-Muster; XML + Web-Images genügen),
(2) Staging der XMLs + Graphics ins Issue-`.build`, (3) Driver-
Generierung: N×`\xmlprocessfile{<id>}` in Manifest-Reihenfolge,
Frontmatter/Colophon vor/nach, **optionale Hook-Files**
(`\environment`-Style) nur wenn vorhanden (der Generator kennt die
Existenz), (4) ein ConTeXt-Lauf → Issue-PDF.

**Conventions (2026-12-18 verabredet):**
- Scope: Issue = nur PDF; Einzelfprodukte (XML/HTML/PDF je Artikel) bleiben.
- Asset-Apex = Issue-Ebene, Aufwärtswalk unverändert. Realisierung
  (Tabellendesign & Co.) nie im Artikel-Eigentum — XML-Trigger im
  Artikel, Mapping im Kegel; Hook-Files komponieren, statt zu shadown.
- Page numbers: **Stamped during build** — der Issue-Lauf schreibt ein
  Pages-File auf Issue-/Volume-Ebene; die Artikel-Publish-Stage merget
  `fpage`/`lpage` (native JATS-Elemente) layerweise (wie `metadata.yaml`).
  Kein Post-hoc-Write-back in Outputs (Zyklus/Invarianz); der
  Publish-Ahead-of-Issue-Fluss entsteht gratis.
- Provenanz (Phase 7): Mechanismus unverändert (Tags/Commits für
  Getracktes, intervallbasiert für lokale Daten); Stamp-Format um
  Teil-XML-md5s + Pages-File-Referenz erweitern.

### MD-Body-Filter (Byline automatisch raus) 💡

Backlog aus `pub/docs/user/article-workflow.md` Schritt 2: es gibt (noch)
keinen Body-Filter, der Byline/Autor/Affiliation/Email automatisch aus dem
Body entfernt — der Editor muss sie im Word löschen, sonst doppelt im
Front-Matter. Filter würde das automatisieren.

### ConTeXt-Layout-TODOs 📝

Zwei offene Layout-Marker, die echte JNDF-PDFs betreffen:
- `pub/_assets/context/jats.tex:1302` — Siglen-Tabulate
  (`xml:list-of-shorthands`): `% TODO: LAYOUT prüfen!` an der
  Spaltenbreiten-Spec.
- `pub/_assets/context/_layout_doc_flow.tex:177` — Colophon/Issue-Block
  druckt hardcodiert `\labeltext{hg}`; "Ed. vs Hrsg." nicht wählbar
  (`% TODO -> Ed. / Hrsg. einbauen`).

Vor dem nächsten Production-Band anschauen (2026-08-31 Sweep; bewusst
nicht sofort geschlossen). Aufwand je 1-2h.

### RTL-Template-Variante in jats2html.xsl 📝

`pub/_assets/xslt/jats2html.xsl:357` — `% TODO: Sort this out`: zwei
alternative `named-content[@content-type='rtl']`-Template-Varianten, eine
auskommentiert. Betrifft HTML nur bei RTL-Content. Variante entscheiden,
die andere löschen (~30 min inkl. Test). (2026-08-31 Sweep.)

---

## Siehe auch

- [`docs/history.md`](../history.md) — fertige Phasen, Entscheidungen, Bau-Historie
- [`docs/specs/core.md`](../specs/core.md) — RCB-Gem-Spec
- [`pub/docs/dev/architecture.md`](../../pub/docs/dev/architecture.md) — Pipeline-Komponenten
- [`pub/README.md`](../../pub/README.md) — Pipeline-Referenz