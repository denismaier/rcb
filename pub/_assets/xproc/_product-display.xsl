<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                exclude-result-prefixes="xsl">

  <!--
    Rezensions-Anzeige-Annotierung (Modell 2027, siehe history): <product>
    in article-meta, dessen Inhalt von <article-title> abweicht, wird
    markiert — Erste mit @specific-use="display", weitere mit
    @specific-use="display-further" (Prefix-Separator "; " kommt im Render
    aus dem -further-Setup, siehe jats.tex). Identische/abgeleitete Angabe
    (Ableitung aus title via product_from_title) bleibt unmarkiert und
    wird von beiden Renderern schlicht ignoriert (self-gating). Idempotent:
    bereits markierte Elemente fallen via shallow-copy durch (kein
    Umbewerten bei wiederholtem Lauf gegen bereits annotiertes XML).
    Konsum: jats.tex xml:article-meta:product:display{,-further} +
    jats2html.xsl reviewed-work-Block. Laeuft als eigener p:xslt-Step nach
    _anchor-default: unabhaengig von den Content-Modulen, nur Textvergleich.
    Serialisierung regiert cleanup.xpl p:output.
  -->
  <xsl:output method="xml" indent="yes"/>
  <xsl:mode on-no-match="shallow-copy"/>

  <xsl:template match="front/article-meta/product
                        [not(@specific-use)]
                        [normalize-space(.) != normalize-space(string(/article/front/article-meta/title-group/article-title))]">
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:attribute name="specific-use">
        <xsl:choose>
          <xsl:when test="preceding-sibling::product[
            normalize-space(.) != normalize-space(string(/article/front/article-meta/title-group/article-title))
          ]">display-further</xsl:when>
          <xsl:otherwise>display</xsl:otherwise>
        </xsl:choose>
      </xsl:attribute>
      <xsl:apply-templates select="node()"/>
    </xsl:copy>
  </xsl:template>

</xsl:stylesheet>
