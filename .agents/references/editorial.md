# Conteúdo editorial GMF

Usar ao criar ou revisar textos de páginas e interfaces, microcopy, imagens e
links em `gmf-interfaces`, `gmf-editorial`, `gmf-marketing` e `gmf-games`.
Adaptar a voz ao produto, ao público, ao idioma e ao momento da jornada;
naturalidade não exige informalidade. O objetivo é conteúdo útil e profissional,
não evasão de detecção de IA.

## Texto que ajuda a decidir e agir

- Dizer o que o produto permite fazer e por que isso importa, com fatos
  disponíveis. Trocar abstrações e superlativos por ações e detalhes verificáveis.
- Usar frases diretas, ritmo natural e vocabulário do público. Manter termos
  técnicos quando trazem precisão ao contexto técnico; explicar apenas o que
  o leitor precisa para compreender ou agir.
- Cortar clichês como “soluções inovadoras que transformam o futuro”, adjetivos
  sem evidência, repetição de títulos, numeração decorativa sem função
  estrutural (`01..06` em seções, `A/B` em grupos, `P1..P3` em cartões, `a..e`
  em campos), fórmulas mecânicas em três passos (“Primeiro... Depois... E...”)
  e frases que serviriam para qualquer marca. Não substituir esses trechos por
  novas promessas sem base no produto.
- Preferir rótulos com destino ou ação concreta. Um link “Ver projetos” dispensa
  a frase “Clique no link abaixo para acessar nossos projetos”. Dar instruções
  adicionais quando resolvem uma dúvida ou uma etapa real, sem burocratizar.
- Em erros, informar a ação afetada e a recuperação disponível. Só atribuir uma
  causa quando confirmada; não culpar o usuário nem prometer que seus dados
  foram preservados sem confirmação. Oferecer nova tentativa quando segura
  para a operação, sem orientar a repetição de uma ação de resultado incerto.
- Evitar metalinguagem sobre como o texto ou a arte foi criada quando isso não
  ajuda o usuário. Preservar identificação de conteúdo gerado e origem quando
  material à interpretação, à confiança ou à decisão; seguir também os critérios
  de transparência de IA das diretrizes de UX/UI.
- Preservar avisos necessários, limitações, condições de uso e status de
  desenvolvimento. Não inventar clientes, métricas, certificações, depoimentos,
  capacidades, garantias ou capturas reais de tela. Não fazer uma simulação
  parecer um produto em operação; identificar demonstrações quando necessário.

## Imagens, legendas e alternativas acessíveis

Decidir pela função da imagem no contexto, sem acrescentar uma legenda padrão
a toda arte. Legenda visível e texto alternativo têm funções diferentes:

- **Decorativa:** pode ficar sem legenda. Em HTML, usar `alt=""` para `<img>`
  decorativa; fundos decorativos não precisam de descrição. Não remover nomes
  acessíveis de controles nem ocultar informação relevante para simplificar.
- **Informativa:** escrever alt conciso com a informação relevante, sem prefixo
  automático “imagem de” ou “ilustração de” e sem repetir o texto adjacente.
  Quando o formato for relevante, mencioná-lo. Gráficos e diagramas complexos
  precisam também de descrição ou dados acessíveis suficientes para compreender
  seu conteúdo, além do alt curto.
- **Funcional:** se a imagem for o único conteúdo de um link ou botão, fornecer
  nome acessível que indique destino ou ação. Não deixar esse controle sem nome
  ao aplicar alt vazio a uma imagem.
- **Legenda:** manter quando acrescenta contexto, autoria/crédito obrigatório,
  fonte, data ou distinção necessária entre conceito e captura real. Remover
  “ilustração do projeto”, “representação do projeto” e variações que apenas
  repetem o título. Não remover informação material só para dar acabamento.

## Exemplos de revisão

Adaptar estes exemplos ao contexto; as capacidades citadas dependem de confirmação.

| Antes | Depois e condição |
| --- | --- |
| “Soluções inovadoras para potencializar sua gestão.” | “Acompanhe pedidos e prazos em um só lugar.” — somente se o produto permitir essas ações. |
| “Clique no link abaixo para conhecer nossos projetos.” + “Saiba mais” | Um único link “Ver projetos”, quando esse for o destino. |
| Legenda “Ilustração do projeto Atlas” abaixo de arte decorativa | Sem legenda; `<img alt="">` quando a arte não transmite informação necessária nem nomeia um controle. |
| Alt “Imagem do gráfico de pedidos” | “Pedidos aumentaram de 20 para 30 entre maio e junho.” — se esses forem os dados, com acesso aos demais dados relevantes. |
| “Ocorreu um erro. Tente novamente.” | “Não foi possível salvar as alterações. Tente salvar novamente.” — se essa foi a ação que falhou e a repetição for segura. |
| “Conheça nossa plataforma completa.” sobre um conceito ainda não implementado | “Plataforma em desenvolvimento”, com o escopo disponível descrito de forma concreta. |

Em navegação compacta, usar um rótulo curto e reconhecível quando o espaço
pedir. Manter o título completo no destino e incluir o rótulo visível no
nome acessível do controle. Por exemplo, **Aplicações** pode levar a
**Aplicações e domínios**. Conferir o resultado nos idiomas do produto,
com os rótulos mais longos e texto ampliado.

## Checklist editorial

Aplicar aos trechos alterados, sem transformar o checklist em conteúdo do produto:

- O leitor entende a oferta, a informação ou a próxima ação sem explicações óbvias?
- Os detalhes pertencem a este produto e têm suporte nos fatos disponíveis?
- O tom e o idioma combinam com o público e com o restante da jornada?
- Há clichês, adjetivos vazios, redundâncias ou instruções que podem ser cortados?
- Links e controles têm destino ou ação claros, inclusive no nome acessível?
- Cada imagem tem função definida, alt adequado e legenda apenas quando útil?
- Avisos, créditos, limitações, status e transparência necessários foram preservados?

Revisar o texto em seu layout e estado reais: quebras de linha, truncamento,
repetição entre título/legenda/alt e leitura por tecnologia assistiva podem
mudar o resultado. Relatar apenas verificações efetivamente executadas.
