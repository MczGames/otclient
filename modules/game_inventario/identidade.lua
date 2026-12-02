-- Identidade visual dos itens: fundo = tier (com o numeral), moldura = qualidade, losangos na base = encantamento; no alto a direita, o
-- refino ou a quantidade; na borda direita, os pontos da raridade; na base, a barra da ferramenta gasta. Nada depende so da cor: numeral,
-- forma da moldura e numero de losangos dizem o mesmo. Cores e medidas: visual.lua (gerado de data/visual_itens.json do mmo-jjk).
--
-- Quem chama e o marcar() de marcas.lua. No OTUI:
--   &identidade: 'nenhuma'     o icone fica sem nada (emblema, icone arrastado)
--   &identidade: 'sem_fundo'   so numeral e losangos, com a arte e a contagem proprias da janela (barra de acoes)
--   &quadroDeItem: true        no pai do icone: o quadro some enquanto o item tem moldura
--
-- O estado de cada icone fica numa tabela (widget.espacoItem): trocar a pagina do inventario refaz 200 espacos de uma vez, e so se mexe
-- no que mudou.
local IMAGENS = '/modules/game_inventario/images/identidade/'
local V = VisualItens
local CLARO = '#ffffff'
local SEM_RECORTE = { x = 0, y = 0, width = 0, height = 0 }

-- e.partes[nome] = { w = widget, e cada valor ja aplicado nele }
local function parte(e, nome, estilo, atras)
    local p = e.partes[nome]
    if not p then
        p = { w = g_ui.createWidget(estilo, e.raiz), visivel = true }
        e.partes[nome] = p
        if atras then -- a moldura fica por cima da faixa dos losangos
            e.raiz:moveChildToIndex(p.w, 1)
        end
    end
    if not p.visivel then
        p.visivel = true
        p.w:setVisible(true)
    end
    return p
end

local function esconderParte(e, nome)
    local p = e.partes[nome]
    if p and p.visivel then
        p.visivel = false
        p.w:setVisible(false)
    end
end

local function imagem(p, arquivo, x, y, largura, altura)
    if p.arquivo ~= arquivo then
        p.arquivo, p.x = arquivo, nil
        p.w:setImageSource(IMAGENS .. arquivo)
    end
    if p.x ~= x or p.y ~= y then
        p.x, p.y = x, y
        p.w:setImageClip({ x = x, y = y, width = largura, height = altura })
    end
end

local function corDaImagem(p, cor)
    if p.cor ~= cor then
        p.cor = cor
        p.w:setImageColor(cor)
    end
end

-- Distancia da borda do lado dado ('setMarginLeft' ou 'setMarginRight') e do alto.
local function lugar(p, lado, x, y, largura, altura)
    if p.mx ~= x or p.my ~= y or p.largura ~= largura then
        p.mx, p.my, p.largura = x, y, largura
        p.w[lado](p.w, x)
        p.w:setMarginTop(y)
        if largura then
            p.w:setSize({ width = largura, height = altura })
        end
    end
end

local function caixa(e, nome, a, coluna, cor, atras)
    local p, lado = parte(e, nome, 'IdentidadeCaixa', atras), V[a].imagem
    imagem(p, nome .. '_' .. a, coluna * lado, 0, lado, lado)
    corDaImagem(p, cor)
    return p
end

-- Imagem do espaco e folga do icone: guardadas ao por o fundo e devolvidas ao tirar. widget.espaco diz aos outros que o fundo e nosso.
local function porFundo(widget, a, cor)
    local s = widget.espaco
    if not s then
        s = { fonte = widget:getImageSource(), clip = widget:getImageClip(), cor = widget:getImageColor(), folga = widget:getPaddingLeft() }
        widget.espaco = s
    end
    if s.arte ~= a then
        s.arte = a
        widget:setImageSource(IMAGENS .. 'fundo_' .. a)
        widget:setImageClip(SEM_RECORTE)
        widget:setPadding(V[a].margem)
    end
    if s.fundo ~= cor then
        s.fundo = cor
        widget:setImageColor(cor)
    end
end

local function tirarFundo(widget)
    local s = widget.espaco
    if s then
        widget.espaco = nil
        widget:setImageSource(s.fonte)
        widget:setImageClip(s.clip)
        widget:setImageColor(s.cor)
        widget:setPadding(s.folga)
    end
end

local function quadro(widget)
    local pai = widget:getParent()
    if not pai or not pai.quadroDeItem then
        return
    end
    local antes = pai.quadroAntes
    if widget.espaco then
        if not antes then
            pai.quadroAntes = { fundo = pai:getBackgroundColor(), borda = pai:getBorderTopWidth() }
            pai:setBackgroundColor('alpha')
            pai:setBorderWidth(0)
        end
    elseif antes then
        pai:setBackgroundColor(antes.fundo)
        pai:setBorderWidth(antes.borda)
        pai.quadroAntes = nil
    end
end

-- O item tem o fundo do tier?
function temIdentidade(widget)
    return widget.espaco ~= nil
end

-- ---------------------------------------------------------------- quantidade
-- O motor escreve a quantidade embaixo a direita. Com a identidade, quem escreve somos nos, no alto a direita.
local motorMostrar, motorContagem = UIItem.setShowCount, UIItem.setDisplayCount

local function contagemNossa(widget, sim)
    if (widget.contagemNossa or false) ~= sim then
        widget.contagemNossa = sim
        motorMostrar(widget, not sim and not widget.semContagem)
    end
end

local function milhar(n)
    if n < 1000 then
        return tostring(n)
    elseif n < 10000 then
        return string.format('%d.%03d', math.floor(n / 1000), n % 1000)
    end
    return math.floor(n / 1000) .. 'K'
end

-- A conta propria da janela (setDisplayCount) aparece mesmo sendo 1; a do item, so de 2 em diante, como no motor.
local function textoDaQuantidade(semContagem, propria, n)
    if semContagem then
        return ''
    elseif propria > 0 then
        return milhar(propria)
    end
    return n > 1 and milhar(n) or ''
end

local function escrever(e, a, s, refinado, tinta)
    if s == '' then
        return esconderParte(e, 'texto')
    end
    local p = parte(e, 'texto', 'IdentidadeTexto')
    local letra = tinta == 'escuro' and not refinado and V[a].fonteEscuro or V[a].fonteClaro
    local cor = refinado and V.refino or CLARO
    if p.letra ~= letra then
        p.letra = letra
        p.w:setFont(letra)
    end
    if p.texto ~= s then
        p.texto = s
        p.w:setText(s)
    end
    if p.cor ~= cor then
        p.cor = cor
        p.w:setColor(cor)
    end
    lugar(p, 'setMarginRight', V[a].texto[1], V[a].texto[2])
end

-- ---------------------------------------------------------------- o espaco inteiro
local function arte(widget)
    local lado = math.min(widget:getWidth(), widget:getHeight())
    if lado < V.ladoMinimo then
        return nil, lado
    end
    return lado <= V.p.ate and 'p' or 'g', lado
end

local function porNumeral(e, a, tier, tinta)
    local p, n = parte(e, 'numerais', 'IdentidadeNumeral'), V[a].numeral
    imagem(p, 'numerais_' .. a, (tier - 1) * n[3] * 2, tinta == 'escuro' and n[4] * 2 or 0, n[3] * 2, n[4] * 2)
    lugar(p, 'setMarginLeft', n[1], n[2], n[3], n[4])
end

local function porPontos(e, a, raridade)
    if raridade <= 0 then
        return esconderParte(e, 'pontos')
    end
    local p, n = parte(e, 'pontos', 'IdentidadePontos'), V[a].pontos
    imagem(p, 'pontos_' .. a, (raridade - 1) * n[3] * 2, 0, n[3] * 2, n[4] * 2)
    corDaImagem(p, V.raridades[raridade].cor)
    lugar(p, 'setMarginRight', n[1], n[2], n[3], n[4])
end

local function porBarra(e, a, dur)
    if not dur then
        return esconderParte(e, 'durabilidade')
    end
    local p, b, d = parte(e, 'durabilidade', 'IdentidadeBarra'), V[a].barra, V.durabilidade
    if p.arte ~= a then
        p.arte = a
        p.w:setMarginLeft(b[1])
        p.w:setMarginRight(b[1])
        p.w:setMarginBottom(b[2])
        p.w:setHeight(b[3])
    end
    local cheio = p.w:getChildById('cheio')
    -- a largura do trilho so existe depois do layout
    local function encher()
        cheio:setWidth(dur > 0 and math.max(1, math.floor((p.w:getWidth() - 2) * dur / 100)) or 0)
    end
    cheio:setVisible(dur > 0)
    cheio:setBackgroundColor(dur > d.mediaAte and d.boa or (dur > d.baixaAte and d.media or d.baixa))
    p.w.onGeometryChange = encher
    encher()
end

function tirarIdentidade(widget)
    local e = widget.espacoItem
    tirarFundo(widget)
    quadro(widget)
    contagemNossa(widget, false)
    if e then
        e.chave = nil
        if e.visivel and not e.raiz:isDestroyed() then
            e.visivel = false
            e.raiz:setVisible(false)
        end
    end
end

-- peca: os campos do texto da peca (lerPeca). Sem tier, o espaco fica como e e so a quantidade muda de lugar. Devolve false se nada mudou.
function porIdentidade(widget, peca)
    local id, jeito = widget:getItemId(), widget.identidade
    local a, lado = arte(widget)
    if not a and lado <= 0 and not widget.semMedida then -- ainda sem layout: tenta de novo quando tiver
        widget.semMedida = true
        addEvent(function()
            if not widget:isDestroyed() then
                marcar(widget)
                widget.semMedida = nil
            end
        end)
    end
    local tier, semFundo = TiersItens[id], jeito == 'sem_fundo'
    if not a or id == 0 or jeito == 'nenhuma' or (semFundo and not tier) then
        return tirarIdentidade(widget)
    end
    if widget.contagemDe ~= id then -- a conta propria vale para o item em que foi posta
        widget.contagemDe, widget.contagemPropria = id, nil
    end
    local e = widget.espacoItem
    if e and e.raiz and e.raiz:isDestroyed() then
        e = nil
    end
    local refino = peca.f or 0
    local s = not semFundo and (refino > 0 and ('+' .. refino) or textoDaQuantidade(widget.semContagem, widget.contagemPropria or 0, widget:getItemCount())) or ''
    -- nada mudou desde a ultima vez (o motor avisa a cada troca de item, mesmo por um igual)
    local chave = string.format('%d%s%s%s|%s|%s|%s|%s', id, a, jeito or '', s, peca.e or '', peca.q or '', peca.r or '', peca.d or '')
    if e and e.chave == chave then
        return false
    end
    local dados = tier and V.tiers[tier]
    local tinta = dados and not semFundo and dados.tinta or 'claro'
    if dados and not semFundo then
        porFundo(widget, a, dados.fundo)
    else
        tirarFundo(widget)
    end
    quadro(widget)
    contagemNossa(widget, not semFundo)
    if not e then
        e = { partes = {} }
        widget.espacoItem = e
    end
    e.chave = chave
    if not e.raiz then
        if not dados and s == '' then -- nada a mostrar: nem cria
            return
        end
        e.raiz, e.visivel = g_ui.createWidget('IdentidadePartes', widget), true
    end
    local folga = widget:getPaddingLeft()
    if e.folga ~= folga then -- as partes ocupam o espaco todo, por fora da folga do icone
        e.folga = folga
        e.raiz:setMargin(-folga)
    end
    if not e.visivel then
        e.visivel = true
        e.raiz:setVisible(true)
    end
    escrever(e, a, s, refino > 0, tinta)
    if not dados then
        for _, nome in ipairs({ 'losangos', 'molduras', 'numerais', 'pontos', 'durabilidade' }) do
            esconderParte(e, nome)
        end
        return
    end
    local comQualidade = V.comQualidade[CategoriasItens[id]]
    local enc = math.min(#V.encantamentos, peca.e or EncItens[id] or 0)
    if enc > 0 or (V.losangosVazios and (EncItens[id] ~= nil or (comQualidade and tier >= V.tierEncanta))) then
        local p, sobe = caixa(e, 'losangos', a, enc, enc > 0 and V.encantamentos[enc].cor or CLARO, true), peca.d and V[a].barra[3] or 0
        if (p.sobe or 0) ~= sobe then -- a barra da durabilidade fica embaixo deles
            p.sobe = sobe
            p.w:setMarginBottom(sobe)
            p.w:setMarginTop(-sobe)
        end
    else
        esconderParte(e, 'losangos')
    end
    if semFundo then
        esconderParte(e, 'molduras')
    else
        local q = comQualidade and math.min(peca.q or 0, #V.qualidades)
        caixa(e, 'molduras', a, q and q + 1 or 0, q and V.qualidades[q].cor or V.semQualidade)
    end
    porNumeral(e, a, tier, tinta)
    porPontos(e, a, semFundo and 0 or math.min(#V.raridades, peca.r or 0))
    porBarra(e, a, peca.d)
end

-- Dica do mouse: todos os niveis que o item tem, por extenso. '' para item sem tier.
function dicaCompleta(id, peca)
    local tier = TiersItens[id]
    if not tier then
        return ''
    end
    local t, comQualidade, linhas = V.textos, V.comQualidade[CategoriasItens[id]], {}
    local function por(texto, ...)
        linhas[#linhas + 1] = string.format(texto, ...)
    end
    por(t.tier, V.tiers[tier].numeral, V.tiers[tier].nome)
    local enc = peca.e or EncItens[id] or 0
    if V.encantamentos[enc] then
        por(t.encantamento, V.encantamentos[enc].nome, enc)
    elseif EncItens[id] or (comQualidade and tier >= V.tierEncanta) then
        por(t.sem_encantamento)
    end
    if comQualidade then
        por(t.qualidade, V.qualidades[math.min(peca.q or 0, #V.qualidades)].nome)
    end
    if V.raridades[peca.r or 0] then
        por(t.raridade, V.raridades[peca.r].nome)
    end
    if (peca.f or 0) > 0 then
        por(t.refino, peca.f)
    end
    if peca.d then
        if peca.d > 0 then
            por(t.durabilidade, peca.d)
        else
            por(t.quebrada)
        end
    end
    return table.concat(linhas, '\n')
end

function iniciarIdentidade()
    g_ui.importStyle('identidade')
    -- a janela continua mandando na contagem: aqui so se guarda o que ela pediu
    function UIItem:setShowCount(sim)
        self.semContagem = not sim
        motorMostrar(self, sim and not self.contagemNossa)
        if self.contagemNossa then
            marcar(self)
        end
    end
    function UIItem:setDisplayCount(n)
        self.contagemDe, self.contagemPropria = self:getItemId(), n
        motorContagem(self, n)
        if self.contagemNossa then
            marcar(self)
        end
    end
end

function terminarIdentidade()
    UIItem.setShowCount, UIItem.setDisplayCount = motorMostrar, motorContagem
end
