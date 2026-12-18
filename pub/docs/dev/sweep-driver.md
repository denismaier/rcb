# Corpus Sweep Driver

**Status:** v0 (implemented) · script: `sweep.rb` (repo root) · tests: `sweep_test.rb`

Outer driver over the article trees — operationalizes the Corpus-Sweep step of
the ConTeXt-Update-Ritual (2026-12-17 doctrine; playbook `docs/setup.md` §7).
Runs one engine subprocess per article, never builds a collection. Placement
decision (2026-12-18): plain script in this repo, not a gem feature — the gem
is article-scoped by design and public; the sweep is pipeline-level ritual
tooling. The script invokes *any* rcb (installed gem by default, `rcb-dev` for
tree validation), so it is independent of the dev wrapper.

## What it guarantees (the reason it exists)

- **Publication state is never touched, by construction.** All sweep output
  is redirected via the `RCB_OUTPUT_DIR` pipeline hook (`pub/rcb.config.rb`)
  to `<article>/.sweep/<run-name>/`. The article's `output/` keeps mirroring
  the online files, byte-stable.
- **Swept results are explicitly named.** One run name per sweep (flag,
  default timestamp); two runs coexist as sibling directories — that is what
  makes the run-vs-run md5 gate correct (compare `run1/.sweep` against
  `run2/.sweep`, never against publication copies).
- **Old `.build` states are not preserved.** Clean-first stays (mtime gap:
  without clean, stages skip and the engine never runs). The "before" state
  enters the ritual as *run1's* sweep output, not as stale `.build` content.

## CLI

    ruby sweep.rb [--root pub] [--name RUN] [--rcb CMD] [--report FILE] [--list]

| Option    | Default          | Meaning                                          |
|-----------|------------------|--------------------------------------------------|
| `--root`  | `pub`            | tree to sweep (all article leaves under it)      |
| `--name`  | timestamp        | run name → `.sweep/<name>/` under each article   |
| `--rcb`   | `rcb`            | engine invocation; use `rcb-dev` for tree runs   |
| `--report`| —                | also write the summary to a text file            |
| `--list`  | —                | enumerate articles and exit                      |

## Behavior (v0)

1. **Enumerate** article leaves under root: a directory with `rcb.rake` whose
   descendants contain no further `rcb.rake` ("leaf rule" — cascade levels
   carry their own rakefiles, so the rakefile count ≠ article count).
   Excluded: subtrees named `… - Kopie` (Windows copy trap; endelman was
   deleted 2026-12-17, the rule stays as a guard).
2. **Per article, continue-on-error:** run `<rcb> clean_build` then
   `<rcb> build_all` (separate subprocesses, cwd = article dir, env passes
   through — `RCB_CONTEXT_TREE` for the ritual). A failed article neither
   stops the sweep nor affects other articles.
3. **Fail classification** (summary column): a FAIL is *article-related* when
   `source/` contains no entry-format file (`md`/`docx`/`odt`/`tex` — mirrors
   the `SOURCE_FORMATS` set) — the WIP case (missing `source/*.docx`,
   reich-prototype 2026-12-17). Everything else is *unclassified* and counts
   as potential engine finding. This is a deliberate heuristic, not a
   diagnosis.
4. **Summary:** per-article table (status, duration), provenance header
   (run name, rcb command, context tree), counts. Exit code: `0` if all
   failures are article-classified (engine finding = green), `1` if any
   unclassified failure exists. Article-related FAILs are listed, not masked.

## Increments (open)

- md5 double-run gate: collect md5 of output XMLs per run and compare
  run-vs-run (the actual engine-invariance test; protocol in history
  2026-12-17).
- page numbers via `pdfinfo` per run (MiKTeX tool, present).
- optional parallel fan-out of the per-article subprocess loop.
