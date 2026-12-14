# Equipe de jogos GMF

Selecione os papéis pelo que a tarefa precisa entregar. Os 24 papéis estão
disponíveis no Codex (`.codex/agents/<papel>.toml`, com modelo e esforço por
papel) e no Antigravity (`.agents/agents/<papel>.md`, com tier por papel).
O agente principal coordena as dependências, integra as entregas e verifica
o resultado.

| Área | Subagentes |
| --- | ---: |
| Direção e produção | 3 |
| Design | 4 |
| Programação | 6 |
| Arte | 6 |
| Áudio | 3 |
| Narrativa | 1 |
| Qualidade | 1 |
| **Total** | **24** |

## Direção e produção

| Papel | Subagente | Responsabilidade |
| --- | --- | --- |
| Diretor do jogo | `gmf-games-diretor` | Define a visão criativa e alinha as escolhas de experiência do jogo. |
| Produtor | `gmf-games-produtor` | Organiza escopo, prazo, orçamento, dependências e marcos de produção. |
| Game designer líder | `gmf-games-design-lider` | Coordena as decisões de game design e a validação da experiência. |

## Design

| Papel | Subagente | Responsabilidade |
| --- | --- | --- |
| Game designer de mecânicas | `gmf-games-design-mecanicas` | Define o loop, o combate e os sistemas de nave no contexto do jogo. |
| Level e mission designer | `gmf-games-design-missoes` | Planeja fases, objetivos, encontros, missões e campanha. |
| Designer de economia e balanceamento | `gmf-games-design-economia` | Dimensiona dificuldade, progressão, recursos e recompensas. |
| Designer de UI/UX | `gmf-games-design-ui-ux` | Define fluxos, telas, HUD, estados e briefing de interface do jogo. |

## Programação

| Papel | Subagente | Responsabilidade |
| --- | --- | --- |
| Programador líder | `gmf-games-programacao-lider` | Define a arquitetura do jogo e coordena interfaces técnicas e integração. |
| Programador de gameplay | `gmf-games-programacao-gameplay` | Implementa combate, controles, regras, física e estados de gameplay em Godot. |
| Programador de IA | `gmf-games-programacao-ia` | Implementa comportamento de naves inimigas e outros NPCs dentro do jogo. |
| Programador de engine e ferramentas | `gmf-games-programacao-engine` | Implementa ferramentas Godot, pipelines técnicos, saves e configuração de builds. |
| Programador de UI | `gmf-games-programacao-ui` | Implementa HUD, telas, menus e feedback interativo em Godot. |
| Programador de rede e multiplayer | `gmf-games-programacao-multiplayer` | Implementa o cliente multiplayer Godot quando a rede faz parte do projeto. |

## Arte

| Papel | Subagente | Responsabilidade |
| --- | --- | --- |
| Diretor de arte | `gmf-games-arte-direcao` | Define a identidade visual e os critérios de produção de arte do jogo. |
| Artista 3D | `gmf-games-arte-3d` | Modela naves, estações, cenários e objetos no Blender. Entrega a fonte editável e valida o asset importado no Godot. |
| Artista 2D e de conceito | `gmf-games-arte-2d` | Cria conceitos, vistas de referência, sprites e outros assets 2D do jogo. |
| Artista de UI | `gmf-games-arte-ui` | Cria os elementos visuais da interface, como ícones, painéis e indicadores. |
| Artista de VFX | `gmf-games-arte-vfx` | Cria efeitos visuais do jogo para armas fictícias, escudos, impactos e explosões. |
| Animador | `gmf-games-arte-animacao` | Produz ou revisa animações de objetos e personagens quando o jogo precisar. |

## Áudio

| Papel | Subagente | Responsabilidade |
| --- | --- | --- |
| Compositor | `gmf-games-audio-composicao` | Cria ou planeja a trilha musical e suas transições no jogo. |
| Designer de som | `gmf-games-audio-som` | Cria ou especifica efeitos sonoros, ambiências e feedback de interface. |
| Especialista em dublagem | `gmf-games-audio-dublagem` | Prepara e revisa falas dubladas quando houver voz no jogo. |

## Narrativa

| Papel | Subagente | Responsabilidade |
| --- | --- | --- |
| Roteirista | `gmf-games-narrativa` | Escreve missões, diálogos, personagens e lore do jogo. |

## Qualidade

| Papel | Subagente | Responsabilidade |
| --- | --- | --- |
| Testador de jogos | `gmf-games-qa` | Testa a versão jogável e verifica regressões, performance e exports. |

## Passagem entre papéis

- Direção define a visão e produção mantém escopo, marcos e dependências.
  Game design líder consolida regras e critérios. Programação líder define
  a integração técnica quando a mudança atravessa vários sistemas.
- Para um combate espacial, mecânicas define regras e parâmetros. Gameplay
  implementa o combate, IA implementa o comportamento inimigo, e VFX e som
  recebem os eventos. QA verifica a cena jogável com os critérios definidos.
- Em um HUD, design de UI/UX entrega o briefing e os estados. Arte de UI
  fornece os elementos visuais. Programação de UI conecta os dados e as
  interações. QA verifica também escalas, entradas e estados de falha.
- Para objetos 3D, arte recebe a referência visual e as dimensões, colisões
  e pontos de encaixe exigidos pelo gameplay. Entrega os arquivos, a cena ou
  o exemplo de integração e as evidências de importação conforme o
  [fluxo Blender e Godot](blender-godot-3d.md).
- Roteiro entrega falas e eventos a missões e áudio. Use animação, dublagem
  e multiplayer quando estiverem no escopo do jogo.
- Game design líder avalia a experiência com playtests. QA reproduz falhas
  do executável e registra regressões, desempenho e plataformas verificadas.
