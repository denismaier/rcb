<?xml version="1.0" encoding="UTF-8"?>
<schema xmlns="http://purl.oclc.org/dsdl/schematron" queryBinding="xslt">
  <title>JNDF JATS Basis-Validierung</title>

  <!-- Prüft erlaubte article-type Werte -->
  <pattern id="allowed-article-types">
    <rule context="article/@article-type">
      <assert test=". = 'research-article' or . = 'editorial' or . = 'obituary' or . = 'book-review' or . = 'review-essay'">
        Ungültiger article-type: <value-of select="." />.
        Erlaubt: research-article, editorial, obituary, book-review, review-essay.
      </assert>
    </rule>
  </pattern>

  <!-- Prüft DOI-Format (muss auf Zahl enden, darf nicht auf ? enden) -->
  <pattern id="doi-format">
    <rule context="article/front/article-meta/article-id[@pub-id-type='doi']">
      <!-- Prüft, dass der DOI nicht auf ? endet -->
      <assert test="not(contains(., '?'))">
        Ungültiger DOI: <value-of select="." />. DOI darf nicht auf '?' enden.
      </assert>
      <!-- Prüft, dass der DOI mit der korrekten Basis beginnt (flexible Jahreszahl) -->
      <assert test="starts-with(., 'https://doi.org/10.36950/jndf.')">
        Ungültiger DOI: <value-of select="." />. DOI muss mit 'https://doi.org/10.36950/jndf.' beginnen.
      </assert>
      <!-- Prüft, dass der DOI auf eine Zahl endet (Jahreszahl.Nummer) -->
      <assert test="matches(., 'https://doi.org/10.36950/jndf.[0-9]+\.[0-9]+$')">
        Ungültiger DOI: <value-of select="." />. DOI muss auf eine Zahl enden (z.B. https://doi.org/10.36950/jndf.2026.1).
      </assert>
    </rule>
  </pattern>

  <!-- <product> (besprochenes Werk) nur bei Review-Artikeltypen
       — Sicherheits-Absicherung des Ableitungs-Gates, siehe history 2026-12 -->
  <pattern id="product-only-in-reviews">
    <rule context="article/front/article-meta/product">
      <assert test="/article/@article-type = 'book-review' or /article/@article-type = 'review-essay'">
        product-Element nur bei article-type book-review oder review-essay
        (gefunden: <value-of select="/article/@article-type" />).
      </assert>
    </rule>
  </pattern>

  <!-- Test-Regel: Wenn die aktiviert ist, bricht der Build immer ab -->
  <!-- <pattern id="test-always-fail">
    <rule context="article">
      <assert test="false()">TEST: Diese Regel schlägt immer fehl (zu Testzwecken)</assert>
    </rule>
  </pattern> -->

</schema>
