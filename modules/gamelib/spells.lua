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
    ["Talho de Ardósia"] = { id = 1, name = "Talho de Ardósia", words = "!magia talho_de_ardosia", type = 'Instant', level = 1, mana = 4, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[1] = 3000}, needTarget = false, parameter = false, range = 1, exhaustion = 3000, premium = false, vocations = {1}, special = false, source = 0, description = "Corte rápido que aplica 1 acúmulo de Sangramento.", custo = '4 de mana' },
    ["Golpe Sedento"] = { id = 2, name = "Golpe Sedento", words = "!magia golpe_sedento", type = 'Instant', level = 15, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 1, group = {[1] = 7000}, needTarget = false, parameter = false, range = 1, exhaustion = 7000, premium = false, vocations = {1}, special = false, source = 0, description = "Fere o alvo, cura o guerreiro em 25% do dano causado e aplica 1 acúmulo de Sangramento.", custo = '6 de mana' },
    ["Lâmina Dupla"] = { id = 3, name = "Lâmina Dupla", words = "!magia lamina_dupla", type = 'Instant', level = 30, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 2, group = {[1] = 10000}, needTarget = false, parameter = false, range = 1, exhaustion = 10000, premium = false, vocations = {1}, special = false, source = 0, description = "Dois cortes seguidos que aplicam 2 acúmulos de Sangramento.", custo = '8 de mana' },
    ["Golpe Final"] = { id = 4, name = "Golpe Final", words = "!magia golpe_final", type = 'Instant', level = 60, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 3, group = {[1] = 12000}, needTarget = false, parameter = false, range = 1, exhaustion = 12000, premium = false, vocations = {1}, special = false, source = 0, description = "Golpe pesado. Causa 40% a mais de dano em alvo com menos de 35% da vida.", custo = '9 de mana' },
    ["Salto do Carrasco"] = { id = 5, name = "Salto do Carrasco", words = "!magia salto_do_carrasco", type = 'Instant', level = 50, mana = 22, soul = 0, maglevel = 0, icon = '', clientId = 4, group = {[1] = 60000}, needTarget = false, parameter = false, range = 5, exhaustion = 60000, premium = false, vocations = {1}, special = false, source = 0, description = "Salta sobre o alvo. Causa 20% a mais de dano por acúmulo de Sangramento no alvo, até 60%.", custo = '22 de mana' },
    ["Tremor"] = { id = 6, name = "Tremor", words = "!magia tremor", type = 'Instant', level = 3, mana = 5, soul = 0, maglevel = 0, icon = '', clientId = 5, group = {[1] = 5000}, needTarget = false, parameter = false, range = 0, exhaustion = 5000, premium = false, vocations = {1}, special = false, source = 0, description = "Pisão que racha o chão. Cada inimigo atingido além do primeiro aumenta o dano em 20%, até 80%.", custo = '5 de mana' },
    ["Onda de Ardósia"] = { id = 7, name = "Onda de Ardósia", words = "!magia onda_de_ardosia", type = 'Instant', level = 20, mana = 7, soul = 0, maglevel = 0, icon = '', clientId = 6, group = {[1] = 8000}, needTarget = false, parameter = false, range = 0, exhaustion = 8000, premium = false, vocations = {1}, special = false, source = 0, description = "Arranca lascas do chão, fere os inimigos à frente e reduz a velocidade deles em 30% por 2 s.", custo = '7 de mana' },
    ["Erupção"] = { id = 8, name = "Erupção", words = "!magia erupcao", type = 'Instant', level = 35, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 7, group = {[1] = 14000}, needTarget = false, parameter = false, range = 0, exhaustion = 14000, premium = false, vocations = {1}, special = false, source = 0, description = "O chão explode em volta do guerreiro depois de meio segundo.", custo = '10 de mana' },
    ["Arrasto Sísmico"] = { id = 9, name = "Arrasto Sísmico", words = "!magia arrasto_sismico", type = 'Instant', level = 70, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 8, group = {[3] = 12000}, needTarget = false, parameter = false, range = 0, exhaustion = 12000, premium = false, vocations = {1}, special = false, source = 0, description = "O chão inclina e arrasta cada inimigo até 2 tiles para perto do guerreiro.", custo = '8 de mana' },
    ["Impacto da Ruptura"] = { id = 10, name = "Impacto da Ruptura", words = "!magia impacto_da_ruptura", type = 'Instant', level = 50, mana = 24, soul = 0, maglevel = 0, icon = '', clientId = 9, group = {[1] = 60000}, needTarget = false, parameter = false, range = 5, exhaustion = 60000, premium = false, vocations = {1}, special = false, source = 0, description = "Salta para o ponto escolhido, quebra a terra e fere todos os inimigos na área.", custo = '24 de mana' },
    ["Escudo Bumerangue"] = { id = 11, name = "Escudo Bumerangue", words = "!magia escudo_bumerangue", type = 'Instant', level = 6, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 10, group = {[1] = 6000}, needTarget = false, parameter = false, range = 0, exhaustion = 6000, premium = false, vocations = {1}, special = false, source = 0, description = "O escudo gira em volta do guerreiro e causa dano mágico. Cria um escudo de absorção de 25% do dano causado, por 5 s.", custo = '6 de mana' },
    ["Provocar"] = { id = 12, name = "Provocar", words = "!magia provocar", type = 'Instant', level = 25, mana = 5, soul = 0, maglevel = 0, icon = '', clientId = 11, group = {[3] = 10000}, needTarget = false, parameter = false, range = 0, exhaustion = 10000, premium = false, vocations = {1}, special = false, source = 0, description = "Os inimigos na área miram o guerreiro por 3 s, sem poder trocar de alvo.", custo = '5 de mana' },
    ["Muralha"] = { id = 13, name = "Muralha", words = "!magia muralha", type = 'Instant', level = 40, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 12, group = {[3] = 25000}, needTarget = false, parameter = false, range = 0, exhaustion = 25000, premium = false, vocations = {1}, special = false, source = 0, description = "Dobra a armadura e a resistência mágica do guerreiro por 6 s.", custo = '9 de mana' },
    ["Golpe de Escudo"] = { id = 14, name = "Golpe de Escudo", words = "!magia golpe_de_escudo", type = 'Instant', level = 80, mana = 7, soul = 0, maglevel = 0, icon = '', clientId = 13, group = {[3] = 12000}, needTarget = false, parameter = false, range = 1, exhaustion = 12000, premium = false, vocations = {1}, special = false, source = 0, description = "Golpeia com o escudo, causa dano mágico e atordoa o alvo por 2 s.", custo = '7 de mana' },
    ["Bastião Espelhado"] = { id = 15, name = "Bastião Espelhado", words = "!magia bastiao_espelhado", type = 'Instant', level = 50, mana = 22, soul = 0, maglevel = 0, icon = '', clientId = 14, group = {[3] = 60000}, needTarget = false, parameter = false, range = 0, exhaustion = 60000, premium = false, vocations = {1}, special = false, source = 0, description = "Por 4 s, anula todo dano que o guerreiro sofreria e o devolve ao agressor. Contra chefes, devolve 25%.", custo = '22 de mana' },
    ["Ímpeto de Guerra"] = { id = 16, name = "Ímpeto de Guerra", words = "!magia impeto_de_guerra", type = 'Instant', level = 10, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 15, group = {[3] = 20000}, needTarget = false, parameter = false, range = 0, exhaustion = 20000, premium = false, vocations = {1}, special = false, source = 0, description = "Aumenta a velocidade em 35% por 6 s. O guerreiro fica imune a Lentidão enquanto durar.", custo = '6 de mana' },
    ["Dardo do Vazio"] = { id = 17, name = "Dardo do Vazio", words = "!magia dardo_do_vazio", type = 'Instant', level = 1, mana = 4, soul = 0, maglevel = 0, icon = '', clientId = 16, group = {[1] = 3000}, needTarget = false, parameter = false, range = 6, exhaustion = 3000, premium = false, vocations = {2}, special = false, source = 0, description = "Projétil rápido que deixa 1 Marca do Vazio no alvo. Cada marca aumenta em 6% o dano das magias do Vazio, até 5 marcas.", custo = '4 de mana' },
    ["Fio da Luz Extinta"] = { id = 18, name = "Fio da Luz Extinta", words = "!magia fio_da_luz_extinta", type = 'Instant', level = 15, mana = 7, soul = 0, maglevel = 0, icon = '', clientId = 17, group = {[1] = 7000}, needTarget = false, parameter = false, range = 6, exhaustion = 7000, premium = false, vocations = {2}, special = false, source = 0, description = "Drena o alvo, cura o feiticeiro em 25% do dano causado e deixa 1 Marca do Vazio.", custo = '7 de mana' },
    ["Ceifa Sombria"] = { id = 19, name = "Ceifa Sombria", words = "!magia ceifa_sombria", type = 'Instant', level = 30, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 18, group = {[1] = 10000}, needTarget = false, parameter = false, range = 6, exhaustion = 10000, premium = false, vocations = {2}, special = false, source = 0, description = "Golpe pesado que deixa 2 Marcas do Vazio no alvo.", custo = '9 de mana' },
    ["Estilhaço do Vazio"] = { id = 20, name = "Estilhaço do Vazio", words = "!magia estilhaco_do_vazio", type = 'Instant', level = 60, mana = 11, soul = 0, maglevel = 0, icon = '', clientId = 19, group = {[1] = 12000}, needTarget = false, parameter = false, range = 6, exhaustion = 12000, premium = false, vocations = {2}, special = false, source = 0, description = "Consome as Marcas do Vazio do alvo e as detona de uma vez.", custo = '11 de mana' },
    ["Colapso do Vazio"] = { id = 21, name = "Colapso do Vazio", words = "!magia colapso_do_vazio", type = 'Instant', level = 50, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 20, group = {[1] = 60000}, needTarget = false, parameter = false, range = 6, exhaustion = 60000, premium = false, vocations = {2}, special = false, source = 0, description = "Canaliza por 1,5 s e consome as Marcas do Vazio do alvo: 8% a mais de dano por marca, até 40%.", custo = '30 de mana' },
    ["Bola de Fogo"] = { id = 22, name = "Bola de Fogo", words = "!magia bola_de_fogo", type = 'Instant', level = 3, mana = 5, soul = 0, maglevel = 0, icon = '', clientId = 21, group = {[1] = 4000}, needTarget = false, parameter = false, range = 6, exhaustion = 4000, premium = false, vocations = {2}, special = false, source = 0, description = "Explode no alvo, fere os inimigos em volta e aplica Queimadura.", custo = '5 de mana' },
    ["Chamas Vivas"] = { id = 23, name = "Chamas Vivas", words = "!magia chamas_vivas", type = 'Instant', level = 20, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 22, group = {[1] = 8000}, needTarget = false, parameter = false, range = 5, exhaustion = 8000, premium = false, vocations = {2}, special = false, source = 0, description = "Labareda larga que fere os inimigos na área e aplica Queimadura.", custo = '8 de mana' },
    ["Meteoro"] = { id = 24, name = "Meteoro", words = "!magia meteoro", type = 'Instant', level = 35, mana = 12, soul = 0, maglevel = 0, icon = '', clientId = 23, group = {[1] = 18000}, needTarget = false, parameter = false, range = 6, exhaustion = 18000, premium = false, vocations = {2}, special = false, source = 0, description = "Faz cair um meteoro que fere os inimigos na área e aplica Queimadura.", custo = '12 de mana' },
    ["Combustão"] = { id = 25, name = "Combustão", words = "!magia combustao", type = 'Instant', level = 70, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 24, group = {[1] = 12000}, needTarget = false, parameter = false, range = 6, exhaustion = 12000, premium = false, vocations = {2}, special = false, source = 0, description = "Detona a Queimadura dos inimigos na área. Quem não está queimando sofre metade do dano.", custo = '10 de mana' },
    ["Nova Ígnea"] = { id = 26, name = "Nova Ígnea", words = "!magia nova_ignea", type = 'Instant', level = 50, mana = 28, soul = 0, maglevel = 0, icon = '', clientId = 25, group = {[1] = 60000}, needTarget = false, parameter = false, range = 0, exhaustion = 60000, premium = false, vocations = {2}, special = false, source = 0, description = "O feiticeiro explode e fere todos os inimigos em volta. Deixa uma Queimadura intensa por 5 s.", custo = '28 de mana' },
    ["Estaca de Gelo"] = { id = 27, name = "Estaca de Gelo", words = "!magia estaca_de_gelo", type = 'Instant', level = 6, mana = 4, soul = 0, maglevel = 0, icon = '', clientId = 26, group = {[1] = 3000}, needTarget = false, parameter = false, range = 6, exhaustion = 3000, premium = false, vocations = {2}, special = false, source = 0, description = "Fere o alvo e reduz a velocidade dele em 30% por 2 s.", custo = '4 de mana' },
    ["Explosão de Gelo"] = { id = 28, name = "Explosão de Gelo", words = "!magia explosao_de_gelo", type = 'Instant', level = 25, mana = 7, soul = 0, maglevel = 0, icon = '', clientId = 27, group = {[1] = 7000}, needTarget = false, parameter = false, range = 5, exhaustion = 7000, premium = false, vocations = {2}, special = false, source = 0, description = "Fere os inimigos na área e reduz a velocidade deles em 30% por 3 s.", custo = '7 de mana' },
    ["Nova Glacial"] = { id = 29, name = "Nova Glacial", words = "!magia nova_glacial", type = 'Instant', level = 40, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 28, group = {[3] = 14000}, needTarget = false, parameter = false, range = 0, exhaustion = 14000, premium = false, vocations = {2}, special = false, source = 0, description = "Fere os inimigos em volta e os congela por 1,5 s.", custo = '9 de mana' },
    ["Prisão de Gelo"] = { id = 30, name = "Prisão de Gelo", words = "!magia prisao_de_gelo", type = 'Instant', level = 80, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 29, group = {[3] = 16000}, needTarget = false, parameter = false, range = 5, exhaustion = 16000, premium = false, vocations = {2}, special = false, source = 0, description = "Congela o alvo por 2 s. Causa 50% a mais de dano se o alvo já estava com Lentidão.", custo = '9 de mana' },
    ["Tempestade de Gelo"] = { id = 31, name = "Tempestade de Gelo", words = "!magia tempestade_de_gelo", type = 'Instant', level = 50, mana = 26, soul = 0, maglevel = 0, icon = '', clientId = 30, group = {[1] = 60000}, needTarget = false, parameter = false, range = 6, exhaustion = 60000, premium = false, vocations = {2}, special = false, source = 0, description = "Quatro ondas de gelo, uma por segundo, ferem os inimigos na área e reduzem a velocidade deles em 50%.", custo = '26 de mana' },
    ["Passo Etéreo"] = { id = 32, name = "Passo Etéreo", words = "!magia passo_etereo", type = 'Instant', level = 10, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 31, group = {[3] = 20000}, needTarget = false, parameter = false, range = 0, exhaustion = 20000, premium = false, vocations = {2}, special = false, source = 0, description = "Aumenta a velocidade em 35% por 6 s e remove Lentidão e enraizamento do feiticeiro.", custo = '6 de mana' },
    ["Disparo Rápido"] = { id = 33, name = "Disparo Rápido", words = "!magia disparo_rapido", type = 'Instant', level = 1, mana = 4, soul = 0, maglevel = 0, icon = '', clientId = 32, group = {[1] = 3000}, needTarget = false, parameter = false, range = 7, exhaustion = 3000, premium = false, vocations = {3}, special = false, source = 0, description = "Dispara uma flecha rapidamente contra o alvo.", custo = '4 de mana' },
    ["Flecha Perfurante"] = { id = 34, name = "Flecha Perfurante", words = "!magia flecha_perfurante", type = 'Instant', level = 15, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 33, group = {[1] = 7000}, needTarget = false, parameter = false, range = 7, exhaustion = 7000, premium = false, vocations = {3}, special = false, source = 0, description = "Flecha que ignora 10% da armadura do alvo no golpe.", custo = '6 de mana' },
    ["Disparo Pesado"] = { id = 35, name = "Disparo Pesado", words = "!magia disparo_pesado", type = 'Instant', level = 30, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 34, group = {[1] = 12000}, needTarget = false, parameter = false, range = 7, exhaustion = 12000, premium = false, vocations = {3}, special = false, source = 0, description = "Prepara o tiro por 1 s, parado, e solta um disparo de alto impacto.", custo = '9 de mana' },
    ["Tiro Certeiro"] = { id = 36, name = "Tiro Certeiro", words = "!magia tiro_certeiro", type = 'Instant', level = 60, mana = 7, soul = 0, maglevel = 0, icon = '', clientId = 35, group = {[1] = 9000}, needTarget = false, parameter = false, range = 7, exhaustion = 9000, premium = false, vocations = {3}, special = false, source = 0, description = "Dispara um projétil de acerto crítico garantido.", custo = '7 de mana' },
    ["Flecha Celestial"] = { id = 37, name = "Flecha Celestial", words = "!magia flecha_celestial", type = 'Instant', level = 50, mana = 22, soul = 0, maglevel = 0, icon = '', clientId = 36, group = {[1] = 60000}, needTarget = false, parameter = false, range = 8, exhaustion = 60000, premium = false, vocations = {3}, special = false, source = 0, description = "Concentra energia e dispara uma flecha de rastro dourado que ignora 20% da armadura do alvo.", custo = '22 de mana' },
    ["Flechas Explosivas"] = { id = 38, name = "Flechas Explosivas", words = "!magia flechas_explosivas", type = 'Instant', level = 3, mana = 5, soul = 0, maglevel = 0, icon = '', clientId = 37, group = {[1] = 5000}, needTarget = false, parameter = false, range = 6, exhaustion = 5000, premium = false, vocations = {3}, special = false, source = 0, description = "A flecha explode ao atingir o alvo e fere os inimigos em volta.", custo = '5 de mana' },
    ["Chuva de Flechas"] = { id = 39, name = "Chuva de Flechas", words = "!magia chuva_de_flechas", type = 'Instant', level = 20, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 38, group = {[1] = 12000}, needTarget = false, parameter = false, range = 6, exhaustion = 12000, premium = false, vocations = {3}, special = false, source = 0, description = "Dispara uma saraivada para o alto que cai na área marcada: 4 impactos, um por segundo.", custo = '9 de mana' },
    ["Armadilha de Espinhos"] = { id = 40, name = "Armadilha de Espinhos", words = "!magia armadilha_de_espinhos", type = 'Instant', level = 35, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 39, group = {[3] = 14000}, needTarget = false, parameter = false, range = 3, exhaustion = 14000, premium = false, vocations = {3}, special = false, source = 0, description = "Dura até 12 s. Enraíza por 2 s o primeiro inimigo que pisar nela e aplica 2 acúmulos de Sangramento.", custo = '6 de mana' },
    ["Disparo de Ventania"] = { id = 41, name = "Disparo de Ventania", words = "!magia disparo_de_ventania", type = 'Instant', level = 70, mana = 7, soul = 0, maglevel = 0, icon = '', clientId = 40, group = {[3] = 12000}, needTarget = false, parameter = false, range = 3, exhaustion = 12000, premium = false, vocations = {3}, special = false, source = 0, description = "Flecha carregada de vento que empurra os inimigos 2 tiles para trás e reduz a velocidade deles em 30% por 3 s.", custo = '7 de mana' },
    ["Tempestade de Aço"] = { id = 42, name = "Tempestade de Aço", words = "!magia tempestade_de_aco", type = 'Instant', level = 50, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 41, group = {[1] = 60000}, needTarget = false, parameter = false, range = 7, exhaustion = 60000, premium = false, vocations = {3}, special = false, source = 0, description = "Dezenas de flechas cobrem a área: 4 impactos, um por segundo, e os inimigos atingidos ficam 60% mais lentos.", custo = '25 de mana' },
    ["Flecha Venenosa"] = { id = 43, name = "Flecha Venenosa", words = "!magia flecha_venenosa", type = 'Instant', level = 6, mana = 5, soul = 0, maglevel = 0, icon = '', clientId = 42, group = {[1] = 6000}, needTarget = false, parameter = false, range = 7, exhaustion = 6000, premium = false, vocations = {3}, special = false, source = 0, description = "Fere o alvo e aplica Veneno, que causa dano por segundo durante 8 s.", custo = '5 de mana' },
    ["Tiro Debilitante"] = { id = 44, name = "Tiro Debilitante", words = "!magia tiro_debilitante", type = 'Instant', level = 25, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 43, group = {[3] = 10000}, needTarget = false, parameter = false, range = 7, exhaustion = 10000, premium = false, vocations = {3}, special = false, source = 0, description = "Acerta a perna ou o braço do alvo: por 5 s ele fica 30% mais lento e causa 15% menos dano.", custo = '6 de mana' },
    ["Marca da Presa"] = { id = 45, name = "Marca da Presa", words = "!magia marca_da_presa", type = 'Instant', level = 40, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 44, group = {[1] = 18000}, needTarget = false, parameter = false, range = 7, exhaustion = 18000, premium = false, vocations = {3}, special = false, source = 0, description = "Marca o alvo por 6 s: todo ataque contra ele causa 15% a mais de dano.", custo = '6 de mana' },
    ["Recuo Tóxico"] = { id = 46, name = "Recuo Tóxico", words = "!magia recuo_toxico", type = 'Instant', level = 80, mana = 7, soul = 0, maglevel = 0, icon = '', clientId = 45, group = {[3] = 14000}, needTarget = false, parameter = false, range = 0, exhaustion = 14000, premium = false, vocations = {3}, special = false, source = 0, description = "Salta 2 tiles para trás. Os inimigos adjacentes ao ponto de partida recebem Veneno e ficam 30% mais lentos por 2 s.", custo = '7 de mana' },
    ["Praga Mortal"] = { id = 47, name = "Praga Mortal", words = "!magia praga_mortal", type = 'Instant', level = 50, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 46, group = {[1] = 60000}, needTarget = false, parameter = false, range = 7, exhaustion = 60000, premium = false, vocations = {3}, special = false, source = 0, description = "A flecha solta uma nuvem tóxica: Veneno intenso por 8 s em todos os inimigos na área, que recebem 50% menos cura.", custo = '25 de mana' },
    ["Passo do Vento"] = { id = 48, name = "Passo do Vento", words = "!magia passo_do_vento", type = 'Instant', level = 10, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 47, group = {[3] = 20000}, needTarget = false, parameter = false, range = 0, exhaustion = 20000, premium = false, vocations = {3}, special = false, source = 0, description = "Aumenta a velocidade em 45% por 6 s.", custo = '6 de mana' },
    ["Lança de Luz"] = { id = 49, name = "Lança de Luz", words = "!magia lanca_de_luz", type = 'Instant', level = 1, mana = 3, soul = 0, maglevel = 0, icon = '', clientId = 48, group = {[1] = 2000}, needTarget = false, parameter = false, range = 6, exhaustion = 2000, premium = false, vocations = {4}, special = false, source = 0, description = "Dispara um projétil rápido de luz contra o alvo.", custo = '3 de mana' },
    ["Penitência"] = { id = 50, name = "Penitência", words = "!magia penitencia", type = 'Instant', level = 15, mana = 7, soul = 0, maglevel = 0, icon = '', clientId = 49, group = {[1] = 10000}, needTarget = false, parameter = false, range = 5, exhaustion = 10000, premium = false, vocations = {4}, special = false, source = 0, description = "Causa dano por segundo durante 6 s. O alvo causa 15% menos dano enquanto durar.", custo = '7 de mana' },
    ["Chama Sagrada"] = { id = 51, name = "Chama Sagrada", words = "!magia chama_sagrada", type = 'Instant', level = 30, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 50, group = {[1] = 12000}, needTarget = false, parameter = false, range = 5, exhaustion = 12000, premium = false, vocations = {4}, special = false, source = 0, description = "Incendeia o alvo com fogo sagrado por 8 s. Ele recebe 15% a mais de dano sagrado enquanto durar.", custo = '8 de mana' },
    ["Veredito de Luz"] = { id = 52, name = "Veredito de Luz", words = "!magia veredito_de_luz", type = 'Instant', level = 60, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 51, group = {[1] = 8000}, needTarget = false, parameter = false, range = 5, exhaustion = 8000, premium = false, vocations = {4}, special = false, source = 0, description = "Golpe direto e pesado de luz sagrada.", custo = '8 de mana' },
    ["Ascensão da Luz"] = { id = 53, name = "Ascensão da Luz", words = "!magia ascensao_da_luz", type = 'Instant', level = 50, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 52, group = {[1] = 60000}, needTarget = false, parameter = false, range = 6, exhaustion = 60000, premium = false, vocations = {4}, special = false, source = 0, description = "Cinco mísseis de energia sagrada sobem do chão ao céu sobre o alvo.", custo = '25 de mana' },
    ["Pulso de Luz"] = { id = 54, name = "Pulso de Luz", words = "!magia pulso_de_luz", type = 'Instant', level = 3, mana = 5, soul = 0, maglevel = 0, icon = '', clientId = 53, group = {[1] = 5000}, needTarget = false, parameter = false, range = 0, exhaustion = 5000, premium = false, vocations = {4}, special = false, source = 0, description = "Onda curta de energia sagrada que fere os inimigos em volta e os empurra 1 tile para trás.", custo = '5 de mana' },
    ["Pilar Sagrado"] = { id = 55, name = "Pilar Sagrado", words = "!magia pilar_sagrado", type = 'Instant', level = 20, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 54, group = {[1] = 10000}, needTarget = false, parameter = false, range = 6, exhaustion = 10000, premium = false, vocations = {4}, special = false, source = 0, description = "Faz descer um pilar de luz sobre a área escolhida e fere os inimigos dentro dele.", custo = '8 de mana' },
    ["Correntes da Penitência"] = { id = 56, name = "Correntes da Penitência", words = "!magia correntes_da_penitencia", type = 'Instant', level = 35, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 55, group = {[3] = 14000}, needTarget = false, parameter = false, range = 5, exhaustion = 14000, premium = false, vocations = {4}, special = false, source = 0, description = "Grilhões de luz ferem e enraízam os inimigos na área por 2 s. Ao soltar, eles ficam 30% mais lentos por 2 s.", custo = '9 de mana' },
    ["Solo Consagrado"] = { id = 57, name = "Solo Consagrado", words = "!magia solo_consagrado", type = 'Instant', level = 70, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 56, group = {[1] = 16000}, needTarget = false, parameter = false, range = 5, exhaustion = 16000, premium = false, vocations = {4}, special = false, source = 0, description = "Santifica o chão por 6 s. Inimigos dentro da zona sofrem dano por segundo e pagam o dobro de mana para conjurar.", custo = '10 de mana' },
    ["Ira dos Céus"] = { id = 58, name = "Ira dos Céus", words = "!magia ira_dos_ceus", type = 'Instant', level = 50, mana = 26, soul = 0, maglevel = 0, icon = '', clientId = 57, group = {[1] = 60000}, needTarget = false, parameter = false, range = 6, exhaustion = 60000, premium = false, vocations = {4}, special = false, source = 0, description = "Um pilar gigante de energia celestial desaba sobre a área depois de 1,2 s e atordoa todos os inimigos por 2 s.", custo = '26 de mana' },
    ["Luz Restauradora"] = { id = 59, name = "Luz Restauradora", words = "!magia luz_restauradora", type = 'Instant', level = 6, mana = 5, soul = 0, maglevel = 0, icon = '', clientId = 58, group = {[2] = 4000}, needTarget = false, parameter = false, range = 5, exhaustion = 4000, premium = false, vocations = {4}, special = false, source = 0, description = "Cura na hora uma quantia moderada da vida de um aliado.", custo = '5 de mana' },
    ["Prece Coletiva"] = { id = 60, name = "Prece Coletiva", words = "!magia prece_coletiva", type = 'Instant', level = 25, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 59, group = {[2] = 10000}, needTarget = false, parameter = false, range = 0, exhaustion = 10000, premium = false, vocations = {4}, special = false, source = 0, description = "Pulso sagrado que cura todos os membros do grupo perto do clérigo.", custo = '9 de mana' },
    ["Égide Sagrada"] = { id = 61, name = "Égide Sagrada", words = "!magia egide_sagrada", type = 'Instant', level = 40, mana = 9, soul = 0, maglevel = 0, icon = '', clientId = 60, group = {[3] = 15000}, needTarget = false, parameter = false, range = 5, exhaustion = 15000, premium = false, vocations = {4}, special = false, source = 0, description = "Barreira de luz que absorve dano por 6 s e remove veneno, queimadura, sangramento e lentidão do aliado.", custo = '9 de mana' },
    ["Bênção da Fé"] = { id = 62, name = "Bênção da Fé", words = "!magia bencao_da_fe", type = 'Instant', level = 80, mana = 12, soul = 0, maglevel = 0, icon = '', clientId = 61, group = {[3] = 8000}, needTarget = false, parameter = false, range = 5, exhaustion = 8000, premium = false, vocations = {4}, special = false, source = 0, description = "O aliado causa 8% a mais de dano e ganha 8% de armadura e resistência mágica por 5 minutos. Só vale enquanto a magia estiver na barra do clérigo.", custo = '12 de mana' },
    ["Santuário Divino"] = { id = 63, name = "Santuário Divino", words = "!magia santuario_divino", type = 'Instant', level = 50, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 62, group = {[2] = 60000}, needTarget = false, parameter = false, range = 0, exhaustion = 60000, premium = false, vocations = {4}, special = false, source = 0, description = "Cúpula de luz por 6 s: cura a vida e a mana dos membros do grupo na área, que recebem 30% menos dano enquanto estiverem dentro.", custo = '25 de mana' },
    ["Passos de Luz"] = { id = 64, name = "Passos de Luz", words = "!magia passos_de_luz", type = 'Instant', level = 10, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 63, group = {[3] = 20000}, needTarget = false, parameter = false, range = 0, exhaustion = 20000, premium = false, vocations = {4}, special = false, source = 0, description = "Aumenta a velocidade do clérigo em 35% por 6 s. Os membros do grupo em volta ganham 20% pelo mesmo tempo.", custo = '6 de mana' },
} }

VocationNames = {
    [1] = "Guerreiro",
    [2] = "Feiticeiro",
    [3] = "Arqueiro",
    [4] = "Clérigo",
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

