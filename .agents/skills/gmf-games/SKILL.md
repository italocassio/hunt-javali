---
name: gmf-games
description: "Planejar, projetar, implementar e validar jogos GMF 2D e 3D em Godot e gamificação de produtos. Usar em direção, produção, mecânicas, missões, progressão, UI de jogo, GDScript, IA de NPCs, ferramentas, objetos 3D no Blender para Godot, arte, áudio, narrativa, playtests, performance e exportação."
---

# GMF Jogos

Comece pelo pedido, pelo estado do jogo e pelo menor resultado verificável.
Use as regras e os assets existentes em ajustes locais. Em novas mecânicas ou
mudanças de experiência, defina comportamento e critérios antes da integração.
Comunique decisões em português do Brasil e respeite a voz e os idiomas do jogo
no conteúdo entregue.

## Modelos 3D de jogos

Cada modelo 3D novo ou remodelado deve ter **no mínimo 22.000 polígonos**
no nível de maior detalhe (LOD 0). Conte os triângulos da versão final no
Godot, inclusive em modelos procedurais. Aplique o
[critério de geometria](references/blender-godot-3d.md#geometria-do-modelo)
e registre a contagem por modelo na validação.

## Delegação automática

Ao aplicar a skill, o principal delega aos papéis pertinentes da [matriz do projeto](../../../AGENTS.md#matriz-por-skill).

Consulte a [matriz da equipe](references/equipe.md) e acione pelos nomes dos
agentes os papéis que correspondem ao pedido. Por exemplo, use
`gmf-games-design-mecanicas` para regras, `gmf-games-programacao-gameplay`
para implementação e `gmf-games-qa` para validação do executável quando essas
etapas fizerem parte do escopo.
Para criar, adaptar ou validar objetos 3D do jogo com Blender e Godot, acione
`gmf-games-arte-3d`.

Indique cena, build, plataforma e condição de reprodução. Para uma falha em vídeo,
envie o intervalo do evento. Para avaliar ritmo ou progressão, cubra o percurso completo. O principal aplica o
[aceite da entrega](../../../AGENTS.md#aceite-da-entrega) ao resultado integrado.

Para cada entrega, registre qual resultado foi conferido em cena, build ou
playtest. Separe a inspeção do artefato, a integração no Godot e a avaliação
da experiência quando essas etapas fizerem parte do escopo.

## Referências por tarefa

- Para conceito, regras, missões, dificuldade, UX de jogo, gamificação ou
  playtests, leia [design de jogos](references/design.md).
- Para cenas, scripts, gameplay, ferramentas, saves, integração de assets ou
  exportação em Godot, leia [desenvolvimento](references/development.md).
  A validação técnica inclui o padrão de 120 FPS sustentados conforme a referência.
- Para modelagem, materiais, exportação e integração de objetos 3D, leia
  [Blender e Godot](references/blender-godot-3d.md).
- Para direção, produção, narrativa, arte, áudio ou divisão do trabalho,
  use a [matriz da equipe](references/equipe.md) para definir insumos, entregas
  e responsabilidades. Escolha apenas os papéis necessários ao pedido.
- Para receitas, preços, lojas ou anúncios, leia
  [monetização](references/monetization.md) quando fizer parte do objetivo.

Verifique o resultado integrado na versão jogável quando a tarefa exigir.
Use multiplayer, animação e dublagem quando estiverem no escopo.

Em gamificação de produtos, as regras da experiência seguem esta skill e as
interfaces de produto seguem `gmf-interfaces`. Se o jogo tiver backend GMF,
use `gmf-architecture` para o contrato e `gmf-backend` para o servidor.
