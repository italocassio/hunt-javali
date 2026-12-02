# Caçada ao Javali — Pantanal: mapa novo e perigos do bioma (plano e contrato)

Versão do contrato: **pantanal 1.0** (jogo alvo **0.9.12 → 1.0.0**) · complementa `docs/arquitetura.md`.
Onde este documento contradiz o contrato antigo, vale este — depois de a F0 ser aplicada em `docs/arquitetura.md`.

**Pedido do dono (2026-11-28):** só existe Mato Grosso; precisamos de mais mapas. O próximo é o **Pantanal**.
No Pantanal entram **perigos do bioma**: o pedido explícito é o **jacaré** — se o caçador entrar no rio para
pegar o javali, o jacaré vem e ataca. O dono pediu também outros perigos que combinem com o Pantanal.

**O que este plano entrega.** Um segundo mapa jogável de verdade (layout, arte, 5 contratos, progressão) e um
**subsistema genérico de perigos** que serve para este mapa e para os próximos (Campanha Gaúcha, Triângulo
Mineiro). O perigo não é decoração: o layout do mapa coloca **uma das lavouras do outro lado do corixo**, então
atravessar a água é uma decisão de jogo — pela ponte (lento e exposto) ou a vau (rápido e com jacaré).

Regras de sempre: mínimo necessário, nada de API inventada, relatar contrato errado. Identificadores e
comentários em inglês, texto do jogador em PT-BR exatamente como escrito aqui.

---

## 0. Estado da frente — **uma fase por sessão do Claude**

**Decisão do dono (2026-11-28): cada fase roda numa sessão separada do Claude.** Nenhuma sessão emenda duas
fases. Isso é contrato, não sugestão: a sessão que abre já começa com o orçamento de uso inteiro para a fase
dela, e esta seção é a única memória entre sessões.

| Fase | Versão | Estado |
|---|---|---|
| F0 — contrato | — | **feita** (2026-11-28; `check_scripts` 19/19 e `unit_tests` 589/589) |
| F1 — mapa jogável, sem perigos | 0.9.12 | **publicada** (2026-11-29) |
| F2 — perigos sem IA (+ perneira na loja) | 0.9.13 | **publicada** (2026-11-29) |
| F3 — jacaré | **0.9.16** | **publicada** (2026-11-29) |
| **Correções do Pantanal** (fora do plano) | **0.9.17** | **publicada** (2026-11-30) |
| F4 — sucuri | **0.9.18** | **publicada** (2026-12-02) |
| F5 — porco-monteiro + fauna protegida | **1.0.0** | **publicada** (2026-12-02) |

> **A frente do Pantanal terminou.** As seis fases (F0 a F5) estão feitas e a 1.0.0 está no ar. Este
> documento passa a ser histórico: o contrato vivo é `docs/arquitetura.md`, onde a F5 entrou nas §7.15,
> §9.5, §9.13, §13.1, na árvore do Pacote B e no Apêndice A. O que sobrou sem fazer está nos resíduos da
> F5, abaixo — nada ali bloqueia jogar.

**As versões escorregaram em um número.** O plano reservava 0.9.14 para a F3 e 0.9.15 para a F4, mas,
depois de ele ser escrito, a frente de som gastou **as duas** (0.9.14: os quatro sons da F2 virando gravação;
0.9.15: os onze ids restantes da biblioteca). A F3 saiu na primeira livre, **0.9.16**, e a F4 sai na 0.9.17.
A F5 continua sendo a **1.0.0**, que é marco e não contagem.

**E escorregaram outra vez na 0.9.17.** O dono jogou o Pantanal publicado e relatou três bugs: o cão não
atravessava o rio, o javali também não, e o atoleiro não dava para perceber no chão — só no minimapa. Isso
não era fase do plano, era defeito do que já estava no ar, e saiu na **0.9.17** (sessão de 2026-11-30):
corixo deixou de ser obstáculo de steering e o atoleiro virou o canal alfa da máscara do terreno (R4 revista,
§4.1, §4.2 e §5.1 atualizadas). A F4 passa para a **0.9.18**.

### 0.1 Obrigações de toda sessão de fase
1. **Ler primeiro:** este documento inteiro, `CLAUDE.md` e as seções de `docs/arquitetura.md` citadas na fase.
2. **Não implementar na sessão principal.** Delegar a `game-developer` / `game-systems` / `art-director`
   (modelo `sonnet`, salvo onde a fase manda Opus), com tarefa estreita e critérios de aceite.
3. **Validar** com os comandos da seção 8 antes de dizer que acabou.
4. **Publicar:** subir `config/version` em `project.godot` (sessão principal, R5), build Web, `main` +
   `gh-pages` a partir de worktree limpo.
5. **Fechar a sessão atualizando esta seção 0:** marcar a fase como *publicada*, com a versão, e listar em
   "resíduos" tudo que ficou sem fazer ou sem verificar. O que não estiver escrito aqui a próxima sessão
   não vai saber.

### 0.2 Resíduos (preencher no fim de cada fase)
**F0 (feita):** aplicado em `src/core/` (ids, 5 sinais, 7 métodos de `HuntWorld`, 3 de `PlayerBase`,
constantes de rede, `FAUNA_DIR` + `predator_visual`, `predator_visual_base.gd` novo), espelhado em
`tests/lib/contract_sigs.gd` e `tests/check_scripts.gd`, `data/hazards.json` semeado, e
`docs/arquitetura.md` atualizado (§2 árvore, §6.9 tabela do Pacote B, §7.14 predadores, §8.5 nós do mapa,
§9.12 dados, Apêndice A). Resíduos:
- `Ids.I_RUBBER_BOOTS` ficou **fora** de propósito (ver 3.1): a sessão da F2 acrescenta o id junto com o item.
- `PROTOCOL_VERSION` continua **1**. A F3 sobe para 2 e ajusta `tests/unit/test_net.gd:286` e o `consts` de
  `NetCodec` em `tests/lib/contract_sigs.gd`.
- `data/hazards.json` existe **sem leitor**: a F2 registra `"hazards"` em `Data.FILES` e valida.
- Nada publicado na F0 (sem `config/version` novo, por não haver mudança visível).

**F1 (publicada em 0.9.12, 2026-11-29).** Água em cápsula, cena do Pantanal, 5 contratos, desbloqueio pelo
3º contrato de MT, arte do bioma. Suítes: `check_scripts` 19/19, `unit_tests` 601/601, `flow_test` 24/24,
`playthrough` 22/22, `net_unit` 18/18, `net_test` 16/16, `minimap_selftest` 8/8. Mato Grosso conferido
**bit-a-bit** (impressão digital de heightmap, flora, obstáculos, shapes, água e minimapa). Resíduos:
- **Ninguém mediu na Web.** Falta `load_ab.py --throttle=4` e `mobile_probe.py`. `props_water` no desktop é
  444 ms (MT 419), então o risco é o de sempre, não um risco novo — mas é suposição, não medição.
- **Aguapé (`water_hyacinth`) existe e não é usado.** Flora na superfície da água exige bandeira nova no
  `FloraZone` e caminho de Y alternativo no `FloraScatter`. Fica para uma passada de decoração.
- **Ninho de marimbondo** entrou só como `HazardSpot`; o visual (que é feito para pendurar) a F2 instancia
  com `PropSpawn.height_offset_m`.
- **Água por bioma nasceu aqui** (`ScenePaths.water_material`, `MapRoot.map_id`,
  `assets/materials/water_pantanal.tres`): a água do cerrado lia como barro no Pantanal. Só o Pantanal
  declara `map_id`, então Mato Grosso segue no material compartilhado.
- **Barranco escavado continua marrom-avermelhado** (vem do `terrain.gdshader`, compartilhado). Combina com
  o atoleiro da F2, então deixei. Mexer ali mudaria Mato Grosso.
- `tests/shots/map_shot.tscn` é novo: renderiza o mundo montado de verdade de qualquer mapa, em janela. Foi
  ele que pegou o bioma lavado — **a F2 e a F3 devem olhar o mapa com ele antes de publicar**, porque
  headless não desenha e nenhuma suíte reprova feiura.

**F2 (publicada em 0.9.13, 2026-11-29).** Vau, atoleiro, ferrão de arraia, marimbondos, `HazardManager`,
perneira de borracha na loja, faixa de status do HUD e lama no minimapa. Suítes: `check_scripts` 19/19,
`unit_tests` 637/637, `flow_test` 24/24, `playthrough` 22/22, `minimap_selftest` 8/8, `net_unit` 18/18.
Mato Grosso intacto (nenhum contrato dele declara `hazards`, então o gerente nem é montado lá).
Decisões de integração desta fase, que valem como contrato daqui para a frente:
- **O perigo só existe onde o contrato o declara.** `HazardManager` só é montado quando o contrato tem o
  bloco `hazards` não vazio. É isso que mantém o açude de Mato Grosso inerte, sem vau.
- **Vau mede contra o Y dos pés**, nunca por `get_water_depth_at` (a armadilha da §4.2). Há teste com as
  coordenadas reais da pinguela: 0 m de vau sobre o deck enquanto a consulta de terreno dá mais de 1 m.
- **Combinação de efeitos:** velocidade = **menor** multiplicador de zona (nunca o produto) × o do
  sangramento; dreno e balanço de mira = o **maior** aplicável; dreno, ruído e sorteio da arraia só com o
  caçador em movimento.
- **Entre raso e fundo** (0,4 a 0,9 m) a velocidade interpola linearmente; corrida, dreno e mira só mudam a
  partir do fundo. `S_WADING` liga com qualquer profundidade acima de 0.
- **Dano por pulso de 1 s** (sangramento e nuvem), não a 10 Hz: o total fecha igual e o HUD não pisca.
- **O ninho de marimbondo rearma** só depois de o caçador passar de `escape_distance_m`; sem isso, parado no
  raio, a nuvem reabriria para sempre e o R8 cairia.
- **O ninho ganhou toco próprio** (`wasp_nest.tscn`, 252 tris, origem no chão): a F1 o fez para pendurar em
  árvore, mas a flora é sorteada e no mapa ele aparecia **boiando no céu** (visto com `map_shot`). A altura
  saiu do dado e foi para o asset, onde moram as dimensões de prop; `PropSpawn.height_offset_m` agora é 0.
- **Dados novos:** `wading.deep_sway_mult` 1,5 e `aim_sway_deg` 0,5 na raiz de `hazards.json`.
- **Sons dos perigos são `LAZY_IDS`** do `SynthWorld` (nada sintetizado no `_ready`, §7.8 preservada).
- **Corrigido na 0.9.14 (fora da F2):** os quatro sons entraram na F2 apenas sintetizados, porque o
  `CLAUDE.md` dizia "arte 100% procedural, nenhum binário externo" — regra que nunca valeu para áudio,
  já que os 48 MP3 da biblioteca vêm do ElevenLabs. O dono fixou a regra: **todo som vem do MCP
  ElevenLabs**, a síntese é só fallback. Os quatro agora têm MP3 gravado e entrada em
  `sfx_prompts.json`; `CLAUDE.md` e o perfil do `art-director` foram acertados.

Resíduos:
- **Ninguém mediu na Web de novo.** `load_ab.py --throttle=4` não rodou nesta fase; a etapa de carga
  `hazards` custa 0 ms no desktop, mas é suposição para o celular.
- A etapa `hazards` **não está em `loading.step_weights`** (`data/game.json`): a barra de carga a ignora.
  Como ela custa 0 ms, não dá para ver — mas o certo é declará-la.
- **O minimapa pinta a lama pelo mapa, sem olhar o contrato.** Numa horda sobre o Pantanal (contrato sem
  `hazards`) a lama apareceria no minimapa sem fazer efeito.
- **Som e partícula nunca foram ouvidos nem vistos em movimento** (nem depois da troca por gravação na 0.9.14). Os assets existem e o código os protege
  com `has_sound`/`ResourceLoader.exists`, mas o respingo, o barro e a nuvem só foram conferidos como cena,
  não em jogo.
- **As pontas da pinguela ainda podem dar lama:** a `MudZone` de raio 9 cobre os barrancos das duas margens.
  Com os pés mais de 0,3 m acima do terreno o atoleiro não liga (é o que salva o deck), mas o primeiro e o
  último passo da ponte, no barranco, contam como atoleiro.
- **A sucuri e o jacaré continuam só como marcação**: os `HazardSpot` de `anaconda` e os `PredatorSpawns` do
  mapa estão lá, sem leitor, esperando a F3 e a F4.
- `PROTOCOL_VERSION` continua **1** (a F2 não tocou na rede, como manda o R1).

**F3 (publicada em 0.9.16, 2026-11-29).** O jacaré: `Predator` + `PredatorPuppet`, o estado "preso", a
réplica na rede com `PROTOCOL_VERSION` **1 → 2**, e o drone marcando predador. Suítes: `check_scripts`
19/19, `unit_tests` 659/659, `flow_test` 25/25, `playthrough` 23/23, `net_unit` 19/19 (sandbox
`net_predator` 40/40), `net_test` 17/17. Mato Grosso intacto: nenhum contrato dele declara `hazards`.

Decisões de integração desta fase, que valem como contrato daqui para a frente:
- **`C_PREDATOR_HIT` (0x48) nasceu aqui, e por necessidade.** O `C_SHOT` carrega **só id de javali**, então o
  tiro do cliente no predador virava sangue na tela e nunca chegava ao anfitrião: **só o anfitrião matava
  jacaré**, e o critério de aceite 5 ("um preso, o outro mata o jacaré e solta") valia pela metade. Como o
  `PROTOCOL_VERSION` já ia 1 → 2 nesta versão, o registro saiu de graça; depois exigiria um protocolo 3.
  Validado como acerto de javali: predador vivo, dano ≤ dano da arma, distância ≤ alcance, e a distância
  medida no anfitrião dentro de `net.hit_claim_tolerance_m`.
- **Todo dano no caçador é aplicado pela máquina da vítima (R1 ao pé da letra), inclusive a mordida da
  investida.** O `Predator` nunca chama `apply_damage` em caçador: empurra os números com
  `Player.set_held_source(kind, damage_per_s, drag_speed_mps, jaws_m, bite_damage)` — mesmo padrão "push" que
  o `HazardManager` da F2 usa para `set_hazard_state` — e chama `set_held`. **`PlayerBase.set_held` não
  mudou de assinatura**: quem quiser isso no contrato tem de acrescentar `set_held_source` a
  `src/core/player_base.gd`.
- **Vítima remota só é solta por `C_GRAB_ESCAPE`**, com um cão de guarda de `struggle_s + retreat_s` para um
  cliente mudo nunca travar o predador em `hold`.
- **A trava de `shore_margin_m` é prisão de posição, não vontade do steering:** `_clamp_to_water` puxa a
  posição de volta dentro do integrador. É o que torna a margem segura uma promessa, e tem teste.
- **Arrasto pelo movimento normal** (o `wish` vira "ir para as mandíbulas"), nunca teleporte: colisão,
  gravidade e rampa continuam valendo.
- **`Ids.PS_BASKING` ganhou significado**, que o plano listava sem explicar: descansar **na superfície**
  enquanto há caçador dentro de `warn_radius_m` que **não** entrou na água. Assim o jogador vê o jacaré
  antes de pisar. Trocar a semântica é trocar um `elif` em `predator.gd`.
- **A seção `R_PREDATOR` do `H_SNAPSHOT` é autodescrita** (começa pelo byte de tipo) e **omitida quando não
  há predador** — as seções de javali e cão não têm byte de tipo, e é isso que mantém o quadro dos outros
  modos byte a byte igual ao de antes. Pior caso medido: **332 B** contra `net.max_frame_bytes` = 1100.
- **Assimetria conhecida e aceita:** `EV_HUNTER_HELD` não carrega id de predador, mas `C_GRAB_ESCAPE` pede
  `predator u8`. O anfitrião trata o byte como **dica** e solta quem estiver segurando aquele slot. Como um
  caçador só pode estar preso por um predador de cada vez, o campo é redundante, não ambíguo.
- **Dados novos:** `turn_speed_deg_s` em `hazards.json` (180 no jacaré, 90 na sucuri), espelhando o
  `turn_speed_deg_s` do javali da §8.6; e `loading.step_weights.hazards` = 1 em `game.json`, que fecha um
  resíduo da F2.
- **Sons:** `caiman_hiss`, `caiman_bite` e `caiman_death`, gravados no ElevenLabs. O sibilo serve aos dois
  usos (aviso a 25 m e telegrafia de 0,9 s) com `pitch` diferente.

Resíduos:
- **Nada foi visto renderizado em jogo.** `tests/shots/map_shot.tscn` monta só o `MapRoot`, **sem o
  `HazardManager` e sem predador**, então ele não mostra o jacaré. O visual foi conferido em cena isolada
  (566 tris, submerso/bocada/morte), nunca na água de verdade do Pantanal — o Y da marola pode precisar de
  ajuste. **Quem fizer a F4 deve estender o `map_shot`, ou fazer um shot da caçada, antes de publicar.**
- **`python tests/web/mobile_probe.py` não rodou.** O `build/web` da árvore era o da 0.9.15 e nenhum grupo
  do probe sabe fazer o caçador ser preso. O que o toque mudou tem teste unitário
  (`test_touch_fire_button_becomes_the_knife_prompt_while_held`): rótulo nos dois botões de tiro, nenhum
  botão novo e nenhum botão de lugar trocado.
- **Som nunca foi ouvido** (headless não toca) e **desempenho na Web não foi medido** (sem
  `load_ab.py --throttle=4`). Cada jacaré é 1 visual de 566 tris + 2 `HitZone`, ≤ 4 vivos.
- **`EV_FULL_SYNC` não cobre predador nem presa.** O predador se recupera sozinho (o snapshot o relista a
  10 Hz) e o estado preso sobrevive na máquina da vítima. **Buraco conhecido, igual ao do `EV_BOSS_HP`:** uma
  presa que *começa* enquanto o cliente está cortado nunca chega a ele, e o anfitrião solta pelo cão de
  guarda (12 s). Não exercitado por teste.
- **Encontros repetidos não foram medidos.** O R8 vale para **um** encontro (medido 19,9 de vida; pior caso
  de dados 63 ≤ 65). Dois encontros seguidos somam mais de 100: o jacaré recua `retreat_s` = 6 s e volta a
  notar quem continuar na água. O plano não proíbe e o caçador pode sair da água, mas ninguém balanceou.
- **O HUD do aliado não mostra "aliado preso".** `GameEvents.hunter_held`/`hunter_freed` são emitidos em
  todas as máquinas, mas nenhum elemento de HUD os consome. A faixa do caçador local funciona (`S_HELD`).
- **Armadilha achada ao fechar, que a F4 vai encontrar:** `set_held(true)` põe a faca na mão e **ser solto
  não a guarda de volta**. No teste de rede isso fez o cliente "atirar" 8 vezes com a faca a 6 m do jacaré,
  sem acertar nada. Se isso é o comportamento desejado em jogo, ninguém decidiu — o dono nunca foi
  perguntado. O teste agora chama `bot_select_weapon(0)` antes de resgatar.
- **A sucuri continua sem leitor:** `PREDATOR_KINDS` do `HazardManager` tem só `caiman` e o campo `anaconda`
  do contrato segue ignorado. O `Predator` já é genérico para ela (`stalk_speed_mps` 0, `single_use`,
  `trigger_radius_m`, `retreat_s` 999): **a F4 não deve escrever lógica de presa nenhuma**, só montar o bicho
  a partir do `HazardSpot` em vez do `Marker3D` de `PredatorSpawns`.

**F4 (publicada em 0.9.18, 2026-12-02).** A sucuri: montada a partir do `HazardSpot`, som por espécie,
visual novo e o `map_shot` enxergando predador. Suítes: `check_scripts` 19/19, `unit_tests` 680/680,
`flow_test` 26/26, `playthrough` 23/23, `net_unit` 19/19. Rede intocada: `PROTOCOL_VERSION` continua **2**
(a sucuri já estava em `NetCodec.PREDATOR_KINDS` desde a F0). Nenhum número de `data/hazards.json` mudou,
e nenhuma lógica de presa nova foi escrita.

Decisões de integração desta fase, que valem como contrato daqui para a frente:
- **A F3 não tinha generalizado três coisas**, e as três foram corrigidas no `Predator` com o mesmo
  predicado, "emboscador" = `stalk_speed_mps <= 0`:
  1. **`_give_up()`** (novo): o emboscador que perde o alvo volta a `submerged` **ainda armado**, em vez de
     ir para `retreat`. Sem isso, `retreat_s` 999 fazia com que **passar a 7 m da baía e seguir caminho
     desarmasse a sucuri para sempre, sem o jogador nunca a ter visto**. Quem nunca saiu de casa não recua.
     O jacaré não mudou.
  2. **`_submersion_for`**: o emboscador é sempre `SUB_LAND`. Sem isso a sucuri da Baía Grande, que fica
     0,37 m **dentro** da região de água, teria submersão 1,0 — invisível. O jacaré não mudou.
  3. **`_tick_hold`**: o arrasto busca `_axis_point_near(_xz)` (o eixo da água) em vez de `_home`. É a
     **única** que mexe no jacaré. O comentário da função já prometia "drags towards the middle of the
     water"; para o jacaré, cuja casa é dentro da água, dá quase o mesmo, mas a casa da sucuri é a margem e
     arrastar para casa levaria a vítima **para fora** da água. Há teste de que o arrasto dos dois termina
     dentro da água, nos dois pontos reais do mapa.
- **A esquiva do bote não desarma a sucuri** (`_give_up` cobre também o bote perdido e o alvo que morre
  durante o bote). Com 0,5 s de telegrafia e 1,8 m de alcance, esquivar é fácil: se desarmasse, o perigo
  sumiria sem custar nada. Só o **agarrão** gasta o `single_use`. Trocar isso é trocar o corpo de
  `_give_up`, e há teste cobrindo os dois lados.
- **A sucuri nasce do `HazardSpot`; o jacaré continua no `PredatorSpawns`.** `_water_at` (que exige
  `is_inside_xz`) não serve a ela: medido, `SucuriBaiaSeca` fica **1,00 m fora** da borda da Baía Seca e
  seria descartada. O auxiliar novo `_water_near(at, margin)` pega o corpo d'água mais próximo com borda a
  ≤ `shore_margin_m` (6,0 na sucuri).
- **Ordem do RNG:** o embaralho do jacaré roda primeiro e idêntico ao da F3, e o da sucuri só roda quando o
  contrato pede sucuri. Logo os contratos 1 e 2 mantêm o sorteio da arraia da F3; **nos contratos 3 a 5 o
  rolo da arraia muda**, porque o sorteio da sucuri consome o mesmo `_rng`. Sem um RNG separado não dá para
  evitar, e a arraia é aleatória de propósito.
- **O aviso a 6 m saiu de graça, sem código.** Com `notice_depth_m` 0,0 a sucuri entra em `stalk` assim que
  há caçador alcançável, `_tick_stalk` chama `_warn` todo quadro e o `_warn` já filtra por `warn_radius_m`.
  O bote só acontece dentro de `trigger_radius_m`, porque `_lunge_range()` com `lunge_speed_mps` 0 cai nele.
- **Som por espécie:** `Predator.SOUNDS[kind] = {hiss, bite, death}` no lugar dos três ids fixos em
  `caiman_*`. Ids novos `snake_hiss`, `snake_bite` e `snake_death`, gravados no ElevenLabs.
- **`tests/shots/map_shot.gd` enxerga predador** (`--predator=<kind>`, `--predator-state=<estado>`): monta
  `Predator` de verdade nos pontos reais, com um mundo mínimo, e acrescenta 2 vistas por bicho. Sem o
  argumento novo os 8 tiros de sempre saem idênticos. **Fecha o resíduo da F3:** a sucuri foi vista na água
  de verdade antes de publicar, nos dois pontos.

Resíduos:
- **A sucuri aparece no barro pelado, não no piri.** Olhada nos dois pontos com o `map_shot`: o
  `reed_clump` é sorteado pela `FloraZone` de margem e não há moita garantida no ponto. Ela se lê bem
  (novelo verde-oliva com faixas pretas, cabeça erguida, 774 tris), mas o "escondida no piri" do plano é
  fala, não imagem. O conserto é o mesmo do ninho de marimbondo da F2: o asset traz a própria moita.
- **Nada foi ouvido.** Headless não toca som; os três MP3 novos só foram conferidos como arquivo
  (128 kbps, 44,1 kHz, estéreo) e por `test_assets`.
- **`snake_bite` saiu com 3,0 s**, não com os 0,9 s pedidos ao modelo, e o MCP gerou os três com
  `prompt_influence` 0,3, não com os 0,6 que o `_about` do `sfx_prompts.json` descreve (o MCP não expõe
  esse parâmetro). As durações reais e o 0,3 estão registrados nas três entradas da folha.
- **Animação só vista em quadro parado.** O `map_shot` congela o estado; `hold`, `lunge` e a morte nunca
  rodaram em movimento. O `art-director` sinalizou como pontos frágeis a cauda (pode ler como espinho vista
  de trás), os gomos do pescoço e a mandíbula muito aberta no bote.
- **`mobile_probe.py` e desempenho na Web não rodaram.** A F4 não mexe em toque nem em rede, e cada sucuri
  é 774 tris + 2 `HitZone`.
- **Encontros repetidos continuam sem balanceamento**, como na F3: a sucuri rearma depois de uma esquiva e
  ninguém mediu quem insiste em voltar.
- **O HUD do aliado continua sem "aliado preso"** — resíduo da F3, não tocado aqui.

**F5 (publicada em 1.0.0, 2026-12-02).** O porco-monteiro e a fauna protegida com multa. Suítes:
`check_scripts` 19/19, `unit_tests` 705/705, `flow_test` 26/26, `playthrough` 25/25, `net_unit` 19/19.
**`net_test` 16/17 em cada uma das três rodadas, mas o cenário que falha MUDA entre elas (`predator` ou
`rejoin`): os dois são intermitentes, e o do `predator` falha também na 0.9.18 limpa. Ver o aviso abaixo.**
**Rede intocada:** `PROTOCOL_VERSION` continua **2** e nenhum byte novo foi ao fio.
Mato Grosso intacto: nenhum contrato dele declara `wildlife`, então o gerente nem é montado lá.

Decisões de integração desta fase, que valem como contrato daqui para a frente:
- **Tipo de javali novo entra no FIM da lista, nunca no meio.** O tipo viaja como índice `u8` da posição em
  `Data.get_boar_type_ids()` (`hunt_host_sync.gd:418`, `hunt_replica.gd:619-625`). O `monteiro` é o índice 5
  e os cinco anteriores não se mexeram, então o protocolo não mudou — mesmo caminho do `boss` na 0.9.11.
  Inserir no meio renumeraria tipo e trocaria javali por javali no cliente.
- **O monteiro não entra no contrato 1.** Aquele contrato ensina a água; não ensina bicho novo também. Ele
  substitui 1, 1, 2 e 3 dos `boar` nos contratos 2 a 5, com os totais de javali **inalterados**
  (7/10/13/16/19).
- **Identidade do monteiro: ágil e insistente, não pesado.** Vida 70–120 contra 126–224 do macho,
  `run_speed_mps` 9,0, 4 investidas, telegrafia 0,7 s — mas `charge_damage` **22**, *menos* que os 25 do
  macho. Menos massa atrás das presas; o que incomoda é ele não desistir.
- **A fauna protegida não morre, e isso é desenho, não economia de código.** `CritterVisualBase` **não tem**
  `play_death`. O tiro cobra a multa, espanta o bicho e ele sai do mapa: sem abate, sem carcaça, sem
  recompensa, fora de `boars_total`, `shots_hit`, `kills` e do placar de co-op. O castigo é o dinheiro.
- **A multa é cobrada uma vez por bicho.** A primeira `HitZone` acertada desliga **as duas** na hora, então
  os chumbos de uma cartucheira no mesmo quadro cobram uma multa só. Há teste com raio de física real.
- **`total_money = max(0, abates + bônus − multas)`.** Nunca negativo. Sem fauna, `fines_money` é 0 e a
  igualdade antiga (`total == abates + bônus`) continua valendo onde já valia — é o que preservou as suítes.
- **RNG próprio, e isto é a lição da F4 aplicada.** `WILDLIFE_SEED_SALT` (0xFA17A) é diferente do
  `HAZARD_SEED_SALT`, e o `WildlifeManager` tem o seu `RandomNumberGenerator`. Na F4 a sucuri passou a
  consumir o `_rng` do gerente de perigos e **mudou o sorteio da arraia dos contratos 3 a 5**. Aqui não:
  há teste de que predadores e 8 rolagens do `_rng` dos perigos saem idênticos com e sem fauna montada.
- **A fauna é 100% local, nunca na rede** (R1). Cada máquina monta a sua a partir da mesma semente; a multa
  é do caçador local e julgada na máquina dele. Nenhum registro novo, nada em `net_codec`.
- **Só o tuiuiú perde a caixa de tiro ao fugir,** porque é o único que sai do chão (o `Rig` sobe 2,2 m e a
  caixa ficaria no chão, virando fantasma que cobraria multa por um tiro que não acertou). O critério é o
  dado `flees_flying`, não o id fixo. Capivara e cervo fogem correndo e continuam acertáveis. **Se o tuiuiú
  só se assustou e pousou, as caixas voltam**; se levou tiro, não voltam — ele está indo embora.
- **As caixas cobrem a união das poses, não a pose neutra.** Elas são fixas na raiz enquanto o asset anima
  dentro delas, então foram dimensionadas pela AABB medida em três poses (neutra, pastando/espreitando e o
  pico do susto). Antes disso o bicho que abaixava o pescoço tirava a cabeça da caixa e **um tiro em bicho à
  vista não acertava nada**. `head` e `body` valem a mesma multa, então caixa folgada não é exploração.
- **Intervalo mínimo entre sustos** (`startle_cooldown_s` 3,0): sem ele, bicho encurralado pela margem ou por
  obstáculo, com o caçador parado no raio, reengatilhava o som de susto em laço.
- **Som:** `capybara_call`, `jabiru_call` e `deer_snort`, gravados no ElevenLabs pela sessão principal. O
  retorno sonoro da multa reusa o `ui_error` que já existia — nenhum som novo para isso.
- **Correção de contrato achada aqui, e que não é da F5:** o teto de `HitZone` da §13.1 de
  `docs/arquitetura.md` dizia **72** e já não fechava — cada javali tem **4** zonas, então 19 javalis são 76
  e os 26 da horda são 104. Reescrito com o número real e o pior caso de cada modo (Pantanal contrato 5: 96;
  horda nível 2: 104).

Resíduos:
- 🔴 **`net_test::predator` falha INTERMITENTEMENTE, e a falha já está no ar na 0.9.18.** Três rodadas
  nesta sessão, com worktree limpo na 0.9.18 ao lado do tronco com a F5:

  | # | Árvore | Como rodou | `predator` | `rejoin` |
  |---|---|---|---|---|
  | 1 | tronco (F5) | em seguida ao `net_unit` | **passou** | falhou (34 de 46) |
  | 2 | **0.9.18 limpa** | sozinha | **falhou (6 de 40)** | passou |
  | 3 | tronco (F5) | **sozinha** | **falhou (6 de 40)** | passou |

  **O que isso prova e o que não prova.** Prova que **não é regressão da F5**: falha na 0.9.18 sem uma linha
  desta fase. Prova que a teoria antiga — "só falha disputando CPU com outra suíte, sozinha passa 17/17",
  registrada na sessão da 0.9.17 — **está morta**: a rodada 3 foi isolada e falhou mesmo assim. **Não**
  prova determinismo: o cenário passou uma vez no tronco, então é intermitente, e quem for investigar
  precisa rodar várias vezes, não uma.

  Quando falha, falha sempre com as mesmas seis e os mesmos números:
  ```
  FAIL predator_died_on_the_host: ids=[1]          ← o jacaré NÃO morre
  FAIL predator_killed_signal: sinais: 0
  FAIL ev_predator_death_crossed: fio: []
  FAIL predator_gone_on_the_client: ids=[1]
  FAIL host_encounter_under_the_65_ceiling: o anfitriao perdeu 85.0 de vida na presa (teto 65.0)
  FAIL host_hunter_survived_the_encounter: vida 0.0 de 85.0 no momento da presa
  ```
  **Isto viola a R8** ("nenhum perigo mata de vida cheia", teto de 65 por encontro): intermitente, mas
  quando acontece o caçador morre. A leitura das seis juntas é pior que o resíduo de "encontros repetidos"
  da F3 — o predador **nunca morre**, então a presa nunca termina e o caçador sangra até zero. Não é
  balanceamento: é o caminho de morte do predador que não fecha em co-op.
  **Hipótese, não confirmada:** a F3 rodou `net_test` e deu **17/17** (seção 0, entrada da F3); a **F4 não
  rodou `net_test`** — a entrada dela lista `net_unit` e omite o `net_test` — e a F4 mexeu no `Predator`,
  inclusive em `_tick_hold`, que o relatório dela descreve como "a **única** que mexe no jacaré". Suspeito
  número um: a generalização da sucuri na F4, publicada sem a suíte que a teria pegado.
  **Fora do escopo da F5 de propósito** (o dono pediu "a F5 e só a F5", e a F5 não toca em predador nem em
  rede), e a 1.0.0 saiu mesmo assim porque o defeito **já estava publicado na 0.9.18** — segurar a 1.0.0 não
  conserta nada no ar, só atrasa a fauna. **É o candidato número um da próxima sessão.**
- ⚠️ **`net_test::rejoin` também é intermitente:** falhou uma vez (34 de 46) e passou nas outras duas,
  inclusive na 0.9.18 limpa. Teste ponta a ponta com servidor e relógio reais.
- **Regra que sai desta sessão: rode `net_test` TODA fase, sozinha, e mais de uma vez se der vermelho.**
  Foi pular essa suíte na F4 que deixou o defeito do predador chegar ao ar, e é a intermitência dela que
  faz uma rodada só não valer como prova — nem de que está bom, nem de que está quebrado.
- **Nada foi ouvido.** Headless não toca som; os três MP3 novos só foram conferidos como arquivo
  (128 kbps, 44,1 kHz, estéreo) e por `test_assets`. O MCP gerou os três com `prompt_influence` 0,3, não com
  os 0,6 que o `_about` da folha descreve (o MCP não expõe esse parâmetro) — igual à F4, e registrado nas
  três entradas.
- **Movimento só visto em quadro parado.** O `map_shot` ganhou `--critter=<species>` e
  `--critter-state=idle|walk|flee` e os três bichos foram vistos no Pantanal de verdade, mas congelados. A
  fuga em movimento e a cabeça abaixando nunca rodaram. Os screenshots não desenham as caixas de tiro, então
  o alargamento delas foi conferido por número medido, não por imagem.
- **Pontos frágeis da arte, sinalizados pelo art-director:** as asas abertas do tuiuiú são tábuas finas de
  perfil e uma linha de frente (a leitura de longe vem do colar vermelho e da cabeça preta); o pescoço dele
  ficou curto; a galhada do cervo é fina; as pernas dos três são retas, sem joelho. Nenhum dos três foi visto
  sob a luz real do mapa com a cena completa, e nenhum tem LOD (igual ao jacaré e à sucuri).
- **Orçamento de material do Pantanal está apertado.** Medido com tudo instanciado ao mesmo tempo: 32 de 32.
  Esse pior caso **não é alcançável em jogo** (soma os 6 tipos de javali e as 6 armas juntos, e nenhuma
  caçada faz isso: o contrato 5 tem 5 tipos e o caçador leva ≤ 2 armas), então o número realista é **≈ 27 de
  32**. Mesmo assim, o Pantanal é o mapa mais caro em material do jogo e **o próximo mapa merece auditoria
  antes de somar material novo**. Mato Grosso está em 24.
- **Constantes de aparência da fauna ficaram no código** (giro de 240°/s e ×2 na fuga, raio de chegada,
  margens de borda do mapa 6 m, de lavoura 2 m e de margem d'água 1 m, raio de corpo 0,6 m). Não são
  balanceamento — não há combate nem perseguição, logo não decidem vitória nenhuma. **Se algum dia alguém
  for afinar o giro, o lugar é `wildlife.json`**, ao lado do `turn_speed_deg_s` dos predadores.
- **Nascimento pode render um bicho a menos num mapa com pouca água.** Capivara e tuiuiú só aceitam ponto
  seco a ≤ 12 m da borda d'água e a ≥ 30 m do `PlayerSpawn`; esgotadas as 40 tentativas, desiste em silêncio.
  No Pantanal real nunca falhou (12 sementes testadas), mas num mapa novo e seco pode.
- **`mobile_probe.py` e desempenho na Web não rodaram.** A F5 não mexe em toque nem em rede, e a etapa de
  carga `wildlife` ficou fora da medição de `load_ab.py --throttle=4`. Mesmo resíduo das F1 a F4: **ninguém
  nunca mediu o Pantanal na Web.**
- **Fauna num cliente de co-op de verdade não foi exercitada.** A montagem é a mesma em todo papel e
  `net_test`/`net_unit` passam, mas nenhum teste de rede roda um cliente com fauna ativa.
- **O HUD do aliado continua sem "aliado preso"** — resíduo da F3, nunca tocado.
- **Encontros repetidos com predador continuam sem balanceamento** — resíduo da F3 e da F4.
- **A sucuri continua aparecendo no barro pelado, não no piri** — resíduo da F4.

---

## 1. Restrições duras (não negociáveis)

| # | Restrição | Onde |
|---|---|---|
| R1 | **Dano no caçador é julgado na máquina da vítima.** `RemoteHunter.apply_damage` é no-op; o dono do caçador aplica e reporta. Todo perigo segue essa regra: zona (lama, arraia, marimbondo) é 100% local, sem protocolo | `src/player/remote_hunter.gd:178`, `src/boars/boar.gd:985` |
| R2 | **Nenhum corpo de física novo.** Javalis e cães já andam por steering, sem `CharacterBody3D` (§8.6). Predador segue a mesma regra: posição integrada, Y = `get_height`, presença só por `HitZone` | `docs/arquitetura.md` §8.6, §13.1 ("0 corpos de IA") |
| R3 | ≤ 200 shapes estáticas, ≤ 165 draw calls típicos, ≤ 6 partículas ativas. Predadores entram no orçamento: **≤ 4 vivos**, ≤ 1200 tris cada | §13.1 |
| R4 | ~~Javalis e cães tratam água como **obstáculo** do `ObstacleGrid`: não nadam.~~ **Revista na 0.9.17** (bug do dono: cão e javali não atravessavam o rio). Vale agora: **açude** (`points` vazio) continua obstáculo e se contorna; **corixo** (cápsula) **não é obstáculo** — javali e cão atravessam **a vau**, com `wading.animal_speed_mult` de velocidade e o corpo na lâmina d'água (`MapRoot.ford_y`). Continuam sem nadar, sem corpo de física e sem registro de rede novo. O jacaré só ameaça o caçador | `src/world/map_root.gd`, `src/boars/boar.gd`, `src/dogs/dog.gd`, §8.6 |
| R5 | `project.godot` e `export_presets.cfg` são da sessão principal. **Nenhuma ação de input nova**: soltar-se usa o golpe de faca (`fire`) que já existe | `CLAUDE.md` |
| R6 | Arte 100% procedural. Nenhum PNG novo. O fundo pintado do menu do Pantanal, se houver, vem do dono | `CLAUDE.md` |
| R7 | Registro novo na rede exige **`PROTOCOL_VERSION` 1 → 2**: cliente antigo ignoraria o registro e dessincronizaria. Conferir na F0 que o lobby recusa versão diferente | `src/core/net_codec.gd:5` |
| R8 | Morte em modo contrato encerra a caçada (`DEFEAT_DEATH`) — não existe "no solo" fora da horda. Logo: **nenhum perigo mata de vida cheia**. Teto de dano de um encontro inteiro: 65 | §8.8 |
| R9 | Adicionar mapa é **dado + cena, sem código novo** (§8.5). O que exigir código novo (água em corixo, vau, perigos) é mudança de engine, não do mapa — e entra nas fases certas | §8.5 |

---

## 2. Os perigos (catálogo e escolha)

Oito candidatos levantados, cinco escolhidos. O critério foi: **autêntico do Pantanal**, **evitável por decisão
do jogador**, **barato no celular** e **legível em 1 segundo** (o jogador precisa entender o que o machucou).

| Perigo | O que faz | Custo | Fase |
|---|---|---|---|
| **Jacaré-do-pantanal** | Pedido do dono. Vive no corixo e nas baías. O caçador que entra na água funda é perseguido, mordido e **preso**: dano por segundo e arrasto para o fundo. Sai com a faca | alto (IA + presa + rede) | **F3** |
| **Atoleiro** | Faixas de lama na vazante e nas margens: velocidade ×0,45, sem corrida, fôlego drenando e **passo barulhento** (chama javali). Nenhuma IA | baixo | **F2** |
| **Ferrão de arraia** | Pisar na água rasa pode render um ferrão: dano + **sangramento** até usar o kit. Faz a margem ser respeitada, não só o fundo | baixo | **F2** |
| **Marimbondos** | Ninhos nas árvores da cordilheira. Tiro perto ou encostar solta a nuvem: dano por segundo, visão embaçada, mira tremendo. Só sai correndo — e correr faz barulho | baixo | **F2** |
| **Sucuri** | Escondida no piri da margem. Agarra de perto (reusa a presa do jacaré), arrasta para a água, sai com a faca. Dá o aviso: assobio a 6 m | médio (reusa F3) | **F4** |
| Fauna protegida + multa | Capivara, tuiuiú e cervo-do-pantanal passeando. Atirar sem ser atacado = multa em R$. Fecha o tema "salvar a lavoura **e a fauna**" | médio (arte) | **F5** |
| Onça-pintada | **Fora desta frente por decisão do dono:** ela é o destaque de um mapa futuro, e **o caçador não a mata** — quando entrar, entra como presença, não como alvo | — | **não entra** |
| Enchente com nível subindo | Mapa mudando no meio da caçada. Caro em terreno, água e minimapa | alto | **descartado** |

**Decisão de desenho que vale para todos:** o perigo tem sempre (1) **aviso** antes do dano, (2) **rota
alternativa** (a ponte, a margem rasa, a volta pela cordilheira) e (3) **resposta do jogador** (faca, kit,
correr). Perigo sem resposta é castigo, e castigo faz o jogador fechar a aba.

### 2.1 Por que estes, e não mais
Cinco perigos já dão ao Pantanal uma gramática própria: **a água é inimiga, o chão é inimigo, o ar é inimigo**.
Cada um ataca um recurso diferente — vida (jacaré), fôlego e silêncio (atoleiro), vida ao longo do tempo
(arraia), mira (marimbondo). Um sexto na primeira entrega só diluiria a leitura.

---

## 3. Arquitetura: o subsistema de perigos

Tudo novo mora em `src/world/hazards/` (dono: **game-developer**, Pacote B) e em `data/hazards.json`
(dono: **game-systems**). Nenhum número no código.

```
src/world/hazards/
├── hazard_manager.gd     Node3D. Montado pelo HuntController numa etapa nova de carregamento.
│                         Lê as marcações da cena, aplica efeitos de zona ao caçador local a 10 Hz
│                         e roda os predadores. Em rede, só o anfitrião decide os predadores.
├── hazard_zone.gd        Marker3D. points (PackedVector2Array local) + radius_m. Vazio = círculo.
│                         kind = &"mud". Mesma geometria de cápsula da água (4.1).
├── hazard_spot.gd        Marker3D. kind = &"anaconda" | &"wasp_nest". Ponto fixo, raio de gatilho.
└── predator.gd           Node3D. Máquina de estados + Steering (reusa src/boars/steering.gd).
    predator_puppet.gd    Réplica do cliente (espelha src/boars/boar_puppet.gd).
```

**Ajuste de fase (decidido ao rodar a F1):** `hazard_zone.gd` e `hazard_spot.gd` nascem **na F1**, só com os
`@export`, sem lógica nenhuma. Motivo: assim o layout do Pantanal nasce completo (`MudZones`, `HazardSpots`,
`PredatorSpawns` já posicionados) e a F2 não reabre a cena do mapa — ela só acrescenta comportamento. A F2
faz o `hazard_manager.gd`; a F3, o `predator.gd` e o `predator_puppet.gd`.

**Por que um gerente único e não um nó por perigo:** 10 Hz num laço só, sem alocação por frame (§13.1), e um
único ponto onde a autoridade de rede é decidida. Zona é geometria pura — não precisa de nó ativo na cena.

### 3.1 O que a F0 acrescenta ao contrato (`docs/arquitetura.md`, dono: sessão principal)

`src/core/ids.gd`:
```gdscript
# Hazards (docs/plano_pantanal.md)
const H_CAIMAN: StringName = &"caiman"
const H_ANACONDA: StringName = &"anaconda"
const H_STINGRAY: StringName = &"stingray"
const H_WASPS: StringName = &"wasps"
const H_MUD: StringName = &"mud"
# Predator states (prefixo PS_, como BS_ do javali e DS_ do cão)
const PS_SUBMERGED: StringName = &"submerged"
const PS_BASKING: StringName = &"basking"
const PS_STALK: StringName = &"stalk"
const PS_LUNGE: StringName = &"lunge"
const PS_HOLD: StringName = &"hold"
const PS_RETREAT: StringName = &"retreat"
# Hunter statuses (HUD)
const S_WADING: StringName = &"wading"
const S_MUD: StringName = &"mud"
const S_BLEEDING: StringName = &"bleeding"
const S_SWARMED: StringName = &"swarmed"
const S_HELD: StringName = &"held"
```
**Achado da F0:** `I_RUBBER_BOOTS` **não** entra aqui antes da F2 — `tests/unit/test_data.gd` exige que todo
`Ids.I_*` já exista em `data/equipment.json`. O id e o item nascem juntos na F2, e como `src/core/` é da
sessão principal, é a sessão da F2 que acrescenta o id (e o espelho em `tests/lib/contract_sigs.gd`).

`src/core/game_events.gd` (só declara sinais):
```gdscript
# Hazards (docs/plano_pantanal.md)
signal hazard_warning(kind: StringName, position: Vector3)          # HUD: aviso + som, antes do dano
signal hunter_status_changed(slot: int, status: StringName, on: bool)
signal hunter_held(slot: int, kind: StringName)                      # preso pelo jacaré/sucuri
signal hunter_freed(slot: int, kind: StringName)
signal predator_killed(kind: StringName, position: Vector3)
```

`src/core/hunt_world.gd` (API lida por HUD, drone, minimapa e testes):
```gdscript
func get_water_depth_at(_x: float, _z: float) -> float: return 0.0   # 0 = seco
func is_in_mud(_x: float, _z: float) -> bool: return false
func get_predator_ids() -> PackedInt32Array: return PackedInt32Array()
func get_predator_position(_id: int) -> Vector3: return Vector3.INF
func get_predator_kind(_id: int) -> StringName: return &""
func get_predator_state(_id: int) -> StringName: return &""
func get_hazard_spots(_kind: StringName) -> PackedVector3Array: return PackedVector3Array()
```

`src/core/player_base.gd`:
```gdscript
func set_held(_held: bool, _by_position: Vector3) -> void: pass   # trava o movimento, limita o olhar
func is_held() -> bool: return false
func get_status(_status: StringName) -> bool: return false         # wading/mud/bleeding/swarmed/held
```
`heal()` passa a **limpar `bleeding`** (é a resposta comprada do jogador ao ferrão).

`src/core/net_codec.gd` (R7: `PROTOCOL_VERSION` → 2):
```gdscript
const R_PREDATOR: int = 0x31      # no H_SNAPSHOT: id u8, kind u8, x/z u16, yaw u8, state u8, target_slot u8
const EV_PREDATOR_DEATH: int = 0x32
const EV_HUNTER_HELD: int = 0x33   # slot u8, kind u8, on u8
const C_GRAB_ESCAPE: int = 0x47    # cliente avisa o anfitrião que se soltou
const MAX_PREDATORS_PER_HUNT: int = 4
const PREDATOR_KINDS: Array[StringName] = [&"caiman", &"anaconda"]
const PREDATOR_STATES: Array[StringName] = [&"submerged", &"basking", &"stalk", &"lunge", &"hold", &"retreat"]
```
**Achado da F0 sobre o R7:** `server/rooms.js:154` já recusa `join` cujo `v` **ou** `proto` difira do
anfitrião (há teste: `rooms.test.js`, "version and proto mismatch"). Como o `v` é a versão do jogo, sala
misturando builds já é impossível hoje. Subir `PROTOCOL_VERSION` para 2 na F3 continua valendo (cinto e
suspensório, custo de duas linhas de teste), mas não é a única trava. Na F0 as constantes entraram com
`PROTOCOL_VERSION` ainda em **1**: nada delas vai ao fio antes da F3.

`src/core/scene_paths.gd`:
```gdscript
const FAUNA_DIR: String = "res://assets/models/fauna/"
static func predator_visual(kind: StringName) -> String: return FAUNA_DIR + String(kind) + "_visual.tscn"
```
E `src/core/predator_visual_base.gd` (espelha `dog_visual_base.gd`: origem no chão, frente -Z,
`set_state(state)`, `play_attack()`, `get_zone_boxes()` para as `HitZone` de cabeça e corpo).

A §8.5 ganha os nós novos da cena de mapa:
```
├── Water (Node3D) → WaterBody …     points = corixo (cápsula); vazio = baía (círculo de hoje)
├── MudZones (Node3D) → HazardZone …
├── HazardSpots (Node3D) → HazardSpot …
└── PredatorSpawns (Node3D) → Marker3D …   dentro de um WaterBody
```

---

## 4. Mudanças de engine que o Pantanal exige

### 4.1 Água em corixo: `WaterBody` vira cápsula (F1)
Hoje `WaterBody` é um círculo (`radius_m`). O Pantanal é feito de **corixos** — canais compridos. Mudança
mínima: `@export var points: PackedVector2Array` em XZ local; vazio mantém o círculo de hoje (zero regressão
em Mato Grosso). A distância passa a ser **distância até a polilinha**, e isso serve aos quatro consumidores:

- **Terreno** (`map_root.build_heightmap` — o rascunho dizia `build_props_and_water`, que é onde a água é
  *montada*, não onde o terreno é cavado): cava `depth_m` onde a distância ≤ `radius_m`, com o `POND_BLEND_M`
  de hoje. Custo: 129² amostras × ~12 segmentos ≈ 200 k operações, uma vez na carga.
- **Malha da água**: círculo continua `PlaneMesh`; corixo vira fita de quads ao longo da polilinha, 0,3 m
  abaixo da borda, 1 draw call. O material `assets/materials/water.tres` não muda.
- **ObstacleGrid**: ~~círculos ao longo da polilinha, só do núcleo fundo~~ — **revisto na 0.9.17**. O corixo
  do Pantanal corta o mapa de ponta a ponta, então esses círculos eram um **muro**: o cão ficava preso na
  margem quando o caçador cruzava e javali nenhum chegava ao outro lado (bug relatado pelo dono). Hoje o
  corixo **não registra obstáculo nenhum** e javali e cão atravessam a vau. A cena que o dono descreveu
  continua valendo pelo outro lado: atravessar custa velocidade, o bicho fica exposto na água, e quem está
  na margem rasa segue obrigando o caçador a molhar o pé.
- **Minimapa** (`minimap_baker`): mesma função de distância; as cores `water`, `water_edge` e `wet` já existem
  em `game.json`.

### 4.2 Vau: o caçador na água (F2) — e os animais (0.9.17)
Hoje a água não faz nada com o jogador — ele só desce no terreno cavado. Passa a ter três faixas por
profundidade (`hazards.json.wading`): seco, **raso** (< 0,4 m: ×0,75, respingo, barulho) e **fundo**
(≥ 0,9 m: ×0,45, sem corrida, fôlego drenando, mira instável). **Nadar fica fora do escopo**: nenhum corpo
d'água do mapa passa de 1,8 m e o caçador atravessa a pé (medido na F1: corixo 1,30 m, baía grande 0,90 m,
baía seca 1,09 m). Isso evita câmera submersa, shader de tela e um estado de movimento inteiro.

**Vau dos animais (0.9.17).** Javali e cão passaram a atravessar o corixo: `wading.animal_speed_mult`
(0,55, entre o raso e o fundo do caçador) e Y = `MapRoot.ford_y(get_height, ford_depth, sink)`, que põe o
corpo na lâmina em vez do fundo cavado (`Boar.WADE_SINK_M` 0,45 × `body_scale`, `Dog.WADE_SINK_M` 0,35 —
escalado no javali para o leitão não submergir e o chefão não raspar). Entrada na água toca `water_splash`,
só na transição seco→molhado. O limiar de "está na água" reusa `wading.shallow_depth_m`. `BoarSpawner`
passou a rejeitar ponto molhado no sorteio, porque o `ObstacleGrid` já não protege a água.

**Armadilha achada na F1, obrigatória para a F2:** `HuntWorld.get_water_depth_at(x, z)` é consulta de
terreno em XZ — **sobre a pinguela ela devolve 1,27 m**, porque embaixo da ponte há água. O efeito de vau tem
de comparar também o **Y dos pés** com a lâmina (`WaterBody.get_rim_at(x, z)` menos
`MapRoot.WATER_SURFACE_BELOW_RIM_M`). Sem isso, andar na ponte dá sensação de estar dentro da água — e a
ponte é justamente a rota que deveria ser segura.

### 4.3 Preso (F3, reusado na F4)
`set_held(true, pos)`: movimento travado, olhar limitado a um cone de 45°, dano por segundo, arrasto para a
água. Sair: **golpe de faca** (todo mundo tem faca nível 1, preço 0 em `data/upgrades.json` — a faca nível 4
solta num golpe só, o que vende a melhoria), **se debater** (`struggle_s`, mais lento) ou **o companheiro
atirar**. Precedente pronto: o estado "no solo" da horda nível 2 já tem entrada travada e revive. Em rede,
`EV_HUNTER_HELD` serve para o aliado ver e socorrer.

---

## 5. Dados

### 5.1 `data/hazards.json` (novo, validado em `data_registry`)
```json
{
  "version": 1,
  "wading": {"shallow_depth_m": 0.4, "deep_depth_m": 0.9, "shallow_speed_mult": 0.75, "deep_speed_mult": 0.45,
             "deep_blocks_sprint": true, "deep_stamina_drain_per_s": 6.0, "noise_radius_m": 16.0,
             "deep_sway_mult": 1.5, "animal_speed_mult": 0.55},
  "mud": {"speed_mult": 0.45, "blocks_sprint": true, "stamina_drain_per_s": 8.0, "noise_radius_m": 14.0},
  "stingray": {"max_depth_m": 0.6, "grace_s": 3.0, "chance_per_s": 0.06, "cooldown_s": 20.0,
               "damage": 12.0, "bleed_per_s": 1.5, "bleed_s": 20.0, "bleed_speed_mult": 0.8,
               "boots_chance_mult": 0.5, "boots_item_id": "rubber_boots"},
  "wasps": {"trigger_radius_m": 2.5, "shot_radius_m": 3.0, "damage_per_s": 4.0, "duration_s": 6.0,
            "escape_distance_m": 15.0, "sway_mult": 2.0},
  "grab": {"look_half_angle_deg": 45.0, "knife_escape_damage": 60.0, "struggle_s": 6.0},
  "predators": [
    {"id": "caiman", "name": "Jacaré", "health": 220.0, "notice_s": 2.0, "notice_depth_m": 0.5,
     "stalk_speed_mps": 2.5, "lunge_speed_mps": 7.0, "lunge_telegraph_s": 0.9, "lunge_damage": 15.0,
     "hold_damage_per_s": 8.0, "drag_speed_mps": 1.2, "retreat_s": 6.0, "shore_margin_m": 2.0,
     "warn_radius_m": 25.0, "reward_money": 0},
    {"id": "anaconda", "name": "Sucuri", "health": 120.0, "notice_s": 0.4, "notice_depth_m": 0.0,
     "trigger_radius_m": 1.8, "single_use": true,
     "stalk_speed_mps": 0.0, "lunge_speed_mps": 0.0, "lunge_telegraph_s": 0.5, "lunge_damage": 0.0,
     "hold_damage_per_s": 6.0, "drag_speed_mps": 0.6, "retreat_s": 999.0, "shore_margin_m": 6.0,
     "warn_radius_m": 6.0, "reward_money": 0}
  ]
}
```
**Um campo acrescentado na 0.9.17**: `wading.animal_speed_mult` 0,55, a velocidade de javali e cão dentro
do corixo (§4.2). Nenhum valor antigo mudou.

**Dois campos acrescentados na F2** (nenhum número pode ficar no código, §9.12): `wading.deep_sway_mult`
1,5 é a mira instável que a §4.2 promete na água funda, e `aim_sway_deg` 0,5 na raiz é quantos graus de
balanço vale cada 1,0 de `sway_mult` acima de 1. Nenhum valor antigo mudou. A altura do ninho de marimbondo
**não** virou dado: o prop passou a trazer o próprio toco seco e a hospedar o ninho a 3 m por construção
(a flora é sorteada, então não há árvore garantida no ponto do `HazardSpot`), e dimensão de prop mora no
asset, como as demais.

**Por que estes números** (R8, teto de 65 de dano por encontro):
- Jacaré: investida 15 + presa 8/s. Quem só se debate leva 6 s → 48. Total 63 < 100. De vida cheia **sempre
  sobra**; ferido, a faca é obrigatória. Com faca nível 1 (30 de dano) são 2 golpes ≈ 1,2 s → ~25 no total.
- `shore_margin_m` 2,0: o jacaré **nunca** passa de 2 m da água. A margem é segura, e essa promessa é o que
  torna o perigo justo.
- Arraia: 6% por segundo em movimento na água rasa, 3 s de carência e 20 s de recarga. Atravessar uma margem
  de quatro passos dá ~15% de chance de ferrão; 12 de impacto + 30 de sangramento = 42, curável com o kit.
- Marimbondo: 4/s por 6 s = 24, e dá para encurtar correndo. Dói pouco e **custa a mira**, que é pior.
- Sucuri: 6/s, `single_use` — uma vez enfrentada, aquele ponto está resolvido. Perigo de exploração, não de
  atrito repetido.

### 5.2 `data/maps.json` — Pantanal
`available: true`, `region: "MS"`, 5 contratos. Economia: o jogador chega aqui com a .308 ou a .30-06, então
`reward_mult` **1,6 → 2,4** e `bonus_money` **4.000 → 20.000** (Mato Grosso termina em 1,5 / 14.500). Totais
de javali: **7, 10, 13, 16, 19**. Escada implementada na F1: `reward_mult` 1,6/1,8/2,0/2,2/2,4,
`bonus_money` 4.000/8.000/12.000/16.000/20.000, `crop_drain_mult` 1,0/1,1/1,25/1,4/1,7 — o dreno sobe mais
rápido que em Mato Grosso porque a roça de lá fica depois do corixo e há **menos** javalis: a pressão na
lavoura vem do relógio, não da quantidade. O contrato 1 paga ~5.500 e o 5 paga ~29.000 (até ~35.000 com tiro
limpo); de propósito, o contrato 1 rende **menos** que o 3º de Mato Grosso, porque é o contrato de aprender
a água. Campo novo por contrato, lido pelo `HazardManager`:
```json
"hazards": {"caiman": 2, "anaconda": 0, "stingray": true, "wasps": true}
```
Rampa implementada na F1 (o rascunho pedia 3 jacarés + 2 sucuris no contrato 5, o que soma 5 e **estoura** o
teto de `MAX_PREDATORS_PER_HUNT` = 4; o jacaré é o perigo-assinatura e o contrato chama-se "O dono do
corixo", então quem cedeu foi a sucuri):

| Contrato | Jacarés | Sucuris | Arraia | Marimbondos |
|---|---|---|---|---|
| 1 | 1 | 0 | não | não |
| 2 | 1 | 0 | sim | não |
| 3 | 2 | 1 | sim | sim |
| 4 | 2 | 1 | sim | sim |
| 5 | 3 | 1 | sim | sim |

O contrato 1 não tem arraia nem marimbondo: ele ensina só o vau. `data_registry` valida a soma de predadores
≤ `MAX_PREDATORS_PER_HUNT`. Os dois `HazardSpot` de sucuri do mapa são posições **possíveis**: com 1 sucuri
no contrato, um dos dois pontos fica vazio (e o jogador não sabe qual).

Nomes e descrições (PT-BR, texto final):

| # | Nome | Descrição |
|---|---|---|
| 1 | Retiro do corixo | "Uma vara pequena na roça de cá. O corixo ainda não precisa ser atravessado." |
| 2 | A roça do outro lado | "A vara passou para a roça de lá. Só o corixo separa você dela." |
| 3 | Vazante alagada | "A água subiu e o atoleiro tomou o caminho curto. Dois jacarés no corixo." |
| 4 | Duas margens | "Varas chegando pelas duas margens, quase sem pausa." |
| 5 | O dono do corixo | "O cachaço alfa comanda a vara. E o corixo tem dono." |

### 5.3 Desbloqueio do mapa (**decidido: só depois do 3º contrato de Mato Grosso**)
`Progression` só guarda contratos; disponibilidade vem do dado. Implementação na **F1**:
- `data/maps.json`, no Pantanal: `"requires": {"map": "mato_grosso", "contract_index": 2}`.
- `Profile.is_map_unlocked(map_id) -> bool` (dono: game-systems): sem `requires`, sempre true; com
  `requires`, exige `Progression.is_completed(map, contract_index)` — isto é, **ter ganhado** "O macho do
  milharal", não só tê-lo desbloqueado.
- `src/ui/map_select/map_select.gd`: mapa disponível mas trancado fica com o botão desabilitado e o texto
  **"Conclua 'O macho do milharal' no Mato Grosso"** (hoje o desabilitado diz "Em breve"; são dois casos
  diferentes agora).
- `Progression.from_dict` já descarta mapa desconhecido; o save antigo abre o Pantanal trancado, sem migração.
- Teste `unit`: mapa trancado não entra em `build_hunt_request`, e destranca ao marcar a vitória do contrato 3.

### 5.4 `data/equipment.json` — perneira de borracha (**decidido: entra na F2**)
Entrada nova no fim de `items`, com todos os campos do esquema de hoje (`kind: "passive"`, como o colete):
```json
{"id": "rubber_boots", "name": "Perneira de borracha", "short_name": "Perneira",
 "description": "Perneira grossa até o joelho. Na água rasa, metade do risco de ferrão de arraia.",
 "kind": "passive", "price": 1200, "currency": "money", "max_per_hunt": 1,
 "effect": {"sting_chance_mult": 0.5}}
```
Passivo e ocupa um espaço de mochila, como o colete. Efeito: o `HazardManager` multiplica
`stingray.chance_per_s` por `effect.sting_chance_mult` quando o item está no loadout (`hazards.json` guarda o
padrão `boots_chance_mult`/`boots_item_id` para o caso de o item faltar). É a resposta comprável ao único
perigo que não dá para ver chegando — e vale 1.200 e não mais porque quem não compra ainda tem o kit.

---

## 6. O mapa (F1)

`src/world/maps/pantanal/pantanal_map.tscn`, 256 m, −128…128. **Terreno chapado**: `height_amplitude_m` 3,0,
`terrain_seed` 7. O relevo do Pantanal não é morro: é cordilheira de mata sobre chão quase plano, e isso se lê
pela vegetação, não pela altura.

- `PlayerSpawn` (−70, 0, −60), olhando +Z (para a roça de cá).
- **Corixo** (`WaterBody`, `points` (−128,−20) → (−40,−10) → (10,20) → (60,55) → (128,80), **`radius_m` 5,0**,
  `depth_m` 1,6): corta o mapa de oeste a nordeste, **10 m de largura**.
  (Era 7,0 no primeiro rascunho. Medido na F1: a pinguela entregue tem 12 m de vão, então 14 m de canal
  deixaria a ponte sem alcançar as margens. A 10 m a ponte sobra 1 m em cada barranco, e a travessia a vau
  continua longa o bastante para o jacaré da F3 ter tempo de chegar.)
- **Baía grande** (−80, 40) raio 22, `depth_m` 1,2, aguapé na superfície. **Baía seca** (85, −60) raio 16,
  `depth_m` 1,4.
- **Ponte** (`footbridge`): a rota segura, lenta e exposta. O rascunho dizia (−20, −4), que está 5,15 m fora
  do eixo da água; a F1 centrou no ponto do eixo mais próximo, **(−22,65; 0,41), yaw 1,0304 rad**
  (perpendicular ao canal), com o **topo do deck exatamente no nível da borda** (`height_offset_m` −0,4).
- **Roças** (ambas `corn`; **decidido pelo dono:** milho nas duas, sem arte de lavoura nova): as coordenadas
  do rascunho estavam geometricamente erradas — (55, 5) cai no **mesmo lado** do corixo que a roça de cá, e
  (−55, −25) 60×50 era atravessada pela própria água. A F1 corrigiu para **roça de cá (−55, −42), 60×34** e
  **roça de lá (−20, 68), 50×40**, em margens opostas de verdade. É a decisão central do mapa: defender a de
  lá exige atravessar.
- **Retiro**: `farmhouse` (−95, −95), `barn` (−70, −100), `water_tank` (−105, −88), `feed_trough` (−80, −78),
  cerca e `gate`. Tudo prop que já existe: zero arte nova.
- `SpawnZones`: (0, 115), (115, 60), (−110, 95), (110, −110). `RetreatZones` nas cordilheiras.
- `MudZones`: polilinha pela margem interna do corixo e outra entre a baía grande e o corixo, raio 9.
- `HazardSpots`: 2 `anaconda` nas margens das baías; 3 `wasp_nest` nas cordilheiras.
- `PredatorSpawns`: 3 no corixo, 1 na baía seca.
- `base_flora`: grass_tuft 3000, shrub 200, caranda 70, cerrado_tree 50, ipe 10, termite_mound 20;
  `reed_clump` 400 só em `FloraZone` de margem.
- Estrada de terra do retiro até a ponte.

**Arte nova (art-director), mínima:**

| id | O que é | Tris máx |
|---|---|---|
| `caranda` (flora) | palmeira carandá 10 m, tronco r 0,22, leque 5 m | 600 |
| `reed_clump` (flora) | moita de piri/taboa 1,6 m de margem | 60 |
| `water_hyacinth` (flora) | aguapé: tapete chato sobre a água, 2×2 m | 20 |
| `footbridge` (prop) | pinguela de madeira 12 × 1,2 × 1,5 | 700 |
| `wasp_nest` (prop) | ninho de marimbondo pendurado, 0,5 m | 200 |
| `caiman_visual` (fauna) | jacaré 2,4 m; submerso (só olhos + marola), nadando, bocada | 1200 |
| `anaconda_visual` (fauna) | sucuri 4 m enrodilhada no piri; ataque e aperto | 1000 |
| `pantanal_env` | céu úmido, névoa alta, sol de fim de tarde, verde-azulado | — |

Som novo: `amb_pantanal_loop`, `caiman_hiss`, `water_splash`, `mud_step`, `wasp_swarm`, `sting_hit`,
`snake_hiss`.

**Fundo dos menus (decidido):** o Pantanal **reusa os fundos pintados do cerrado** (`assets/ui/*_cerrado.png`)
na F1. O dono pinta o PNG do Pantanal depois e manda; na hora que chegar, é só trocar o caminho — nada de
gerar imagem (R6). Portanto nenhuma fase depende desse PNG.

---

## 7. HUD e toque

- Faixa de status (ícones): **vau**, **atoleiro**, **sangrando**, **marimbondos**, **preso**. Reusa o padrão
  da faixa de 1.5.
- Aviso: `hazard_warning` → mensagem curta + som. Textos: **"Jacaré na água!"**, **"Atoleiro."**,
  **"Ferrão de arraia!"**, **"Marimbondos!"**, **"Sucuri!"** e, preso, **"Esfaqueie para se soltar!"**.
- Minimapa: a água de corixo e as faixas de lama aparecem (as cores já existem). Jacaré **não** aparece —
  exceto para o **drone batedor**, que passa a marcar predadores junto com os javalis. Sinergia de graça com
  um item que o jogador já compra.
- Toque: nenhum botão novo. Preso, o botão de tiro vira o golpe de faca com o rótulo do aviso.
  `python tests/web/mobile_probe.py` é obrigatório na F3.

---

## 8. Fases, entregas e validação

| Fase | Entrega | Versão | Agente |
|---|---|---|---|
| **F0** | Contrato: a seção 3.1 aplicada em `docs/arquitetura.md` e em `src/core/`; esqueleto de `data/hazards.json`; conferir R7 (lobby recusa protocolo diferente) | — | sessão principal |
| **F1** | **Pantanal jogável, sem perigos.** `WaterBody` em cápsula (4.1), cena do mapa, arte do bioma, 5 contratos, `available: true`, desbloqueio (5.3) | **0.9.12** | game-developer (mapa + água) + art-director (arte) + game-systems (dados) |
| **F2** | **Perigos sem IA.** Vau (4.2), atoleiro, arraia, marimbondos, `HazardManager`, faixa de status, minimapa, **perneira na loja** (5.4) | **0.9.13** | game-developer + game-systems |
| **F3** | **Jacaré.** `Predator`, presa (4.3), rede (R7), drone marcando predador | **0.9.14** | game-developer em **Opus** (IA e rede são caminho crítico) |
| **F4** | **Sucuri.** Reusa presa e predador | **0.9.15** | game-developer |
| **F5** | Fecho: **porco-monteiro** (tipo novo em `boars.json`, mais magro e rápido — o javali do Pantanal) e **fauna protegida com multa**. Sem onça | **1.0.0** | game-systems + game-developer |

**Uma fase por sessão** (seção 0). Cada sessão termina com a fase publicada e a seção 0 atualizada.

**Validação de cada fase** (da raiz, nesta ordem, só os passos afetados):
```bash
tools/godot.sh --headless --path . --import
tools/godot.sh --headless --path . res://tests/check_scripts.tscn
tools/godot.sh --headless --path . res://tests/unit_tests.tscn
tools/godot.sh --headless --fixed-fps 60 --path . res://tests/flow_test.tscn
tools/godot.sh --headless --fixed-fps 60 --path . res://tests/playthrough.tscn
```

**Testes novos (qa-tester):**
- `unit`: geometria da cápsula de água (distância, cavação, obstáculo só do núcleo); validação de
  `hazards.json` e do campo `hazards` dos contratos; faixas do vau; rolagem da arraia com semente fixa;
  máquina de estados do predador (submerso → perseguir → investir → presa → recuar) sem cena.
- `flow_test`: carregar o Pantanal, atravessar a ponte, entrar na água, ser preso, soltar-se com a faca.
- `playthrough`: ganhar o contrato 1 do Pantanal com bot, sem morrer de perigo.
- `net_test`: predador replicado no cliente; aliado recebe `EV_HUNTER_HELD`; cliente escapa via
  `C_GRAB_ESCAPE`.
- `shots`: screenshot do corixo com janela, para o dono aprovar o bioma antes da F2.

**Critérios de aceite da frente:**
1. Mato Grosso não muda em nada (mesmo layout, mesma água, mesmos números) — regressão medida no playthrough.
2. 30+ fps no corixo em celular intermediário; etapa de carga `props_water` ≤ 700 ms com
   `load_ab.py --throttle=4`.
3. Nenhum perigo mata de vida cheia (R8), e todos avisam antes de doer.
4. Atravessar o corixo a vau é mais rápido **e** mais perigoso que a ponte: as duas rotas têm uso.
5. Co-op: dois caçadores, um preso pelo jacaré, o outro mata o jacaré e solta — sem dessincronia.

---

## 9. Decisões do dono (2026-11-28, **fechadas**)

| # | Decisão | Onde entra |
|---|---|---|
| 1 | Pantanal abre **só depois de ganhar o 3º contrato** de Mato Grosso ("O macho do milharal") | 5.3, F1 |
| 2 | **Milho** nas duas roças. Arroz alagado não entra | 6, F1 |
| 3 | **Perneira de borracha entra na F2** | 5.4, F2 |
| 4 | **Onça-pintada fora desta frente.** Ela é destaque de um mapa futuro e **o caçador não a mata** — quando entrar, entra como presença, nunca como alvo. Nada de onça no Pantanal, nem em 1.0.0 | 2 (catálogo) |
| 5 | Menu do Pantanal **reusa o fundo do cerrado**; o dono pinta o PNG depois e manda | 6 |
| 6 | **Cada fase roda numa sessão separada do Claude** | 0 |

Consequência da nº 4 que vale registrar: a fauna protegida da F5 (capivara, tuiuiú, cervo) é bicho que o
jogador **pode** matar e levar multa por isso. A onça é diferente — ela não está nessa lista porque não é
alvo de jeito nenhum. Se um dia um mapa tiver onça, ela não terá `HitZone`.

---

## Apêndice — prompts de abertura de sessão (F2 a F5)

Cole o bloco da fase na **primeira mensagem** da sessão nova. Cada prompt é autossuficiente: a sessão não vai
ter a conversa anterior. A F1 e a F0 estão fora porque a sessão que escreveu este plano as abre.

### Prompt da F2 — perigos sem IA (jogo 0.9.13)
```text
Leia docs/plano_pantanal.md inteiro antes de qualquer coisa, e também CLAUDE.md. Rode a F2 e só a F2.

Entrega: vau (seção 4.2), atoleiro, ferrão de arraia, marimbondos, o HazardManager (seção 3), a perneira de
borracha na loja (seção 5.4), a faixa de status do HUD e a lama no minimapa (seção 7). Nada de jacaré, nada
de sucuri, nada de predador: a F2 não tem IA nenhuma e não toca na rede (restrição R1).

Duas coisas são suas, de sessão principal, porque src/core é do coordenador: acrescentar Ids.I_RUBBER_BOOTS
junto com o item em data/equipment.json (ver o achado da F0 na seção 3.1) e espelhar isso em
tests/lib/contract_sigs.gd. As marcações hazard_zone.gd e hazard_spot.gd e os nós MudZones/HazardSpots/
PredatorSpawns do mapa já vieram da F1: não os recrie, só leia.

Pré-requisito: a F0 e a F1 têm de estar marcadas como publicadas na seção 0 do plano. Se não estiverem, pare
e me diga.

Você coordena e não implementa: delegue a game-developer (vau, HazardManager, zonas, HUD) e a game-systems
(data/hazards.json, perneira em data/equipment.json, validação em data_registry), modelo sonnet, com tarefa
estreita e critérios de aceite. art-director faz som e partícula de respingo, lama e nuvem de marimbondo.

Respeite: os números todos vêm de data/hazards.json (nenhum no código); nenhum perigo mata de vida cheia
(R8); nenhuma ação de input nova (R5); project.godot é seu, não dos agentes.

Armadilha achada na F1, leia a seção 4.2 antes de implementar o vau: get_water_depth_at é consulta de
terreno em XZ e devolve 1,27 m SOBRE A PINGUELA. O vau tem de comparar o Y dos pés com a lâmina
(WaterBody.get_rim_at menos MapRoot.WATER_SURFACE_BELOW_RIM_M), senão andar na ponte dá sensação de vau e a
rota segura deixa de ser segura. Teste isso explicitamente. Outra pendência que a F1 deixou para você: o
visual do ninho de marimbondo (o asset existe, tem a origem na base e é feito para pendurar; instancie-o
pelo HazardSpot a ~3 m de altura usando PropSpawn.height_offset_m, com collision_size zero).

Valide com os comandos da seção 8 e rode python tests/web/mobile_probe.py (a faixa de status mexe na tela do
celular). Suba config/version para 0.9.13, publique main + gh-pages a partir de worktree limpo, e feche
atualizando a seção 0 do plano (fase publicada + resíduos).
```

### Prompt da F3 — jacaré (jogo 0.9.14)
```text
Leia docs/plano_pantanal.md inteiro antes de qualquer coisa, e também CLAUDE.md e as seções 8.6, 8.12 e 13.1
de docs/arquitetura.md. Rode a F3 e só a F3.

Entrega: o jacaré. Predator + predator_puppet (seção 3), o estado "preso" do caçador (seção 4.3), a réplica
na rede com PROTOCOL_VERSION 1 → 2 (R7), e o drone batedor marcando predador (seção 7). A sucuri é F4: não
faça.

Pré-requisito: F2 publicada na seção 0 do plano. Se não estiver, pare e me diga.

Esta fase é caminho crítico (IA + rede): delegue a game-developer em modelo OPUS, não sonnet. art-director faz
o visual do jacaré (assets/models/fauna/caiman_visual.tscn, seção 6) e os sons, em sonnet.

Respeite: sem corpo de física (R2), ≤ 4 predadores vivos (R3), o jacaré nunca passa de 2 m da água
(shore_margin_m), dano no caçador julgado na máquina da vítima (R1), teto de 65 de dano no encontro inteiro
(R8). Números só de data/hazards.json.

Valide com os comandos da seção 8, mais tests/net_test.tscn (predador replicado, aliado recebendo
EV_HUNTER_HELD, cliente escapando por C_GRAB_ESCAPE) e python tests/web/mobile_probe.py (preso, o botão de
tiro vira o golpe de faca). Suba config/version para 0.9.14, publique main + gh-pages a partir de worktree
limpo, e feche atualizando a seção 0 do plano.
```

### Prompt da F4 — sucuri (jogo 0.9.18)
```text
Leia docs/plano_pantanal.md inteiro antes de qualquer coisa, e também CLAUDE.md. Rode a F4 e só a F4.

Entrega: a sucuri. Ela reusa o Predator e o estado "preso" da F3 — se você estiver escrevendo lógica de presa
nova, parou: é sinal de que a F3 não generalizou e isso é bug da F3, não feature da F4. A sucuri é
single_use, fica parada no HazardSpot do piri, avisa com assobio a 6 m e arrasta devagar para a água
(seção 5.1).

Pré-requisito: F3 publicada na seção 0 do plano. Se não estiver, pare e me diga.

Você coordena e não implementa: delegue a game-developer (sonnet) e a art-director (visual
assets/models/fauna/anaconda_visual.tscn e o assobio).

Respeite as mesmas restrições da F3 (R1, R2, R3, R8) e os contratos 3 e 5 do Pantanal, que são os que têm
sucuri (seção 5.2).

Antes de publicar, veja o bicho renderizado: a F3 fechou sem nunca olhar o jacaré em jogo, porque o
tests/shots/map_shot.tscn monta só o MapRoot, sem HazardManager e sem predador. Estenda-o, ou faça um shot
da caçada, e olhe a sucuri na água de verdade.

Valide com os comandos da seção 8. Suba config/version para 0.9.18, publique main + gh-pages a partir de
worktree limpo, e feche atualizando a seção 0 do plano.
```

### Prompt da F5 — porco-monteiro e fauna protegida (jogo 1.0.0)
```text
Leia docs/plano_pantanal.md inteiro antes de qualquer coisa, e também CLAUDE.md. Rode a F5 e só a F5. Esta é
a última fase da frente do Pantanal e fecha a versão 1.0.0.

Entrega 1 — porco-monteiro: tipo novo em data/boars.json (id "monteiro"), o javali do Pantanal: mais magro e
mais rápido que o macho, presas longas, menos vida por quilo. Entra nos contratos do Pantanal substituindo
parte dos "boar" (seção 5.2). Confira as restrições de rede de tipos de javali (índice u8) antes.

Entrega 2 — fauna protegida: capivara, tuiuiú e cervo-do-pantanal passeando pelo mapa, sem combate. Atirar
em um sem ter sido atacado = multa em R$ descontada do prêmio da caçada, com mensagem "Multa: fauna
protegida". Números em data novo, nada no código.

NÃO faça onça-pintada. Decisão do dono (seção 9, nº 4): ela é de um mapa futuro e o caçador não a mata.

Pré-requisito: F4 publicada na seção 0 do plano. Se não estiver, pare e me diga.

Você coordena e não implementa: delegue a game-systems (boars.json, dados e multa, balanceamento) e a
game-developer (bichos passeando, julgamento do tiro), sonnet; art-director faz os três visuais e os sons.
Orçamento: os bichos passivos somam ao limite de draw calls da seção 13.1 — ≤ 6 vivos no mapa.

Valide com os comandos da seção 8 e rode tests/playthrough.tscn no Pantanal. Suba config/version para
1.0.0, publique main + gh-pages a partir de worktree limpo, e feche atualizando a seção 0 do plano dizendo
que a frente terminou.
```
