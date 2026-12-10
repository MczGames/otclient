-- Arquivo em Latin-1: a fonte do cliente desenha Latin-1 (UTF-8 sai embaralhado).
-- Janela "Criar personagem", aberta pela lista de personagens.
--
-- O jogador escolhe a classe (descrição do papel e arte animada da outfit inicial dela), o sexo e o nome.
-- Decisão do Robson em 26/11/2026: a classe é escolhida na criação (antes era no despertar, nível 8).
--
-- O pedido vai por HTTP ao serviço de contas (ver docs/protocolo.md, "Criar personagem"):
--   POST <url>  {"conta": "...", "senha": "...", "nome": "...", "sexo": 0|1, "looktype": N, "vocacao": N}
--   resposta    {"ok": true}  ou  {"ok": false, "erro": "texto para o jogador"}
-- URL: Services.criarPersonagem, ou http://<host do login>:8089/criar-personagem.

CriarPersonagem = {}

local PORTA_PADRAO = 8089

-- Classes do FUSIONTSU (docs/fusiontsu/classes-e-magias.md, 28/11/2026): Guerreiro, Feiticeiro, Arqueiro e Clérigo (id 'guardiao', o nome mudou em 10/12/2026).
-- vocacao = id em datapack/xml/vocations.xml (1 a 4). Desde 09/12/2026 a roupa não é escolhida: todo personagem nasce no corpo
-- base do paperdoll (251 masculino, 252 feminino) e o visual extra vem dos cosméticos. A arte mostra esse corpo com o kit inicial
-- da classe: data/images/criar_personagem/<id>_<m|f>_<direcao>_<quadro>.png (tools/assets/gerar_arte_criacao.py).
local CORPO_MASCULINO, CORPO_FEMININO = 251, 252
local CLASSES = {
    {
        id = 'guerreiro', vocacao = 1, nome = 'Guerreiro', outfit = 'Guerreiro',
        descricao = 'Linha de frente. Com arma de duas mãos causa mais dano; com arma de uma mão e escudo '
            .. 'aguenta muito castigo e protege o grupo.',
        atributos = 'Vida: muito alta  |  Mana: baixa  |  Skills: armas e escudo'
    },
    {
        id = 'feiticeiro', vocacao = 2, nome = 'Feiticeiro', outfit = 'Feiticeiro',
        descricao = 'Mestre dos elementos e da Ruptura. Com cajado de duas mãos tem o maior dano em área; '
            .. 'com cajado e livro defensivo fica mais resistente.',
        atributos = 'Vida: baixa  |  Mana: muito alta  |  Skills: nível mágico e escudo'
    },
    {
        id = 'arqueiro', vocacao = 3, nome = 'Arqueiro', outfit = 'Arqueiro',
        descricao = 'Ataca de longe com arco ou besta, com flechas infinitas. Para se defender, troca '
            .. 'para lança e escudo.',
        atributos = 'Vida: média  |  Mana: média  |  Skills: distância e escudo'
    },
    {
        id = 'guardiao', vocacao = 4, nome = 'Clérigo', outfit = 'Clérigo',
        descricao = 'Sacerdote de magia branca que luta na linha de frente. Cura e protege o grupo e '
            .. 'ataca com o cajado de luz.',
        atributos = 'Vida: alta  |  Mana: alta  |  Skills: nível mágico e escudo'
    }
}

local janela = nil
local grupoSexo = nil
local grupoClasse = nil
local indiceClasse = 1
local direcao = 2 -- sul
local eventoGiro = nil
local eventoPasso = nil
local quadro = 0 -- 0 parado, 1..4 andar
local pedidoAtivo = false

local function urlServico()
    if Services and Services.criarPersonagem then
        return Services.criarPersonagem
    end
    -- Com login HTTP o G.host e uma URL inteira (ex.: http://127.0.0.1:8088/login): fica so o nome da maquina.
    local host = (G and G.host and G.host ~= '') and G.host or '127.0.0.1'
    host = host:gsub('^%a+://', ''):match('^([^/:]+)') or '127.0.0.1'
    return string.format('http://%s:%d/criar-personagem', host, PORTA_PADRAO)
end

local function mostrarMensagem(texto, cor)
    if not janela then
        return
    end
    janela.mensagem:setColor(cor or '#ff7070')
    janela.mensagem:setText(texto or '')
end

local function sexoEscolhido()
    local w = grupoSexo and grupoSexo:getSelectedWidget()
    if w and w:getId() == 'sexoFeminino' then
        return 0
    end
    return 1
end

local function lookEscolhido()
    return sexoEscolhido() == 0 and CORPO_FEMININO or CORPO_MASCULINO
end

local LETRAS_DIRECAO = { [0] = 'n', [1] = 'l', [2] = 's', [3] = 'o' }

local function desenharQuadro()
    if not janela then
        return
    end
    janela.painelArte.arte:setImageSource(string.format('/images/criar_personagem/%s_%s_%s_%d', CLASSES[indiceClasse].id,
        sexoEscolhido() == 0 and 'f' or 'm', LETRAS_DIRECAO[direcao], quadro))
end

local function atualizarClasse()
    if not janela then
        return
    end
    local c = CLASSES[indiceClasse]
    janela.painelDescricao.tituloClasse:setText(c.nome)
    janela.painelDescricao.descricao:setText(c.descricao)
    janela.painelDescricao.atributos:setText(c.atributos)
end

local function atualizarArte()
    if not janela then
        return
    end
    desenharQuadro()
    janela.painelArte.nomeVisual:setText(CLASSES[indiceClasse].outfit)
end

-- Validação local (o servidor valida de novo): 3 a 20 letras, espaços simples entre palavras,
-- cada palavra começando com maiúscula.
local function validarNome(nome)
    if #nome < 3 or #nome > 20 then
        return false, 'O nome precisa ter de 3 a 20 letras.'
    end
    if not nome:match("^[A-Za-z ]+$") then
        return false, 'Use só letras (sem acento, número ou símbolo).'
    end
    if nome:find('  ') or nome:sub(1, 1) == ' ' or nome:sub(-1) == ' ' then
        return false, 'Não use espaços duplos nem no começo ou no fim.'
    end
    for palavra in nome:gmatch('%S+') do
        if not palavra:sub(1, 1):match('%u') then
            return false, 'Cada palavra do nome começa com letra maiúscula.'
        end
    end
    return true
end

local function aoResponder(dados, erro)
    pedidoAtivo = false
    if not janela then
        return
    end
    janela.botaoCriar:setEnabled(true)

    if erro then
        mostrarMensagem('Servidor de contas fora do ar. Tente mais tarde.')
        g_logger.warning('[CriarPersonagem] erro HTTP: ' .. tostring(erro))
        return
    end

    local resposta = dados
    if type(resposta) ~= 'table' then
        mostrarMensagem('Resposta inválida do servidor de contas.')
        g_logger.warning('[CriarPersonagem] resposta invalida: ' .. tostring(dados))
        return
    end

    if not resposta.ok then
        mostrarMensagem(resposta.erro or 'O servidor recusou o pedido.')
        return
    end

    local nome = janela.campoNome:getText()
    CriarPersonagem.fechar()
    g_settings.set('last-used-character', nome)
    -- Refaz o login para a lista trazer o personagem novo.
    if CharacterList and CharacterList.isVisible() then
        CharacterList.hide(false)
    end
    if EnterGame and EnterGame.relogar then
        EnterGame.relogar()
    end
end

function CriarPersonagem.abrir()
    if janela then
        janela:raise()
        janela:focus()
        return
    end
    janela = g_ui.createWidget('CriarPersonagemWindow', rootWidget)

    grupoSexo = UIRadioGroup.create()
    grupoSexo:addWidget(janela.sexoMasculino)
    grupoSexo:addWidget(janela.sexoFeminino)
    grupoSexo:selectWidget(janela.sexoMasculino)
    grupoSexo.onSelectionChange = function()
        desenharQuadro()                               -- a arte mostra a versão do sexo escolhido
    end

    grupoClasse = UIRadioGroup.create()
    for i, c in ipairs(CLASSES) do
        local botao = g_ui.createWidget('Button', janela.botoesClasse)
        botao:setText(c.nome)
        botao:setFont('verdana-11px-rounded')
        botao.indiceClasse = i
        grupoClasse:addWidget(botao)
    end
    grupoClasse.onSelectionChange = function(_, selecionado)
        if selecionado then
            indiceClasse = selecionado.indiceClasse
            atualizarClasse()
            atualizarArte()
        end
        -- destaque da classe escolhida (o estado "checked" do botao quase nao aparece)
        for _, botao in ipairs(janela.botoesClasse:getChildren()) do
            botao:setColor(botao == selecionado and '#ffd75e' or '#dfdfdf')
        end
    end
    indiceClasse = 1
    grupoClasse:selectWidget(janela.botoesClasse:getChildByIndex(1))
    atualizarClasse()

    direcao = 2
    atualizarArte()
    mostrarMensagem('')

    -- O boneco anda no lugar; para ver os outros lados, o botão "Girar" (sem rotação automática, pedido de 26/11/2026).
    quadro = 1
    eventoPasso = cycleEvent(function()
        quadro = (quadro % 4) + 1
        desenharQuadro()
    end, 180)

    janela:show()
    janela:raise()
    janela:focus()
    janela.campoNome:focus()
end

function CriarPersonagem.fechar()
    if eventoGiro then
        removeEvent(eventoGiro)
        eventoGiro = nil
    end
    if eventoPasso then
        removeEvent(eventoPasso)
        eventoPasso = nil
    end
    if grupoSexo then
        grupoSexo:destroy()
        grupoSexo = nil
    end
    if grupoClasse then
        grupoClasse:destroy()
        grupoClasse = nil
    end
    if janela then
        janela:destroy()
        janela = nil
    end
    pedidoAtivo = false
end

function CriarPersonagem.girar()
    if not janela then
        return
    end
    -- norte(0) -> leste(1) -> sul(2) -> oeste(3)
    direcao = (direcao + 1) % 4
    desenharQuadro()
end

function CriarPersonagem.confirmar()
    if not janela or pedidoAtivo then
        return
    end
    local nome = janela.campoNome:getText()
    local valido, motivo = validarNome(nome)
    if not valido then
        mostrarMensagem(motivo)
        return
    end
    if not G or not G.account or G.account == '' then
        mostrarMensagem('Entre na conta antes de criar um personagem.')
        return
    end

    pedidoAtivo = true
    janela.botaoCriar:setEnabled(false)
    mostrarMensagem('Criando o personagem...', '#c0c0c0')

    HTTP.postJSON(urlServico(), {
        conta = G.account,
        senha = G.password,
        nome = nome,
        sexo = sexoEscolhido(),
        looktype = lookEscolhido(),
        vocacao = CLASSES[indiceClasse].vocacao
    }, aoResponder)
end

function CriarPersonagem.terminar()
    CriarPersonagem.fechar()
end
