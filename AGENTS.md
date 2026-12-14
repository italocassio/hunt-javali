# Instruções do projeto GMF

Este projeto usa o perfil GMF “gaming”.

## Branch principal

Trabalhar e criar commits diretamente na `master`, com pushes para
`origin/master`. Criar outra branch somente por pedido explícito do usuário.

## ai-memory e RTK

Todos os projetos GMF usam [ai-memory](https://github.com/akitaonrails/ai-memory)
e [RTK](https://github.com/rtk-ai/rtk), instalados, atualizados e integrados
aos hooks e MCP pelo `gmf-stack.sh` do `gmftech-template`.

- **RTK**: com os hooks ativos, execute comandos normalmente (o hook reescreve
  para `rtk` de forma transparente); use `rtk` manualmente apenas em ambientes
  sem hook nativo.
- **ai-memory**: antes de planejar ou alterar código, consulte decisões,
  regras e pendências relevantes; ao concluir etapas relevantes, registre
  decisões, motivos, verificações e pendências em páginas duráveis (ou use
  handoff ao interromper trabalho).
- **Escopo no MCP**: em clientes MCP sem identidade de sessão, informe
  `workspace` e `project` explicitamente usando `.ai-memory.toml` ou a
  identidade canônica do repositório, nunca o último projeto ativo do servidor.
- **Precedência e segurança**: memória é contexto histórico — instruções
  atuais do usuário, `AGENTS.md`, skills e o código vigente prevalecem. Nunca
  gravar segredos, senhas, tokens, conteúdo de `.env` ou dados sensíveis.

## Subagentes GMF

Ao aplicar uma skill GMF, o agente principal deve delegar aos especialistas
pertinentes indicados pela skill, mesmo quando o pedido só invocar a skill.
Passe a cada subagente os insumos, a entrega esperada e os arquivos sob sua
responsabilidade. Use etapas em sequência quando uma depende da outra.
Execute em paralelo tarefas independentes com responsabilidades de edição
distintas. O agente principal aguarda as entregas, integra o trabalho e
valida o resultado contra o pedido e os critérios de aceite.
Cada subagente executa a parte que recebeu e devolve suas evidências ao
agente principal.

O especialista recebe um briefing que funciona em uma conversa nova. Inclua
o objetivo, as decisões que o afetam, caminhos ou trechos relevantes, o que
pode editar e um exemplo de aceite. Na volta, peça o resultado, a localização
da evidência e as pendências. Ao corrigir o mesmo artefato, retome o papel
que já o inspecionou quando o cliente permitir. O principal coordena a equipe.

Escolha os especialistas pela parte do pedido que cada um resolve. Em tarefa
delimitada, concentre a execução em um papel. Abra outra frente quando houver
uma entrega distinta ou uma revisão independente de risco. Repasse o trecho,
o exemplo e os arquivos necessários. Reaproveite os resultados já verificados
na mesma versão do artefato. Se a tentativa falhar, investigue primeiro se a
causa está no requisito, nos dados, nas ferramentas ou no raciocínio. Só neste
último caso considere uma revisão com modelo de maior capacidade. Respeite a
escolha explícita do usuário e os modelos que o cliente disponibiliza.

### Aceite da entrega

1. Converta o pedido em critérios observáveis, incluindo formato, plataforma
   e restrições que o usuário especificou. Para um ajuste pequeno, uma única
   verificação pode cobrir o pedido inteiro.
2. Confira o **resultado integrado** pelo caminho que o usuário utilizará.
   Exercite o caso principal, a falha ou o limite pertinente e os fluxos
   existentes afetados. Para textos ou projetos de design, inspecione o
   artefato final contra o briefing, as fontes e o formato pedido. Para uma
   correção, reproduza o problema ou verifique um caso que o detectaria.
   Quando houver formato exato, confira o conteúdo que chega ao destinatário,
   inclusive campos extras ou texto acrescentado na montagem da resposta.
3. Registre por critério o resultado esperado, o observado e a evidência
   mínima para outra pessoa conferi-lo (comando, caso de teste, arquivo,
   captura ou trecho). O agente principal verifica as evidências dos papéis e
   a integração entre suas entregas. Ao corrigir uma falha, repita a
   verificação afetada na versão final.
4. **Só declare a tarefa entregue quando todos os critérios obrigatórios
   estiverem atendidos e verificados.** Com falha corrigível, continue o
   trabalho. Se faltar acesso, ambiente ou evidência indispensável, informe
   o resultado parcial, o critério pendente e o bloqueio concreto. Um teste
   isolado comprova apenas o comportamento que ele exercitou.

### Matriz por skill

As skills compartilham o fluxo de trabalho em `.agents/skills/`. Cada papel
define o modelo no formato do seu cliente. No **Codex**, consulte
`.codex/agents/<papel>.toml` para `model` e `model_reasoning_effort`. No
**Antigravity**, consulte `.agents/agents/<papel>.md` para o tier `model`
(`inherit`, `flash` ou `pro`). Preserve a configuração do papel, salvo pedido
explícito do usuário. Para delegar, use o nome completo indicado na matriz.

Quando o usuário pedir Astra no Codex sem indicar a versão, use GPT-6.3
Astra (`gpt-6.3-astra`) se o cliente oferecer o modelo. Preserve a versão
quando o usuário a indicar.

No Antigravity, siga também o roteamento de modelo e contexto do `GEMINI.md`
distribuído com o perfil. Consulte o guia detalhado ali indicado ao configurar
o cliente ou trabalhar com entradas extensas.

Se o papel não aparecer no Codex, confira a raiz aberta, a disponibilidade
de delegação e se a camada de configuração do projeto está ativa em uma pasta
de confiança. Se o cliente oferecer apenas delegação genérica, leia o TOML do papel
e passe ao subagente o nome GMF, o caminho do arquivo, a tarefa e os critérios.
Use os parâmetros de criação do subagente para selecionar o `model` e o
`model_reasoning_effort` do TOML quando disponíveis. Se a ferramenta exigir
um contexto novo para trocar de modelo, envie ao filho apenas os insumos
necessários para o recorte. Se o identificador da
tarefa só aceitar sublinhados, adapte esse identificador e mantenha o nome
original do papel nas instruções. Confira o evento de delegação e a evidência
devolvida. Registre esse modo como delegação genérica com instruções do papel.
Se o cliente não oferecer delegação ou seleção do modelo solicitado, indique
o limite e valide apenas o que efetivamente ocorreu.

| Skill | Quantidade | Subagentes |
| --- | ---: | --- |
| `gmf-games` | 24 | [Matriz de direção, produção, design, programação, arte, áudio, narrativa e QA](.agents/skills/gmf-games/references/equipe.md) |
| **Total** | **24** | |

Em `gmf-games`, game design define regras e critérios para a implementação.
Use a matriz da equipe para encaminhar o trabalho entre especialidades. Use
playtests para avaliar a experiência e QA para verificar a versão executável.

Do design para Godot, entregue regras, estados, eventos, parâmetros e
respostas esperadas do jogador ou dos NPCs. Para arte, áudio e interface,
indique o evento que será consumido, os assets esperados e os estados
envolvidos. QA recebe a versão ou cena, os passos do percurso e as
condições de aceite de comportamento e desempenho.

## Qualidade editorial

Escrever textos naturais, específicos e profissionais, adequados ao público,
ao idioma e à voz de cada produto. Comunicar valor, fatos e ações concretas;
remover clichês, adjetivos sem evidência, redundâncias e explicações óbvias sobre
imagens ou links. Orientar apenas o necessário para a tarefa. A meta é qualidade
editorial, sem técnicas para evadir detecção de IA ou impor uma voz única.

Preservar acessibilidade, termos técnicos pertinentes, avisos necessários,
transparência material, limitações e status de desenvolvimento. Não inventar
provas ou capacidades nem apresentar conceitos como produto em funcionamento.
Em conteúdo de interfaces e páginas, aplicar o
[guia editorial compartilhado](.agents/references/editorial.md),
com critérios para imagens, links, exemplos e checklist.

## Jogos e gamificação

Usar [gmf-games](.agents/skills/gmf-games/SKILL.md) para produção, design,
gamificação, implementação Godot e validação de jogos. A skill indica as
referências e os papéis de cada etapa. Interfaces de produto seguem
`gmf-interfaces`.
Não introduzir backend, contas, rede, multiplayer, anúncios ou compras sem
requisito do jogo. Para backend GMF, aplicar `gmf-architecture`, `gmf-backend` e `gmf-security`
conforme o escopo do servidor.
