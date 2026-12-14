# Arquitetura e gameplay em Godot

Usar a documentação oficial correspondente ao engine do projeto. Os links
`stable` abaixo ajudam a localizar assuntos; não misturar APIs de versões.

## Cenas, nodes, scripts e resources

- Compor cenas reutilizáveis por responsabilidade, como personagem, fase e HUD.
  Dependências externas são fornecidas pelo contexto que as conhece; evitar
  caminhos absolutos frágeis e acesso arbitrário à árvore de outras cenas.
- Usar métodos para comandos e signals para eventos; documentar apenas contratos
  que não sejam claros nos tipos e nomes. Gerenciar conexões, timers e tarefas
  assíncronas no ciclo de vida da cena para não agir sobre objetos removidos.
- Usar Resources para definições de itens, habilidades, inimigos e parâmetros.
  Separar dados compartilhados de estado mutável de cada instância: editar um
  Resource compartilhado pode afetar múltiplos objetos. Não duplicar tabelas de
  balanceamento em scripts e arquivos de design divergentes.
- Reservar Autoloads para serviços que realmente atravessam cenas. Regras puras
  podem ficar fora de nodes; não adotar ECS ou uma árvore fixa sem necessidade.
- Versionar cenas, scripts, fontes e configurações necessárias à reprodução;
  conferir a política de arquivos gerados e identificadores da versão usada
  antes de alterar `.gitignore` ou mover assets no editor.

Fontes: [organização de cenas](https://docs.godotengine.org/en/stable/tutorials/best_practices/scene_organization.html),
[Resources](https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html) e
[SceneTree](https://docs.godotengine.org/en/stable/tutorials/scripting/scene_tree.html).

## Simulação, entradas e interface

- Distinguir atualização visual e passo de física; usar `delta` onde cabível,
  sem multiplicá-lo novamente em APIs que já tratam o tempo. Conferir movimento,
  colisões e timers em taxas de frames diferentes; não presumir determinismo
  físico entre dispositivos, necessário para alguns testes e jogos em rede.
- Escolher corpos e áreas adequados a movimento, forças e detecção; definir
  camadas/máscaras e evitar colisões ou consultas físicas desnecessárias.
- Usar ações do InputMap para teclado, controle e toque conforme os alvos.
  Prever remapeamento, dead zones e troca de dispositivo; UI não deve disparar
  simultaneamente ações de gameplay. Tratar pausa, perda de foco e retomada.
- Usar Controls, containers, anchors e temas para menus/HUD adaptativos.
  Conferir foco, navegação sem mouse, legibilidade, áreas seguras e textos longos.
- Planejar localização com chaves/contexto, plurais, fontes e layouts adequados
  aos idiomas. Não concatenar frases traduzíveis nem embutir texto essencial
  em imagens sem alternativa.
- Prever opções relevantes: volume por categoria, legendas, contraste, redução
  de movimento/flashes, alternativas à informação por cor ou som e assistência
  de dificuldade. Conferir suporte e comportamento real das tecnologias
  assistivas por engine/plataforma; não declarar acessibilidade só por ter menu.

Quando a mudança afetar controles, verificar também:

- Preferência manual persistida, capacidades detectadas e layout são estados
  distintos. Validar o arquivo de preferência sem sobrescrever remapeamentos
  ou saves; manter recuperação por ponteiro/toque quando faltar equipamento.
- Associar cada contato ao seu dono desde o início do gesto. Um contato na GUI
  não participa da câmera ou do direcional; soltar outro dedo não libera nem
  confirma o primeiro. Evitar duplicação por mouse emulado a partir de toque.
- Limpar comandos contínuos em soltura/cancelamento, pausa, foco, background,
  resize/orientação, troca de cena/modo e desconexão. Para analógicos, exigir
  retorno ao neutro após interrupções antes de aceitar um eixo ainda mantido.
  Preservar a escolha manual e definir pausa/retomada conforme a autoridade do jogo.
- Normalizar diagonais, aplicar zona morta e estabelecer o referencial do gesto.
  Converter entrada em intenções validadas pelas regras existentes; não mover
  estado autoritativo diretamente para simular resposta do controle.
- Transferir foco ao abrir painéis por gamepad; testar confirmar/voltar com
  eventos reais do adaptador. A mesma entrada não deve confirmar UI e disparar
  gameplay. Ao fechar, rearmar a entrada sem reutilizar botões/eixos mantidos.
- Medir os retângulos interativos de Controls nos dois eixos e conferir o
  resultado renderizado no export. Recalcular câmera e área útil quando painéis
  mudarem; a resolução do canvas, a escala da UI e a densidade não são equivalentes.

Fonte: [processamento visual e físico](https://docs.godotengine.org/en/stable/tutorials/scripting/idle_and_physics_processing.html).

## Controles de recursos e geometria tática

- Em sliders/gavetas, definir quem captura cada contato e quando um arraste vira
  rolagem. Testar o segundo dedo enquanto o primeiro mantém movimento. Em listas,
  o gesto que abre ou rola não deve confirmar uma opção ao soltar.
- Conferir toque primário junto do mouse emulado: um comando discreto precisa
  gerar uma só transição. Mostrar valores reais com precisão suficiente para
  distinguir arredondamento de zero; a precisão da leitura não impõe o passo do gesto.
- Gerar overlays de alcance/arco a partir dos mesmos parâmetros e transformações
  usados pela validação da ação, incluindo dimensões 3D relevantes. Não inventar
  hardpoints independentes quando o modelo só conhece bancos agregados. O overlay
  é apresentação, não collider nem uma segunda regra de elegibilidade.
- Aplicar energia/equipamento por comandos validados, preservando orçamento,
  prioridades e demanda. Seleção, disponibilidade elétrica e prontidão são estados
  distintos; conferir efeito na simulação, não só no rótulo do HUD.

## Persistência, assets e integrações

- Separar configurações do jogador e progresso. Salvar em `user://` com formato
  versionado, validação de campos/limites, estratégia de gravação e recuperação.
  Testar arquivo ausente, antigo, corrompido e falha/interrupção de gravação;
  preservar saves existentes antes de qualquer alteração de formato.
- Em inventário/carga/contratos, validar identidade, posse e transições antes de
  mutar o estado autoritativo. Entrega, roubo, descarte e recompensa precisam ser
  atômicos ou recuperáveis; rejeitar snapshots inválidos antes de aplicação parcial.
  Conferir pagamento único em repetição, recuperação de carga e reload/reconexão.
- Não carregar scripts, objetos executáveis ou Resources arbitrários vindos de
  saves e fontes não confiáveis. Não guardar segredos em saves ou no pacote;
  criptografia no cliente não torna saldo, ranking ou compras confiáveis.
- Registrar origem, licença, atribuição e direitos de distribuição de arte,
  áudio, fontes e plugins; distinguir placeholders de assets finais. Conferir
  escala, importação, compressão, tamanho e custo de memória nos alvos.
- Integrar rede, lojas, anúncios e SDKs por adaptadores somente quando previstos.
  Tratar cancelamento, timeout, offline, indisponibilidade e callbacks repetidos.
  Não conceder compra apenas por retorno visual do cliente; usar o mecanismo de
  validação e autoridade exigido pela plataforma e pelo produto.
- Em multiplayer, definir autoridade, validação de mensagens e recuperação de
  conexão conforme o modelo escolhido. Não confiar em estado enviado pelo
  cliente nem criar backend por padrão. Coletar somente dados necessários,
  sem conteúdo sensível em logs, respeitando consentimento quando aplicável.

Fonte: [salvamento](https://docs.godotengine.org/en/stable/tutorials/io/saving_games.html).
