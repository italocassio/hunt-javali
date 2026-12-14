# Design de jogos, economia e gamificação

## Conceito e loops

Descrever a experiência pretendida com ações e decisões concretas: o jogador
faz o quê, percebe qual consequência e por que quer continuar? Definir pilares,
público, plataforma, contexto de uso e restrições; não escolher mecânicas só
porque aparecem em jogos populares. Aproveitar padrões existentes do produto.

Separar loop de momento a momento, loop da sessão e progressão de longo prazo
quando existirem. Para cada um, definir objetivos, obstáculos, escolhas,
feedback, recompensa e condição de saída. Desafios precisam de leitura clara e
possibilidade de aprendizagem; distinguir dificuldade intencional de confusão,
barreiras de controle e fricção criada para vender uma solução.

## Onboarding, progressão e acessibilidade

- Ensinar uma ação no contexto e permitir praticá-la com feedback compreensível.
  Evitar explicações longas antes da primeira decisão; oferecer ajuda posterior,
  repetição ou salto quando adequado sem ocultar regras necessárias.
- Definir curvas de desafio, critérios de desbloqueio, checkpoints e recuperação.
  Balancear para perfis e habilidades distintos; não inferir competência por
  tempo gasto ou gasto financeiro. Assistências não devem humilhar o jogador.
- Considerar controles alternativos, legibilidade, legendas, informação por
  canais complementares e redução de movimento/flashes. Decidir com o dev como
  oferecer essas opções na plataforma e testar seu uso, sem alegar conformidade
  universal com base em uma captura de tela.
- Em narrativa e UI, manter vocabulário, objetivos e consequências consistentes;
  localizar exemplos e referências culturais, além de traduzir palavras.

## Controles, HUD e área útil

- Definir ações e feedback por modo de entrada previsto. Quando houver escolha
  manual, mostrar o modo atual, preservá-lo entre sessões e permitir sair de um
  modo cujo equipamento esteja ausente. Detecção de plataforma é uma sugestão
  inicial; tamanho da tela e presença de toque não substituem a preferência.
- Para analógicos físicos ou virtuais, explicitar direção, intensidade, zona
  morta, referencial de câmera e efeito de soltar. Adaptar às regras existentes;
  não mudar aceleração, mira ou autoridade como efeito incidental do controle.
- Separar selecionar, confirmar, disparar e navegar. Planejar foco em menus e
  painéis para que confirmar uma opção não acione também uma ação de combate.
- Compactar a aparência sem estreitar a área de toque. Definir e medir largura,
  altura e espaçamento interativos na escala real do alvo; testar bordas e
  vizinhos, não apenas o centro. Não universalizar uma dimensão de um projeto.
- Reservar região útil para o jogo após cabeçalhos, rodapés, teclados e gavetas.
  Conferir nave/personagem, objetivo e câmera nos tamanhos extremos, inclusive
  abrir/fechar painéis, orientação e retorno de configurações. Layout contido
  na tela pode ainda esconder a cena ou reduzir demais a região rolável.
- Incluir nos playtests combinações relevantes de ações e interrupções:
  movimento com mira/câmera/ação, cancelar, perder foco, pausar, girar a tela e
  trocar modo/dispositivo. Definir o estado seguro de retorno e seus sinais.

## Interações móveis com estado real

- Manter uma saída visível fora da região rolável de configurações e painéis;
  restaurar menu/pausa e tratar alterações pendentes ou prévias temporárias.
  Back do sistema e Esc complementam a saída visual, conforme a plataforma.
- Usar ícones reconhecíveis, rótulos curtos e ajuda por toque quando economizarem
  espaço. A aparência compacta não reduz a área interativa. Conferir feedback
  e contexto com o painel aberto, inclusive quando o texto cresce ou a tela gira.
- Quando alcance/arco importarem, visualizar os limites reais da ação e explicar
  distância, direção, recarga e falta de recursos separadamente. O indicador
  acompanha a entidade e deixa o toque chegar aos controles previstos.
- Faders de recursos mostram pedido, entrega e orçamento. Distinguir selecionar
  um equipamento de desligá-lo; uma mudança visual deve produzir a consequência
  definida nas regras. Se houver movimento 3D, separar altitude e câmera sem
  exigir continuamente um dedo adicional para executar a ação central.

## Economia e balanceamento

Quando houver economia, manter tabela editável com moedas, fontes, sumidouros,
recompensas, custos, estoques, limites e frequência. Informar unidades e tempo
estimado para obter recursos; diferenciar saldo, ganho por sessão e ganho diário.
Documentar a fonte de verdade dos parâmetros e a versão usada nos testes.

Simular trajetórias representativas: iniciante, experiente, quem retorna após
uma pausa e pagante/não pagante se existir compra. Explicitar habilidades, taxas,
probabilidades e duração assumidas. Testar extremos, inflação, escassez,
arredondamento, exploração de recompensas e bloqueios de progressão. Resultados
simulados são estimativas condicionais; validar com partidas reais.

Recompensas devem comunicar conquista ou avanço e ter relação com o esforço e
a experiência. Não criar grind ou dificuldade artificial apenas para vender
alívio. Custos de recursos pagos precisam ser compreensíveis antes da escolha.

Em combate, separar dano por evento, cadência e dano sustentado; incluir carga,
energia, calor, número de armas, defesa, arco e tempo elegível ao medir duração.
Percentuais citados contra um alvo de referência não viram dano proporcional
universal. Comparar a revisão anterior e os extremos de progressão; uma batalha
mais longa pode ser apenas espera ou incapacidade de superar regeneração.

Quando houver carga/contratos, definir posse, identidade, entrega, roubo,
abandono e recompensa única, com consequências da principal e das secundárias
separadas. Explicar a perda antes de confirmar uma ação irreversível. Medir massa
em aceleração, frenagem e manobra; limitar velocidade é uma decisão do jogo,
não consequência automática da massa. Ejetar carga não cria impulso gratuito.

## Gamificação orientada ao objetivo

Em educação, hábitos ou produtos além do entretenimento, começar pelo resultado
que beneficia a pessoa e pela atividade que o produz. Definir como a mecânica
apoia competência, autonomia, feedback ou cooperação. Pontos e badges sem função
não substituem conteúdo, utilidade ou qualidade da atividade.

Evitar punição por pausa, perda coercitiva de streak, competição pública imposta
e incentivos que estimulem fraude ou substituam a aprendizagem por pontuação.
Permitir recusa e retorno sem constrangimento. Verificar se acessibilidade e
contextos diferentes tornam uma classificação injusta ou desnecessária.

## Métricas, experimentos e entrega

Escolher métricas pela hipótese: compreensão do objetivo, conclusão de desafios,
erros, abandono, satisfação ou aprendizagem quando aplicável. Retenção precisa
de coorte e janela definidas; duração maior não é prova de diversão ou benefício.
Definir eventos mínimos e denominadores sem coletar dados pessoais desnecessários.

Para experimentos, registrar hipótese, variante, público, duração, critério de
sucesso e métricas de proteção, como frustração, desistência e reembolsos quando
pertinentes. Definir tamanho amostral conforme a decisão; não generalizar poucos
playtests nem interpretar correlação como causalidade. Não submeter jogadores
a testes sem as condições de informação/consentimento aplicáveis.

Observar tarefas e partidas com pessoas representativas quando disponíveis,
sem induzir respostas. Registrar instruções, versão, achados, limitações e
prioridade das correções; repetir os cenários afetados após mudanças.

Entregar um documento de design proporcional: conceito, loops, estados,
regras, parâmetros, referências de assets, necessidades de áudio/UI, condições
de vitória/derrota e critérios de teste. Exemplo de contrato: “Ao concluir a
fase, conceder uma vez a recompensa configurada; reiniciar a tela não concede
novamente”. O dev define a implementação e apresenta restrições observadas.
