# Validação, perfilamento e exportação

## Testes por risco e comportamento

Definir resultados esperados antes de testar: regras de pontuação, consumo de
recursos, transições, derrota/vitória, pausa e persistência conforme a mudança.
Reusar o runner adotado; não instalar um framework para apenas abrir uma cena.
Testes de lógica não substituem testes de gameplay com feedback, áudio e imagem.

Exemplos de comandos, executados na raiz de um jogo existente, com o binário
real do projeto no lugar de `godot`:

```bash
godot --version
godot --help
godot --headless --path . --editor --import
godot --headless --path . --quit-after 120
```

Conferir flags na ajuda da versão instalada e impor timeout externo à execução
em CI. A importação pode executar plugins e scripts de editor; revisar os
provenientes de terceiros antes de abrir/importar um projeto não confiável.
O último comando é apenas um smoke test com limite de iterações, não um teste
funcional nem uma medição de duração em segundos. Inspecionar logs e resultados
além do código de saída; executar o runner do projeto para asserções de regras.
Testes com geração aleatória devem registrar seed e cenário para reprodução.

Testar manualmente o percurso afetado: entrada e saída de cenas, reinício,
pausa/retomada, troca de dispositivos e recuperação. Para saves, usar cópias ou
perfil isolado; testes não podem destruir o progresso real. Registrar versão,
renderer, build, resolução, dispositivo e cobertura. Headless não verifica
aparência, acessibilidade, latência perceptiva de entrada nem áudio no alvo.

Fonte: [CLI oficial](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html).

## QA de entrada e telas adaptativas

Registrar commit/fingerprint e hashes dos artefatos exercitados; conferir que o
export distribuído contém a correção. Uma prévia anterior, ou fonte alterada
após o build, não aprova os bytes de uma release nova. Repetir os percursos
afetados após correções, preservando evidências e distinguindo os candidatos.

Montar uma matriz proporcional de modos manuais, tamanho/orientação, DPI/escala,
menus/HUD e gameplay. Conferir configuração, persistência, foco/voltar/fechar,
repetição rápida, entrada simultânea, soltura/cancelamento, desconexão e retorno.
Testar o modo touch também em desktop/Web quando isso for requisito, sem depender
só da detecção de celular. Verificar a área útil da cena com painéis abertos.

Distinguir pixels lógicos do Godot, CSS/viewport do navegador, backing do canvas
e pixels/densidade do Android. Captura redimensionada ou override de resolução
com letterbox não comprova o tamanho lógico nem a área de toque pretendidos.
Medir a área interativa e testar limites/vizinhos na escala efetiva.

Em testes por injeção, registrar o provedor e os eventos observados. Verificar
IDs ativos e alterados ao soltar um contato: uma API que libera todos os dedos
não comprova simultaneidade. Fixtures Godot, Gamepad API simulada, touchscreen
emulado, emulador executando APK e dispositivo físico têm coberturas diferentes.
Não declarar hardware, multitouch físico, áudio ou performance a partir de mocks,
headless ou screenshots; informar exatamente o que passou e o que não foi executado.

## Evidência de percurso e medição

Conferir a cadeia ação → estado → efeito: um tap não prova disparo; um destino
não prova movimento; clicar em transferir não prova entrega. Observar consumo,
recarga, posição, carga, resultado e saldo pertinentes, e recarregar/retomar
quando a persistência fizer parte do fluxo. Fixtures com posições controladas
validam regras; não comprovam que a UI permite completar a viagem.

Em runners quantitativos, verificar unidades, passo de tempo, duração efetiva e
assinatura dos parâmetros antes de interpretar números. Registrar seed e dados
de origem; separar estimativas analíticas de simulações executadas e marcar
cenários que atingiram o limite de tempo sem o evento esperado.

## Contagem de triângulos no Godot

Para cada modelo 3D novo ou remodelado, confira o
[escopo da contagem](blender-godot-3d.md#geometria-do-modelo) no LOD 0 final.
Registre o caminho do asset ou da cena, as malhas incluídas, o método e o
total por modelo. **O mínimo é de 22.000 triângulos.** Um modelo com
21.999 fica abaixo do limite.

Em superfícies de triângulos independentes, divida a quantidade de índices
por três. Para superfícies sem índices, divida a quantidade de vértices por
três. Para outras topologias, conte os triângulos após a triangulação.
Descarte triângulos degenerados. Repita a medição após mudanças na malha
ou na importação. A contagem pode rodar em modo headless. Confira também
o acabamento e o desempenho com renderização real.

## Exibição Web e modo app

Quando solicitado, colocar o controle de tela cheia no shell persistente,
incluindo saída no elemento que entra em fullscreen. Invocar a API no gesto do
usuário, detectar capacidades/política, tratar rejeição e usar o estado real do
browser para o rótulo. CSS ocupando a janela não comprova fullscreen DOM.

Testar entrada/saída, controle após boot, resize/orientação e retorno de foco.
Manter um único responsável pelo buffer do canvas; reservar a barra HTML e áreas
seguras antes de converter CSS×DPR. Diferenciar fullscreen, standalone e aba:
suporte parcial no iPad ou emulação de viewport não comprova Safari no iPhone.
Se necessário, oferecer instrução manual de Tela de Início e testar sua saída;
fixtures de API ausente/recusada devem ser identificadas. Não adicionar cache
service worker ou prometer migração de saves só para oferecer tela cheia.

## Performance observada

O padrão obrigatório na máquina de desenvolvimento é **no mínimo 120 FPS
sustentados em todos os cenários do jogo**, incluindo menus, transições e picos
de gameplay. Cada quadro deve respeitar o teto de **1.000/120 ms
(aproximadamente 8,33 ms)**. A média de FPS não comprova o mínimo exigido.

Definir com o designer metas adicionais por plataforma e cenário para memória,
carregamento e tamanho de download, preservando o mínimo de 120 FPS na máquina
de desenvolvimento. Registrar CPU, GPU, RAM, sistema, versão do engine,
renderer, resolução, qualidade, duração, cenário e build; comparar condições
iguais com renderização real. Conferir VSync e limitadores de FPS para que não
imponham um teto inferior a 120; registrar a configuração usada e eventuais
limitações do monitor, sem ocultar condições que impeçam a validação.

Usar profiler/monitores do engine e ferramentas do alvo para separar CPU, GPU,
física, scripts, draw calls e alocações. Registrar FPS mínimo, frame time máximo,
percentis e quedas abaixo de 120 FPS, além da média; em mobile, observar
aquecimento e uso sustentado quando relevante. Headless, taxa de física e
contadores de FPS suavizados não comprovam o desempenho de renderização por
quadro exigido.

Reproduzir o gargalo antes de otimizar. Reduzir trabalho por frame, cargas,
instâncias ou custos de assets conforme evidência; pooling, threads e shaders
não são soluções automáticas. Repetir o cenário após a mudança, sem reduzir
conteúdo/qualidade silenciosamente para produzir números melhores. Qualquer
queda abaixo de 120 FPS na máquina de desenvolvimento exige correção e nova
medição nas mesmas condições antes de declarar conformidade. Se faltar acesso
à execução com renderização ou houver um impedimento de hardware, registrar a
pendência e não declarar o requisito atendido.

## Export por plataforma

- Conferir presets e templates de export compatíveis com o engine, renderer,
  plugins e plataforma alvo. Confirmar os requisitos oficiais antes de propor
  suporte web, mobile, desktop ou console; não prometer export universal.
- Exportar para pasta de artefatos fora das fontes; manter chaves de assinatura,
  senhas e credenciais de lojas fora de presets versionados, logs e pacote.
- Quando templates, SDKs e preset já estiverem disponíveis, um exemplo é
  `godot --headless --path . --export-release "Nome do preset" /tmp/game-build/jogo`.
  Adaptar nome, extensão e caminho ao alvo, criando a pasta de saída antes.
- Executar o artefato exportado: conferir assets incluídos, fontes, saves,
  permissões, resolução, entrada, áudio e ciclo de vida. Para web, verificar
  também no navegador e hosting alvo os requisitos da configuração escolhida.
- SDKs de anúncios/compras, restauração de direitos, cancelamento, falhas e
  transações repetidas precisam de testes sandbox e no dispositivo quando
  usados. Não fazer cobranças reais nem publicação como efeito de testar.
- Listar licenças e créditos exigidos, incluindo engine e dependências; registrar
  limitações quando faltar ferramenta, dispositivo ou acesso à loja.

Fonte: [exportação oficial](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html).
