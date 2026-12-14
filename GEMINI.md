# Instruções GMF para Google Antigravity e Gemini CLI

O Gemini CLI importa as regras compartilhadas abaixo. No Antigravity, use o
`AGENTS.md` do workspace e os `SKILL.md` do perfil instalado.

@./AGENTS.md

## Modelo e contexto

Respeite a escolha explícita do usuário. Para uma edição delimitada, extração
ou teste com resultado esperado, comece com Hydrogen em esforço baixo ou médio.
Para trabalho entre módulos, use Neon para planejar e revisar, com Hydrogen
na execução quando o Orchestrator estiver disponível. Considere Carbon para
decisões difíceis de reverter ou falhas de raciocínio reproduzíveis. Escolha
o menor esforço que preserve os critérios de aceite. Confira modelos e níveis
na sessão com `agy models` ou `/model`.

Delegue pelo nome registrado em `.agents/agents/` com `invoke_subagent`.
O papel usa `inherit`, `flash` ou `pro` e começa com contexto próprio. Envie a
decisão relevante, os caminhos, a tarefa e o critério de aceite. O especialista
executa seu recorte e devolve o resultado com evidência. Para uma correção,
retome o mesmo especialista quando possível. Se o cliente oferecer apenas
agentes internos, o principal pode executar o trabalho com o arquivo do papel
e informar qual requisito de delegação ou modelo segue pendente.

Use caminhos e intervalos para localizar evidência. Filtre tabelas e logs com
código e amplie o recorte quando a amostra perder detalhe necessário ao aceite.
Consulte o [guia de modelos, mídia e cache](.agents/references/gemini.md) ao
escolher um Orchestrator, compactar uma investigação longa ou configurar uma
integração com a Gemini API.

## Validação antes de concluir

Aplique o [aceite da entrega](AGENTS.md#aceite-da-entrega) ao artefato integrado.
No `agy`, acompanhe a invocação até o especialista devolver a evidência. O
envelope `SUCCESS` pode chegar enquanto o trabalho ainda está em andamento.
Confira o modelo efetivo somente se o cliente o expuser.

Entregue o formato pedido. Quando o consumidor exigir campos fixos, use
`--json-schema` se disponível e valide o `structured_output`. Se ele consumir
`response`, confira o texto completo, inclusive avisos intermediários. Corrija
falhas reproduzíveis e repita a verificação. Se faltar evidência indispensável,
informe o critério pendente e o bloqueio concreto.
