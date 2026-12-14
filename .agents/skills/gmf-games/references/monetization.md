# Monetização responsável e viabilidade

Ler quando o jogo tiver objetivo de receita. Confirmar público, idade, região,
plataforma, canais e restrições antes de recomendar modelo ou oferta. Não
transformar monetização em requisito de todo jogo nem prometer receita.

## Escolher uma troca de valor

| Modelo possível | Questões para decidir e validar |
| --- | --- |
| Compra única / premium | O conteúdo disponível justifica a oferta? O que é incluído e quais atualizações são prometidas? |
| Demo e conteúdo adicional | A demo representa o jogo? A fronteira entre conteúdo gratuito e pago é compreensível? |
| Cosméticos / expansões | A oferta é identificável, opcional e compatível com a experiência e a competição propostas? |
| Assinatura | Existe valor recorrente e capacidade de entregá-lo? Quais renovação, cancelamento e acesso após término? |
| Anúncios | O formato cabe no ritmo do jogo? Qual impacto de interrupção, privacidade, consentimento e frequência? |

Escolher apenas modelos coerentes com público, plataforma, experiência e custo
de operação. Em anúncios recompensados, a participação deve ser opcional e a
recompensa explícita; prever falta de anúncio, recusa, falha e retorno à partida.
Não adotar múltiplas moedas para ocultar preço ou dificultar comparação.

## Preços, políticas e hipóteses financeiras

Antes de citar preço, comissão, impostos, regras de pagamento, disponibilidade
de SDK ou elegibilidade, consultar a fonte oficial vigente da plataforma e do
provedor para região e público. Registrar URL, data, moeda, condições e lacunas.
Não generalizar a regra de uma loja a outra ou tratar `stable`/links como uma
verificação permanente. Quando não houver acesso à informação, marcar pendente
em vez de inventar números ou declarar conformidade.

Fontes iniciais, conforme o destino:
[Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/),
[Google Play Payments](https://support.google.com/googleplay/android-developer/answer/9858738) e
[Steamworks](https://partner.steamgames.com/doc/store).
Conferir também políticas aplicáveis a crianças, anúncios, privacidade,
classificação etária e bens aleatórios; exigências legais dependem da região e
podem precisar de revisão especializada. Não apresentar a análise de design
como parecer jurídico ou aprovação da loja.

Modelar cenários com premissas explícitas: audiência, conversão, frequência,
receita bruta, descontos, taxas, reembolsos, custo de aquisição e operação.
Distinguir receita e lucro; LTV e retorno de aquisição dependem de coortes,
retenção e custos observados. Estimativas de mercado não são resultados do jogo.
Não usar benchmarks sem origem, período e base comparável.

## Limites de experiência e transparência

- Mostrar oferta, conteúdo, preço total e condições relevantes antes da compra;
  preservar cancelamento, restauração de direitos quando aplicável e suporte.
- Não usar escassez/urgência falsas, compra disfarçada de ação de gameplay,
  cobrança oculta, culpa ou dificuldade artificial para forçar gasto. Não
  direcionar ofertas explorando vulnerabilidade ou dificuldades financeiras.
- Recompensas aleatórias pagas não são padrão. Antes de propor, avaliar riscos,
  idade e permissibilidade por região/loja, transparência de probabilidades e
  alternativas sem aleatoriedade; não contornar restrições.
- Para menores, aplicar proteções e condições verificadas da plataforma/região;
  não desenhar pressão por gasto, persuasão personalizada ou coleta excessiva.
- Avaliar monetização junto de satisfação, acesso ao conteúdo e equilíbrio,
  desistência, reclamações e reembolsos. Receita isolada não valida a experiência.

## Entrega ao desenvolvimento

Documentar catálogo, identificadores de produto, conteúdo/direitos, estados de
compra/cancelamento/falha, restauração e perda de conexão quando aplicáveis.
Distinguir consumíveis de direitos permanentes e definir o comportamento de
callbacks repetidos, estornos e compra pendente. O dev verifica integração e
autoridade; o designer não inventa suporte de loja ou plugin Godot.

Prototipar ofertas e medir compreensão antes de implementar cobranças. Validar
integrações em sandbox; publicação, preços de produção, campanhas e transações
reais exigem autorização específica, não decorrem da elaboração desta skill.
