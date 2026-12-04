--[[
product-to-meta – besprochene Werke aus einer "product"-Region in die
Document-Metadaten heben: EIN Level-1-Header mit Identifier `product`
öffnet die Region (bis zum nächsten H1/HorizontalRule), jeder Para der
Region = ein besprochenes Werk (→ <product>). Konvention: die Angabe ist
ein Absatz je Werk; andere Blocktypen innerhalb der Region fallen weg.
Adaptiert von abstract-to-meta (© 2017–2021 Albert Krewinkel, MIT).
]]
local products = {}

--- Extract product statements from a list of blocks.
function products_from_blocklist (blocks)
  local body_blocks = {}
  local looking_at_product = false

  for _, block in ipairs(blocks) do
    if block.t == 'Header' and block.level == 1 then
      if block.identifier == 'product' then
        looking_at_product = true
      else
        looking_at_product = false
        body_blocks[#body_blocks + 1] = block
      end
    elseif looking_at_product then
      if block.t == 'HorizontalRule' then
        looking_at_product = false
      elseif block.t == 'Para' then
        -- Angabe als Inlines (wie $title$): <product> erlaubt laut
        -- JATS-1.2-RNG nur Inline-Inhalt — MetaBlocks wuerde <p> wrappen
        -- und die RNG-Validierung brechen (gefunden 2026-12, dhr-Demo).
        products[#products + 1] = pandoc.MetaInlines(block.content)
      end
    else
      body_blocks[#body_blocks + 1] = block
    end
  end

  return body_blocks
end

if PANDOC_VERSION >= {2,9,2} then
  -- Check all block lists with pandoc 2.9.2 or later
  return {{
      Blocks = products_from_blocklist,
      Meta = function (meta)
        if not meta.product and #products > 0 then
          meta.product = pandoc.MetaList(products)
        end
        return meta
      end
  }}
else
  -- otherwise, just check the top-level block-list
  return {{
      Pandoc = function (doc)
        local meta = doc.meta
        local other_blocks = products_from_blocklist(doc.blocks)
        if not meta.product and #products > 0 then
          meta.product = pandoc.MetaList(products)
        end
        return pandoc.Pandoc(other_blocks, meta)
      end,
  }}
end
