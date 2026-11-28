SpelllistSettings = {
    ['Default'] = {
        iconFile = '/images/game/spells/spell-icons-32x32',
        iconsForGameCooldown = '/images/game/spells/spell-icons-20x20',
        iconSize = {
            width = 32,
            height = 32
        },
        iconSizeCooldown = {
            width = 20,
            height = 22
        },
        spellListWidth = 210,
        spellWindowWidth = 550,
    }
}

-- GERADO por tools/assets/gerar_spells_cliente.py.
SpellInfo = { Default = {
    ["Investida"] = { id = 1, name = "Investida", words = "!magia investida", type = 'Instant', level = 1, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 7000}, needTarget = false, parameter = false, range = 4, exhaustion = 7000, premium = false, vocations = {1}, special = false, source = 0, description = "Avança até um tile livre adjacente ao alvo.", custo = '8 de mana' },
    ["Redemoinho"] = { id = 2, name = "Redemoinho", words = "!magia redemoinho", type = 'Instant', level = 5, mana = 12, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 8000}, needTarget = false, parameter = false, range = 0, exhaustion = 8000, premium = false, vocations = {1}, special = false, source = 0, description = "Gira a arma e atinge os inimigos ao redor.", custo = '12 de mana' },
    ["Golpe Sedento"] = { id = 3, name = "Golpe Sedento", words = "!magia golpe_sedento", type = 'Instant', level = 10, mana = 12, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 7000}, needTarget = false, parameter = false, range = 1, exhaustion = 7000, premium = false, vocations = {1}, special = false, source = 0, description = "Fere o alvo e cura o guerreiro em 30% do dano causado.", custo = '12 de mana' },
    ["Quebra-Escudo"] = { id = 4, name = "Quebra-Escudo", words = "!magia quebra_escudo", type = 'Instant', level = 20, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 12000}, needTarget = false, parameter = false, range = 1, exhaustion = 12000, premium = false, vocations = {1}, special = false, source = 0, description = "Reduz a defesa do alvo em 20% por 6 s.", custo = '10 de mana' },
    ["Varredura de Ardósia"] = { id = 5, name = "Varredura de Ardósia", words = "!magia varredura_de_ardosia", type = 'Instant', level = 20, mana = 11, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 11000}, needTarget = false, parameter = false, range = 0, exhaustion = 11000, premium = false, vocations = {1}, special = false, source = 0, description = "Arranca lascas do chão, fere os inimigos e empurra cada um 1 tile se o destino estiver livre.", custo = '11 de mana' },
    ["Provocar"] = { id = 6, name = "Provocar", words = "!magia provocar", type = 'Instant', level = 35, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 10000}, needTarget = false, parameter = false, range = 4, exhaustion = 10000, premium = false, vocations = {1}, special = false, source = 0, description = "Força um monstro a mirar o guerreiro por 4 s.", custo = '8 de mana' },
    ["Muralha"] = { id = 7, name = "Muralha", words = "!magia muralha", type = 'Instant', level = 50, mana = 14, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 30000}, needTarget = false, parameter = false, range = 0, exhaustion = 30000, premium = false, vocations = {1}, special = false, source = 0, description = "Reduz em 40% o dano recebido por 8 s.", custo = '14 de mana' },
    ["Elo de Sangue"] = { id = 8, name = "Elo de Sangue", words = "!magia elo_de_sangue", type = 'Instant', level = 0, mana = 14, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 24000}, needTarget = false, parameter = false, range = 4, exhaustion = 24000, premium = false, vocations = {1}, special = false, source = 0, description = "Transfere ao guerreiro 30% do dano recebido pelo aliado por 6 s enquanto estiverem ao alcance.", custo = '14 de mana' },
    ["Interpor Escudo"] = { id = 9, name = "Interpor Escudo", words = "!magia interpor_escudo", type = 'Instant', level = 0, mana = 12, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 18000}, needTarget = false, parameter = false, range = 1, exhaustion = 18000, premium = false, vocations = {1}, special = false, source = 0, description = "Bloqueia o próximo projétil de um inimigo contra o aliado em até 4 s.", custo = '12 de mana' },
    ["Salto Esmagador"] = { id = 10, name = "Salto Esmagador", words = "!magia salto_esmagador", type = 'Instant', level = 70, mana = 16, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 14000}, needTarget = false, parameter = false, range = 4, exhaustion = 14000, premium = false, vocations = {1}, special = false, source = 0, description = "Salta e atordoa os inimigos na área de impacto por 1 s.", custo = '16 de mana' },
    ["Avanço da Brecha"] = { id = 11, name = "Avanço da Brecha", words = "!magia avanco_da_brecha", type = 'Instant', level = 70, mana = 12, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 13000}, needTarget = false, parameter = false, range = 0, exhaustion = 13000, premium = false, vocations = {1}, special = false, source = 0, description = "Usa o impulso de um fragmento para avançar até o último tile livre antes de um obstáculo.", custo = '12 de mana' },
    ["Grito de Guerra"] = { id = 12, name = "Grito de Guerra", words = "!magia grito_de_guerra", type = 'Instant', level = 100, mana = 16, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 25000}, needTarget = false, parameter = false, range = 0, exhaustion = 25000, premium = false, vocations = {1}, special = false, source = 0, description = "Aumenta em 15% o dano do guerreiro e dos membros do grupo na área por 6 s.", custo = '16 de mana' },
    ["Corrente"] = { id = 13, name = "Corrente", words = "!magia corrente", type = 'Instant', level = 0, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 12000}, needTarget = false, parameter = false, range = 5, exhaustion = 12000, premium = false, vocations = {1}, special = false, source = 0, description = "Puxa o inimigo até 3 tiles na direção do guerreiro, até o último tile livre.", custo = '10 de mana' },
    ["Ressonância da Bigorna"] = { id = 14, name = "Ressonância da Bigorna", words = "!magia ressonancia_da_bigorna", type = 'Instant', level = 0, mana = 18, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 24000}, needTarget = false, parameter = false, range = 0, exhaustion = 24000, premium = false, vocations = {1}, special = false, source = 0, description = "Por até 5 s, o próximo golpe corpo a corpo recebido faz a armadura ressoar e atingir os inimigos na área.", custo = '18 de mana' },
    ["Pulso da Bigorna"] = { id = 15, name = "Pulso da Bigorna", words = "!magia pulso_da_bigorna", type = 'Instant', level = 12, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 4000}, needTarget = false, parameter = false, range = 1, exhaustion = 4000, premium = false, vocations = {1}, special = false, source = 0, description = "Fere o inimigo e ganha uma carga por acerto. Cada carga concede 8% de velocidade e 5% de resistência física, até 3. As cargas duram 8 s desde o último acerto e somem fora de combate.", custo = '9 de mana' },
    ["Talho de Ardósia"] = { id = 16, name = "Talho de Ardósia", words = "!magia talho_de_ardosia", type = 'Instant', level = 55, mana = 11, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 4000}, needTarget = false, parameter = false, range = 1, exhaustion = 4000, premium = false, vocations = {1}, special = false, source = 0, description = "Corta e provoca sangramento a cada segundo por 6 s. Cada carga reduz em 8% a cura recebida pelo alvo, até 3 cargas.", custo = '11 de mana' },
    ["Lâmina do Fragmento Errante"] = { id = 17, name = "Lâmina do Fragmento Errante", words = "!magia lamina_do_fragmento_errante", type = 'Instant', level = 115, mana = 18, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 12000}, needTarget = false, parameter = false, range = 4, exhaustion = 12000, premium = false, vocations = {1}, special = false, source = 0, description = "Arremessa uma lâmina que vai e volta, podendo ferir o mesmo inimigo nas duas passagens. Converte 25% do dano causado em vida.", custo = '18 de mana' },
    ["Fúria do Desperto"] = { id = 18, name = "Fúria do Desperto", words = "!magia furia_do_desperto", type = 'Instant', level = 130, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 60000}, needTarget = false, parameter = false, range = 1, exhaustion = 60000, premium = false, vocations = {1}, special = false, source = 0, description = "Canaliza fragmentos por 8 s. Os próximos quatro ataques básicos acertados causam dano adicional ao alvo de cada golpe.", custo = '35 de mana' },
    ["Bastião Inabalável"] = { id = 19, name = "Bastião Inabalável", words = "!magia bastiao_inabalavel", type = 'Instant', level = 100, mana = 36, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 60000}, needTarget = false, parameter = false, range = 0, exhaustion = 60000, premium = false, vocations = {1}, special = false, source = 0, description = "Reduz em 50% o dano recebido por 8 s e provoca os monstros em 3x3. Protege contra empurrões de jogadores e controles das Supremas.", custo = '36 de mana' },
    ["Terremoto da Ruptura"] = { id = 20, name = "Terremoto da Ruptura", words = "!magia terremoto_da_ruptura", type = 'Instant', level = 160, mana = 42, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 60000}, needTarget = false, parameter = false, range = 0, exhaustion = 60000, premium = false, vocations = {1}, special = false, source = 0, description = "Golpeia o chão em três ondas com 1 s de intervalo. O primeiro acerto em cada inimigo o imobiliza por 2 s.", custo = '42 de mana' },
    ["Bola de Fogo"] = { id = 21, name = "Bola de Fogo", words = "!magia bola_de_fogo", type = 'Instant', level = 1, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 3000}, needTarget = false, parameter = false, range = 6, exhaustion = 3000, premium = false, vocations = {2}, special = false, source = 0, description = "Lança um projétil de fogo contra o alvo.", custo = '6 de mana' },
    ["Explosão de Gelo"] = { id = 22, name = "Explosão de Gelo", words = "!magia explosao_de_gelo", type = 'Instant', level = 5, mana = 12, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 6000}, needTarget = false, parameter = false, range = 5, exhaustion = 6000, premium = false, vocations = {2}, special = false, source = 0, description = "Fere os inimigos e reduz sua velocidade em 30% por 3 s.", custo = '12 de mana' },
    ["Raio Arcano"] = { id = 23, name = "Raio Arcano", words = "!magia raio_arcano", type = 'Instant', level = 10, mana = 11, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 10000}, needTarget = false, parameter = false, range = 6, exhaustion = 10000, premium = false, vocations = {2}, special = false, source = 0, description = "Concentra um raio em um único inimigo.", custo = '11 de mana' },
    ["Corrente Elétrica"] = { id = 24, name = "Corrente Elétrica", words = "!magia corrente_eletrica", type = 'Instant', level = 20, mana = 13, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 9000}, needTarget = false, parameter = false, range = 5, exhaustion = 9000, premium = false, vocations = {2}, special = false, source = 0, description = "Atinge até três inimigos distintos. Cada salto perde 20 pontos de poder.", custo = '13 de mana' },
    ["Fusão Elemental"] = { id = 25, name = "Fusão Elemental", words = "!magia fusao_elemental", type = 'Instant', level = 35, mana = 17, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 14000}, needTarget = false, parameter = false, range = 6, exhaustion = 14000, premium = false, vocations = {2}, special = false, source = 0, description = "Combina os elementos das duas últimas conjurações elementais em um golpe contra o alvo.", custo = '17 de mana' },
    ["Veio de Geada"] = { id = 26, name = "Veio de Geada", words = "!magia veio_de_geada", type = 'Instant', level = 35, mana = 13, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 16000}, needTarget = false, parameter = false, range = 3, exhaustion = 16000, premium = false, vocations = {2}, special = false, source = 0, description = "Faz brotar um veio congelado por 5 s. Inimigos sobre a linha têm a velocidade reduzida em 40%.", custo = '13 de mana' },
    ["Prisão Dimensional"] = { id = 27, name = "Prisão Dimensional", words = "!magia prisao_dimensional", type = 'Instant', level = 50, mana = 14, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 18000}, needTarget = false, parameter = false, range = 5, exhaustion = 18000, premium = false, vocations = {2}, special = false, source = 0, description = "Imobiliza o inimigo por 3 s.", custo = '14 de mana' },
    ["Portal"] = { id = 28, name = "Portal", words = "!magia portal", type = 'Instant', level = 0, mana = 12, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 14000}, needTarget = false, parameter = false, range = 5, exhaustion = 14000, premium = false, vocations = {2}, special = false, source = 0, description = "Teleporta o feiticeiro para o tile escolhido no mesmo andar.", custo = '12 de mana' },
    ["Refração de Quartzo"] = { id = 29, name = "Refração de Quartzo", words = "!magia refracao_de_quartzo", type = 'Instant', level = 0, mana = 14, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 19000}, needTarget = false, parameter = false, range = 0, exhaustion = 19000, premium = false, vocations = {2}, special = false, source = 0, description = "Ergue uma lâmina de quartzo que absorve o próximo acerto mágico de um inimigo em até 4 s.", custo = '14 de mana' },
    ["Fenda"] = { id = 30, name = "Fenda", words = "!magia fenda", type = 'Instant', level = 70, mana = 16, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 16000}, needTarget = false, parameter = false, range = 5, exhaustion = 16000, premium = false, vocations = {2}, special = false, source = 0, description = "Fere o inimigo a cada segundo e reduz a cura que ele recebe em 25% por 5 s.", custo = '16 de mana' },
    ["Braseiro da Ruptura"] = { id = 31, name = "Braseiro da Ruptura", words = "!magia braseiro_da_ruptura", type = 'Instant', level = 70, mana = 14, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 12000}, needTarget = false, parameter = false, range = 5, exhaustion = 12000, premium = false, vocations = {2}, special = false, source = 0, description = "Planta um fragmento que explode quando um inimigo pisa no tile em até 8 s.", custo = '14 de mana' },
    ["Escudo de Mana"] = { id = 32, name = "Escudo de Mana", words = "!magia escudo_de_mana", type = 'Instant', level = 100, mana = 18, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 25000}, needTarget = false, parameter = false, range = 0, exhaustion = 25000, premium = false, vocations = {2}, special = false, source = 0, description = "Por até 6 s, 50% do dano recebido é absorvido na proporção de 1 mana por ponto, até o recurso acabar.", custo = '18 de mana' },
    ["Meteoro"] = { id = 33, name = "Meteoro", words = "!magia meteoro", type = 'Instant', level = 0, mana = 24, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 22000}, needTarget = false, parameter = false, range = 6, exhaustion = 22000, premium = false, vocations = {2}, special = false, source = 0, description = "Faz cair um meteoro que fere todos os inimigos na área.", custo = '24 de mana' },
    ["Contrapulso Primordial"] = { id = 34, name = "Contrapulso Primordial", words = "!magia contrapulso_primordial", type = 'Instant', level = 0, mana = 18, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 24000}, needTarget = false, parameter = false, range = 4, exhaustion = 24000, premium = false, vocations = {2}, special = false, source = 0, description = "Envia uma onda de antirressonância que interrompe uma conjuração inimiga em andamento.", custo = '18 de mana' },
    ["Cortina de Brasas da Ruptura"] = { id = 35, name = "Cortina de Brasas da Ruptura", words = "!magia cortina_de_brasas", type = 'Instant', level = 25, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 14000}, needTarget = false, parameter = false, range = 5, exhaustion = 14000, premium = false, vocations = {2}, special = false, source = 0, description = "Acende uma linha de campos por 5 s. Inimigos que atravessam as brasas sofrem queimaduras.", custo = '15 de mana' },
    ["Geada do Céu Partido"] = { id = 36, name = "Geada do Céu Partido", words = "!magia geada_do_ceu_partido", type = 'Instant', level = 45, mana = 14, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 15000}, needTarget = false, parameter = false, range = 0, exhaustion = 15000, premium = false, vocations = {2}, special = false, source = 0, description = "Fere os inimigos próximos, imobiliza por 1 s e reduz a velocidade em 35% por 3 s.", custo = '14 de mana' },
    ["Marca do Vazio Primordial"] = { id = 37, name = "Marca do Vazio Primordial", words = "!magia marca_do_vazio_primordial", type = 'Instant', level = 80, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 2000}, needTarget = false, parameter = false, range = 5, exhaustion = 2000, premium = false, vocations = {2}, special = false, source = 0, description = "Marca o inimigo por 10 s e causa dano a cada segundo por carga. Acumula até 5 cargas por feiticeiro e renova a duração ao reaplicar.", custo = '8 de mana' },
    ["Estilhaço do Vazio"] = { id = 38, name = "Estilhaço do Vazio", words = "!magia estilhaco_do_vazio", type = 'Instant', level = 120, mana = 18, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 10000}, needTarget = false, parameter = false, range = 5, exhaustion = 10000, premium = false, vocations = {2}, special = false, source = 0, description = "Consome as cargas da sua Marca do Vazio Primordial e as detona de uma vez. Sem cargas, o estilhaço causa dano reduzido.", custo = '18 de mana' },
    ["Fio da Luz Extinta"] = { id = 39, name = "Fio da Luz Extinta", words = "!magia fio_da_luz_extinta", type = 'Instant', level = 145, mana = 18, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 13000}, needTarget = false, parameter = false, range = 6, exhaustion = 13000, premium = false, vocations = {2}, special = false, source = 0, description = "Drena a vida do inimigo e restaura a vida do feiticeiro em 45% do dano causado.", custo = '18 de mana' },
    ["Tempestade Elemental"] = { id = 40, name = "Tempestade Elemental", words = "!magia tempestade_elemental", type = 'Instant', level = 130, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 60000}, needTarget = false, parameter = false, range = 6, exhaustion = 60000, premium = false, vocations = {2}, special = false, source = 0, description = "Três ondas, separadas por 1 s, ferem os inimigos na área. A geada reduz a velocidade em 30% por 2 s, o vento puxa 1 tile para o centro se houver espaço e o fogo encerra a tempestade.", custo = '40 de mana' },
    ["Barreira Primordial"] = { id = 41, name = "Barreira Primordial", words = "!magia barreira_primordial", type = 'Instant', level = 100, mana = 36, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 60000}, needTarget = false, parameter = false, range = 0, exhaustion = 60000, premium = false, vocations = {2}, special = false, source = 0, description = "Absorve até 180 pontos de dano por 6 s e devolve 20% do dano absorvido a agressores válidos.", custo = '36 de mana' },
    ["Colapso Dimensional"] = { id = 42, name = "Colapso Dimensional", words = "!magia colapso_dimensional", type = 'Instant', level = 160, mana = 48, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 60000}, needTarget = false, parameter = false, range = 6, exhaustion = 60000, premium = false, vocations = {2}, special = false, source = 0, description = "Canaliza por 2 s e concentra a ruptura em um inimigo, imobilizando-o por 2 s.", custo = '48 de mana' },
    ["Tiro Perfurante"] = { id = 43, name = "Tiro Perfurante", words = "!magia tiro_perfurante", type = 'Instant', level = 1, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 5000}, needTarget = false, parameter = false, range = 6, exhaustion = 5000, premium = false, vocations = {3}, special = false, source = 0, description = "O projétil atravessa os inimigos em fila e fere cada um.", custo = '6 de mana' },
    ["Chuva de Flechas"] = { id = 44, name = "Chuva de Flechas", words = "!magia chuva_de_flechas", type = 'Instant', level = 5, mana = 12, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 10000}, needTarget = false, parameter = false, range = 6, exhaustion = 10000, premium = false, vocations = {3}, special = false, source = 0, description = "Dispara uma saraivada que fere os inimigos na área.", custo = '12 de mana' },
    ["Tiro Certeiro"] = { id = 45, name = "Tiro Certeiro", words = "!magia tiro_certeiro", type = 'Instant', level = 10, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 9000}, needTarget = false, parameter = false, range = 7, exhaustion = 9000, premium = false, vocations = {3}, special = false, source = 0, description = "Dispara um projétil de acerto crítico garantido.", custo = '10 de mana' },
    ["Marca do Caçador"] = { id = 46, name = "Marca do Caçador", words = "!magia marca_do_cacador", type = 'Instant', level = 20, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 18000}, needTarget = false, parameter = false, range = 7, exhaustion = 18000, premium = false, vocations = {3}, special = false, source = 0, description = "Por 6 s, aumenta em 15% o dano do grupo contra o alvo.", custo = '9 de mana' },
    ["Flecha de Contrapeso"] = { id = 47, name = "Flecha de Contrapeso", words = "!magia flecha_de_contrapeso", type = 'Instant', level = 20, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 12000}, needTarget = false, parameter = false, range = 6, exhaustion = 12000, premium = false, vocations = {3}, special = false, source = 0, description = "A ponta lastrada empurra o inimigo até 2 tiles na direção do disparo, até o último tile livre.", custo = '9 de mana' },
    ["Rolamento"] = { id = 48, name = "Rolamento", words = "!magia rolamento", type = 'Instant', level = 35, mana = 7, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 8000}, needTarget = false, parameter = false, range = 0, exhaustion = 8000, premium = false, vocations = {3}, special = false, source = 0, description = "Esquiva para a direção escolhida.", custo = '7 de mana' },
    ["Armadilha de Gelo"] = { id = 49, name = "Armadilha de Gelo", words = "!magia armadilha_de_gelo", type = 'Instant', level = 50, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 14000}, needTarget = false, parameter = false, range = 3, exhaustion = 14000, premium = false, vocations = {3}, special = false, source = 0, description = "Dura até 10 s e imobiliza por 2 s o primeiro inimigo que pisar nela.", custo = '10 de mana' },
    ["Véu de Pólen"] = { id = 50, name = "Véu de Pólen", words = "!magia veu_de_polen", type = 'Instant', level = 50, mana = 13, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 20000}, needTarget = false, parameter = false, range = 0, exhaustion = 20000, premium = false, vocations = {3}, special = false, source = 0, description = "Espalha pólen das Florestas Antigas por 5 s, reduzindo em 25% o dano de projéteis contra aliados dentro da área.", custo = '13 de mana' },
    ["Armadilha de Veneno"] = { id = 51, name = "Armadilha de Veneno", words = "!magia armadilha_de_veneno", type = 'Instant', level = 70, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 14000}, needTarget = false, parameter = false, range = 3, exhaustion = 14000, premium = false, vocations = {3}, special = false, source = 0, description = "Dura até 10 s e envenena por 5 s o primeiro inimigo que pisar nela.", custo = '10 de mana' },
    ["Rede"] = { id = 52, name = "Rede", words = "!magia rede", type = 'Instant', level = 100, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 12000}, needTarget = false, parameter = false, range = 5, exhaustion = 12000, premium = false, vocations = {3}, special = false, source = 0, description = "Imobiliza o inimigo por 2 s.", custo = '8 de mana' },
    ["Chamar Lobo"] = { id = 53, name = "Chamar Lobo", words = "!magia chamar_lobo", type = 'Instant', level = 0, mana = 16, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 30000}, needTarget = false, parameter = false, range = 1, exhaustion = 30000, premium = false, vocations = {3}, special = false, source = 0, description = "Invoca por 12 s um lobo que ataca o alvo do arqueiro.", custo = '16 de mana' },
    ["Corda de Travessia"] = { id = 54, name = "Corda de Travessia", words = "!magia corda_de_travessia", type = 'Instant', level = 0, mana = 11, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 15000}, needTarget = false, parameter = false, range = 0, exhaustion = 15000, premium = false, vocations = {3}, special = false, source = 0, description = "Salta sobre o tile intermediário, inclusive se houver uma criatura nele. Paredes bloqueiam a travessia.", custo = '11 de mana' },
    ["Flecha Explosiva"] = { id = 55, name = "Flecha Explosiva", words = "!magia flecha_explosiva", type = 'Instant', level = 0, mana = 14, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 14000}, needTarget = false, parameter = false, range = 6, exhaustion = 14000, premium = false, vocations = {3}, special = false, source = 0, description = "Conjura uma flecha que explode no impacto e fere os inimigos ao redor do alvo.", custo = '14 de mana' },
    ["Flecha de Âmbar"] = { id = 56, name = "Flecha de Âmbar", words = "!magia flecha_de_ambar", type = 'Instant', level = 0, mana = 14, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 16000}, needTarget = false, parameter = false, range = 7, exhaustion = 16000, premium = false, vocations = {3}, special = false, source = 0, description = "Conjura uma flecha cuja ponta de resina cristalizada estilhaça no impacto. O golpe causa 40% a mais de dano se o alvo estiver imobilizado.", custo = '14 de mana' },
    ["Leque das Folhas de Âmbar"] = { id = 57, name = "Leque das Folhas de Âmbar", words = "!magia leque_das_folhas_de_ambar", type = 'Instant', level = 15, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 6000}, needTarget = false, parameter = false, range = 4, exhaustion = 6000, premium = false, vocations = {3}, special = false, source = 0, description = "Dispara três flechas em leque. Cada flecha atinge o primeiro inimigo em sua trajetória.", custo = '9 de mana' },
    ["Recuo das Geleiras"] = { id = 58, name = "Recuo das Geleiras", words = "!magia recuo_das_geleiras", type = 'Instant', level = 40, mana = 12, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 12000}, needTarget = false, parameter = false, range = 6, exhaustion = 12000, premium = false, vocations = {3}, special = false, source = 0, description = "Dispara uma flecha gelada que reduz em 35% a velocidade do inimigo por 3 s. Em seguida recua até 2 tiles livres.", custo = '12 de mana' },
    ["Ponta da Vigília Antiga"] = { id = 59, name = "Ponta da Vigília Antiga", words = "!magia ponta_da_vigilia_antiga", type = 'Instant', level = 65, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 3000}, needTarget = false, parameter = false, range = 2, exhaustion = 3000, premium = false, vocations = {3}, special = false, source = 0, description = "Estoca o inimigo e ganha uma carga por acerto por 8 s, até 3 cargas. Cada carga dá 6% a mais de dano nos ataques básicos e reduz o intervalo entre eles em 5%, enquanto usar lança e escudo.", custo = '9 de mana' },
    ["Travessia do Galho Partido"] = { id = 60, name = "Travessia do Galho Partido", words = "!magia travessia_do_galho_partido", type = 'Instant', level = 105, mana = 13, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 13000}, needTarget = false, parameter = false, range = 3, exhaustion = 13000, premium = false, vocations = {3}, special = false, source = 0, description = "Avança até 3 tiles em linha reta, ferindo os inimigos no caminho. Precisa terminar em um tile livre.", custo = '13 de mana' },
    ["Flecha de Fenda Mineral"] = { id = 61, name = "Flecha de Fenda Mineral", words = "!magia flecha_de_fenda_mineral", type = 'Instant', level = 135, mana = 16, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 15000}, needTarget = false, parameter = false, range = 7, exhaustion = 15000, premium = false, vocations = {3}, special = false, source = 0, description = "Dispara uma flecha pesada que reduz a armadura do inimigo em 25% por 6 s. No piloto, o efeito beneficia o dano físico do livro.", custo = '16 de mana' },
    ["Disparo do Núcleo"] = { id = 62, name = "Disparo do Núcleo", words = "!magia disparo_do_nucleo", type = 'Instant', level = 130, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 60000}, needTarget = false, parameter = false, range = 8, exhaustion = 60000, premium = false, vocations = {3}, special = false, source = 0, description = "Conjura uma flecha com a energia do Núcleo e ignora 30% da armadura do inimigo atingido.", custo = '35 de mana' },
    ["Passo Fantasma"] = { id = 63, name = "Passo Fantasma", words = "!magia passo_fantasma", type = 'Instant', level = 100, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 60000}, needTarget = false, parameter = false, range = 0, exhaustion = 60000, premium = false, vocations = {3}, special = false, source = 0, description = "Torna o arqueiro invisível por 3 s. Os três tiros críticos ainda estão em desenvolvimento.", custo = '30 de mana' },
    ["Céu de Flechas"] = { id = 64, name = "Céu de Flechas", words = "!magia ceu_de_flechas", type = 'Instant', level = 160, mana = 44, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 60000}, needTarget = false, parameter = false, range = 7, exhaustion = 60000, premium = false, vocations = {3}, special = false, source = 0, description = "Faz chover flechas na área do alvo, com um impacto por segundo durante 4 s.", custo = '44 de mana' },
    ["Cura"] = { id = 65, name = "Cura", words = "!magia cura", type = 'Instant', level = 1, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[2] = 4000}, needTarget = false, parameter = false, range = 5, exhaustion = 4000, premium = false, vocations = {4}, special = false, source = 0, description = "Restaura vida de um aliado.", custo = '8 de mana' },
    ["Cura em Área"] = { id = 66, name = "Cura em Área", words = "!magia cura_em_area", type = 'Instant', level = 5, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[2] = 10000}, needTarget = false, parameter = false, range = 0, exhaustion = 10000, premium = false, vocations = {4}, special = false, source = 0, description = "Restaura a vida dos aliados na área.", custo = '15 de mana' },
    ["Regeneração"] = { id = 67, name = "Regeneração", words = "!magia regeneracao", type = 'Instant', level = 10, mana = 11, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[2] = 12000}, needTarget = false, parameter = false, range = 5, exhaustion = 12000, premium = false, vocations = {4}, special = false, source = 0, description = "Restaura a vida do aliado a cada segundo, por 5 s.", custo = '11 de mana' },
    ["Purificar"] = { id = 68, name = "Purificar", words = "!magia purificar", type = 'Instant', level = 20, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[2] = 12000}, needTarget = false, parameter = false, range = 5, exhaustion = 12000, premium = false, vocations = {4}, special = false, source = 0, description = "Remove efeitos negativos de um aliado.", custo = '10 de mana' },
    ["Última Chama"] = { id = 69, name = "Última Chama", words = "!magia ultima_chama", type = 'Instant', level = 0, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 120000}, needTarget = false, parameter = false, range = 5, exhaustion = 120000, premium = false, vocations = {4}, special = false, source = 0, description = "Por até 6 s, o primeiro golpe letal deixa o aliado com 1 ponto de vida.", custo = '25 de mana' },
    ["Escudo Rúnico"] = { id = 70, name = "Escudo Rúnico", words = "!magia escudo_runico", type = 'Instant', level = 35, mana = 13, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 15000}, needTarget = false, parameter = false, range = 5, exhaustion = 15000, premium = false, vocations = {4}, special = false, source = 0, description = "Absorve até 70 pontos de dano recebido pelo aliado durante 6 s.", custo = '13 de mana' },
    ["Runa de Fúria"] = { id = 71, name = "Runa de Fúria", words = "!magia runa_de_furia", type = 'Instant', level = 50, mana = 14, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 20000}, needTarget = false, parameter = false, range = 4, exhaustion = 20000, premium = false, vocations = {4}, special = false, source = 0, description = "Aumenta em 15% o dano dos aliados na área ao conjurar por 6 s.", custo = '14 de mana' },
    ["Runa de Vento"] = { id = 72, name = "Runa de Vento", words = "!magia runa_de_vento", type = 'Instant', level = 70, mana = 12, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 18000}, needTarget = false, parameter = false, range = 4, exhaustion = 18000, premium = false, vocations = {4}, special = false, source = 0, description = "Aumenta em 25% a velocidade dos aliados na área ao conjurar por 5 s.", custo = '12 de mana' },
    ["Maldição"] = { id = 73, name = "Maldição", words = "!magia maldicao", type = 'Instant', level = 100, mana = 11, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 16000}, needTarget = false, parameter = false, range = 5, exhaustion = 16000, premium = false, vocations = {4}, special = false, source = 0, description = "Aumenta em 15% o dano que o inimigo recebe por 6 s.", custo = '11 de mana' },
    ["Silêncio"] = { id = 74, name = "Silêncio", words = "!magia silencio", type = 'Instant', level = 130, mana = 14, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 18000}, needTarget = false, parameter = false, range = 5, exhaustion = 18000, premium = false, vocations = {4}, special = false, source = 0, description = "Impede o inimigo de conjurar por 2 s.", custo = '14 de mana' },
    ["Lança de Luz"] = { id = 75, name = "Lança de Luz", words = "!magia lanca_de_luz", type = 'Instant', level = 1, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 10000}, needTarget = false, parameter = false, range = 6, exhaustion = 10000, premium = false, vocations = {4}, special = false, source = 0, description = "Fere um inimigo com uma lança de luz. Causa 60% do poder do Raio Arcano.", custo = '8 de mana' },
    ["Clarão"] = { id = 76, name = "Clarão", words = "!magia clarao", type = 'Instant', level = 20, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 6000}, needTarget = false, parameter = false, range = 0, exhaustion = 6000, premium = false, vocations = {4}, special = false, source = 0, description = "Fere os inimigos com um clarão. Causa 50% do poder da Explosão de Gelo.", custo = '9 de mana' },
    ["Pilar Sagrado"] = { id = 77, name = "Pilar Sagrado", words = "!magia pilar_sagrado", type = 'Instant', level = 50, mana = 17, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 22000}, needTarget = false, parameter = false, range = 6, exhaustion = 22000, premium = false, vocations = {4}, special = false, source = 0, description = "Fere os inimigos na área com um pilar de luz. Causa 60% do poder do Meteoro.", custo = '17 de mana' },
    ["Runa Explosiva"] = { id = 78, name = "Runa Explosiva", words = "!magia runa_explosiva", type = 'Instant', level = 0, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 10000}, needTarget = false, parameter = false, range = 5, exhaustion = 10000, premium = false, vocations = {4}, special = false, source = 0, description = "Inscreve no chão uma runa que explode quando um inimigo pisa no tile em até 8 s. Causa cerca de 60% do poder do Braseiro da Ruptura.", custo = '10 de mana' },
    ["Orbe do Alvorecer Branco"] = { id = 79, name = "Orbe do Alvorecer Branco", words = "!magia orbe_do_alvorecer_branco", type = 'Instant', level = 30, mana = 13, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[2] = 12000}, needTarget = false, parameter = false, range = 6, exhaustion = 12000, premium = false, vocations = {4}, special = false, source = 0, description = "Envia um orbe de luz que cura os aliados no trajeto e fere o inimigo no impacto. Tem 60% do dano de Fio da Luz Extinta.", custo = '13 de mana' },
    ["Broto da Primeira Floresta"] = { id = 80, name = "Broto da Primeira Floresta", words = "!magia broto_da_primeira_floresta", type = 'Instant', level = 60, mana = 16, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[2] = 14000}, needTarget = false, parameter = false, range = 5, exhaustion = 14000, premium = false, vocations = {4}, special = false, source = 0, description = "Planta uma semente de luz que floresce após 3 s e restaura a vida do aliado.", custo = '16 de mana' },
    ["Juramento da Luz Branca"] = { id = 81, name = "Juramento da Luz Branca", words = "!magia juramento_da_luz_branca", type = 'Instant', level = 110, mana = 22, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 24000}, needTarget = false, parameter = false, range = 5, exhaustion = 24000, premium = false, vocations = {4}, special = false, source = 0, description = "Restaura a vida do aliado e impede imobilizações do livro e estase inimiga por 4 s. A proteção contra atordoamento e silêncio está em desenvolvimento.", custo = '22 de mana' },
    ["Âmbar Imóvel do Núcleo"] = { id = 82, name = "Âmbar Imóvel do Núcleo", words = "!magia ambar_imovel_do_nucleo", type = 'Instant', level = 150, mana = 26, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 50000}, needTarget = false, parameter = false, range = 5, exhaustion = 50000, premium = false, vocations = {4}, special = false, source = 0, description = "Paralisa o alvo por 2 s e o torna imune a dano durante o efeito. Pode ser usado para salvar um aliado ou isolar um inimigo.", custo = '26 de mana' },
    ["Bênção do Núcleo"] = { id = 83, name = "Bênção do Núcleo", words = "!magia bencao_do_nucleo", type = 'Instant', level = 0, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[2] = 60000}, needTarget = false, parameter = false, range = 0, exhaustion = 60000, premium = false, vocations = {4}, special = false, source = 0, description = "Restaura instantaneamente a vida de todos os membros vivos do grupo até o máximo, incluindo o guardião.", custo = '40 de mana' },
    ["Santuário"] = { id = 84, name = "Santuário", words = "!magia santuario", type = 'Instant', level = 100, mana = 38, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 60000}, needTarget = false, parameter = false, range = 0, exhaustion = 60000, premium = false, vocations = {4}, special = false, source = 0, description = "Protege o guardião e os membros do grupo enquanto estiverem na área. Reduz em 50% o dano recebido por até 6 s.", custo = '38 de mana' },
    ["Julgamento da Luz"] = { id = 85, name = "Julgamento da Luz", words = "!magia julgamento_da_luz", type = 'Instant', level = 160, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 60000}, needTarget = false, parameter = false, range = 0, exhaustion = 60000, premium = false, vocations = {4}, special = false, source = 0, description = "Atinge com luz os inimigos ao redor do guardião e os imobiliza por 2 s.", custo = '40 de mana' },
} }

VocationNames = {
    [1] = "Guerreiro",
    [2] = "Feiticeiro",
    [3] = "Arqueiro",
    [4] = "Guardião",
}
SpellGroups = {
    [1] = 'Attack',
    [2] = 'Healing',
    [3] = 'Support',
    [4] = 'Special',
    [5] = 'Conjure',
    [6] = 'Crippling',
    [7] = 'Focus',
    [8] = 'UltimateStrikes',
    [9] = 'GreatBeams',
    [10] = 'BurstsOfNature',
    [11] = 'Virtue'
}

SpellRunesData = {}

Spells = {}

function Spells.getSpellList()
    local spells = {}
    for k, spell in pairs(SpellInfo["Default"]) do
        table.insert(spells, spell)
    end
    return spells
end

function Spells.getSpellByName(name)
    return SpellInfo[Spells.getSpellProfileByName(name)][name]
end

function Spells.getSpellByWords(words)
    local words = words:lower():trim()
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.words == words then
                return spell, profile, k
            end
        end
    end
    return nil
end

function Spells.getSpellByIcon(iconId)
    local achada, perfil, chave
    local player = g_game and g_game.getLocalPlayer and g_game.getLocalPlayer()
    local voc = player and player:getVocation() or -1
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.id == iconId then
                if table.find(spell.vocations, voc) then
                    return spell, profile, k
                end
                achada, perfil, chave = achada or spell, achada and perfil or profile, achada and chave or k
            end
        end
    end
    return achada, perfil, chave
end

function Spells.getSpellByClientId(clientId)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.clientId == clientId then
                return spell, profile, k
            end
        end
    end
    return nil
end

function Spells.getSpellIconIds()
    local ids = {}
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            table.insert(ids, spell.id)
        end
    end
    return ids
end

function Spells.getSpellProfileById(id)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.id == id then
                return profile
            end
        end
    end
    return nil
end

function Spells.getSpellProfileByWords(words)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.words == words then
                return profile
            end
        end
    end
    return nil
end

function Spells.getSpellDataByWords(words)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.words == words then
                return spell
            end
        end
    end
    return nil
end

function Spells.getSpellDataByParamWords(words)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            local inputWords = words:lower()
            local spellWords = spell.words:lower()
            local quoteStartIndex = inputWords:find('%"')

            if not spell.parameter then
                if inputWords == spellWords then
                    return spell, nil
                end
            else
                if quoteStartIndex then
                    local spellPart = inputWords:sub(1, quoteStartIndex - 1):match("^%s*(.-)%s*$")
                    local parameter = inputWords:sub(quoteStartIndex + 1)
                    if spellPart == spellWords then
                        return spell, parameter
                    end
                else
                    if inputWords == spellWords then
                        return spell, nil
                    end
                end
            end
        end
    end
    return nil, nil
end

function Spells.getSpellFormatedName(words)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            local inputWords = words:lower()
            local spellWords = spell.words:lower()

            if not spell.parameter then
                if inputWords == spellWords then
                    return spellWords
                end
            else
                if string.sub(inputWords, 1, string.len(spellWords)) == spellWords then
                    local extraText = string.sub(inputWords, string.len(spellWords) + 1)
                    if extraText ~= "" then
                        if string.sub(extraText, 1, 1) == " " then
                            local firstChar = string.sub(extraText, 2, 2)
                            if firstChar == '"' then
                                local fomated = extraText:gsub('"', '')
                                fomated = "\"" .. string.sub(fomated, 2) .. "\""
                                return spellWords .. " " .. fomated
                            else
                                return spellWords .. extraText
                            end
                        end
                    else
                        return spellWords
                    end
                end
            end
        end
    end
    return words
end

function Spells.getSpellNameByWords(words)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.words == words then
                return k
            end
        end
    end
    return nil
end

function Spells.getSpellDataById(spellId)
    for _, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.id == spellId then
                return spell
            end
        end
    end
    return nil
end

function Spells.getRuneSpellByItem(itemId)
    local data = SpellRunesData[itemId]
    if data then
        return data
    end
    return nil
end

function Spells.isRuneSpell(spellId)
    for _, data in pairs(SpellRunesData) do
        if data.id == spellId then
            return true
        end
    end
    return false
end

function Spells.getSpellProfileByName(spellName)
    for profile, data in pairs(SpellInfo) do
        if table.findbykey(data, spellName:trim(), true) then
            return profile
        end
    end
    return nil
end

function Spells.getSpellsByVocationId(vocId)
    local spells = {}
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if table.contains(spell.vocations, vocId) then
                table.insert(spells, spell)
            end
        end
    end
    return spells
end

function Spells.filterSpellsByGroups(spells, groups)
    local filtered = {}
    for v, spell in pairs(spells) do
        local spellGroups = Spells.getGroupIds(spell)
        if table.equals(spellGroups, groups) then
            table.insert(filtered, spell)
        end
    end
    return filtered
end

function Spells.getCooldownByGroup(spellData, groupId)
    local keys = {}
    for k in pairs(spellData.group) do
        table.insert(keys, k)
    end
    table.sort(keys)
    local index = 1
    for _, k in ipairs(keys) do
        if index == 1 and k == groupId then
            return spellData.group[k]
        end
        index = index + 1
    end
    return nil
end

function Spells.getCooldownBySecondaryGroup(spellData, groupId)
    local keys = {}
    for k in pairs(spellData.group) do
        table.insert(keys, k)
    end
    table.sort(keys)
    local index = 1
    for _, k in ipairs(keys) do
        if index == 2 and k == groupId then
            return spellData.group[k]
        end
        index = index + 1
    end
    return nil
end

function Spells.getGroupIds(spell)
    local groups = {}
    for k, _ in pairs(spell.group) do
        table.insert(groups, k)
    end
    return groups
end

function Spells.getPrimaryGroup(spell)
    local indexes = {}
    for k in pairs(spell.group) do
        table.insert(indexes, k)
    end
    table.sort(indexes)
    return indexes[1] or -1
end

function Spells.getIconFileByProfile(profile)
    return SpelllistSettings[profile]['iconFile']
end

function Spells.getImageClip(indexClip, profile)
    if profile == nil then
        profile = "Default"
    end
    return indexClip * SpelllistSettings[profile].iconSize.width .. " 0 " .. SpelllistSettings[profile].iconSize.width .. " " .. SpelllistSettings[profile].iconSize.height
end

function Spells.getImageClipCooldown(indexClip, profile)
    if profile == nil then
        profile = "Default"
    end
    return indexClip * SpelllistSettings[profile].iconSizeCooldown.width .. " 0 " .. SpelllistSettings[profile].iconSizeCooldown.width .. " " .. SpelllistSettings[profile].iconSizeCooldown.height
end

