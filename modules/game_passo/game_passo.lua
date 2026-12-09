-- Fusion Legacy: quadro de andar pela distancia andada (04/12/2026).
--
-- O cliente trocava o quadro de andar por tempo (ate 80 ms): o boneco andava 12,5 px por quadro no nivel 1 e ate 32 px
-- nos niveis altos, e o pe de apoio desenhado deslizava esse tanto no chao. Com a troca pela distancia, o deslize fica
-- fixo em qualquer velocidade. Medido no cliente de teste (base masculina e Guerreiro, nivel 1): de frente e de costas
-- o pe passou de 9,5-11,6 para 6,2-7,6 px por troca de quadro; de perfil ficou igual ou melhor.
--
-- PX_HORIZONTAL vale para leste e oeste (os desenhos de perfil ja trazem a passada lateral); PX_VERTICAL para norte e
-- sul (os desenhos de frente e de costas nao recuam o pe). 0 nos dois = comportamento antigo (quadro por tempo).
-- Outfit com passada propria: g_game.setOutfitWalkFramePixels(looktype, px) (0 tira o valor proprio).

local PX_HORIZONTAL = 12
local PX_VERTICAL = 8

-- Passada propria (px de chao por quadro, nas 4 direcoes). Os corpos padrao do paperdoll (PixelLab, 4 quadros de andar)
-- dao um passo de perfil de 38 px (251) e 44 px (252) entre os dois quadros de apoio: com 12/8 as pernas giravam 1,5 vez
-- mais rapido que o chao de lado e mais de 2 vezes de frente (09/12/2026). Com metade do passo por quadro o pe de apoio
-- fica parado de lado e o ritmo e o mesmo nas 4 direcoes. As camadas de equipamento usam o quadro do corpo.
local PASSADA_PROPRIA = {
  [251] = 19, -- corpo padrao masculino
  [252] = 22, -- corpo padrao feminino
}

local function aplicar()
  if not g_game.setWalkFramePixels then
    return -- executavel antigo, sem a opcao: fica o quadro por tempo
  end
  g_game.setWalkFramePixels(PX_HORIZONTAL)
  g_game.setWalkFramePixelsVertical(PX_VERTICAL)
  if g_game.setOutfitWalkFramePixels then
    for looktype, px in pairs(PASSADA_PROPRIA) do
      g_game.setOutfitWalkFramePixels(looktype, px)
    end
  end
end

function init()
  connect(g_game, { onGameStart = aplicar })
  if g_game.isOnline() then
    aplicar()
  end
end

function terminate()
  disconnect(g_game, { onGameStart = aplicar })
  if g_game.setWalkFramePixels then
    g_game.setWalkFramePixels(0)
    g_game.setWalkFramePixelsVertical(0)
  end
  if g_game.setOutfitWalkFramePixels then
    for looktype in pairs(PASSADA_PROPRIA) do
      g_game.setOutfitWalkFramePixels(looktype, 0)
    end
  end
end
