# Objetos 3D com Blender e Godot

Use este fluxo para criar, adaptar ou revisar objetos 3D, como naves, estações,
peças modulares, itens e elementos de cenário. A função do objeto e a câmera do
jogo orientam o nível de detalhe.

## Geometria do modelo

O mínimo de **22.000 triângulos** vale por modelo 3D de jogo criado ou
remodelado, no LOD 0 importado ou gerado no Godot. Use a geometria para
melhorar a silhueta, as curvas, os encaixes e o acabamento visível na câmera
do jogo. Evite subdivisões sem efeito visual e faces sobrepostas.

- Some uma vez as peças que formam o modelo, inclusive as móveis, na mesma
  configuração. Exclua colisores, malhas auxiliares, variantes inativas
  e outros níveis de detalhe.
- Avalie separadamente os modelos independentes. Por exemplo, ao medir um
  item em primeira pessoa, exclua as mãos e os braços do personagem.
  Duas instâncias de um modelo de 11.000 triângulos continuam abaixo do mínimo.
- Planeje os níveis de detalhe para distâncias maiores pelo custo observado.
  O mínimo se aplica ao LOD 0. Mantenha também o
  [critério de desempenho](validation-export.md#performance-observada).

## Antes de modelar

- Inspecione os assets e uma cena equivalente. Confirme versões do Blender e
  do Godot disponíveis, renderer, alvos de exportação, caminhos e convenções de
  importação do projeto.
- Use o briefing e as referências aprovadas. Identifique dimensões, silhueta,
  orientação, pivô e pontos de encaixe. Defina o que é decorativo, o que colide
  e o que precisa mover ou animar. Confira se o orçamento do projeto comporta
  o mínimo do LOD 0 e estime quantas instâncias aparecem juntas.
- Preserve a autoria do asset. Registre origem, licença e atribuição de
  texturas ou componentes de terceiros quando forem usados.

## Produção no Blender

- Modele na escala real do projeto com partes e materiais nomeados. Posicione
  a origem onde o objeto precisa girar, se apoiar ou encaixar. Nomeie os pontos
  de encaixe que gameplay ou animação vão consumir. Verifique dimensões, normais
  e transformações. Ao aplicar transformações, preserve pivôs e rigs existentes.
- Organize UVs e materiais para o uso do objeto. Para exportar em glTF, prefira
  materiais PBR compatíveis com o exportador e converta efeitos procedurais em
  texturas quando precisarem aparecer no Godot. Confira transparência, faces
  visíveis e resolução das texturas conforme a câmera e a plataforma.
- Mantenha o `.blend` editável com as dependências necessárias para reabrir e
  exportar. Quando usar `bpy` para gerar modelos procedurais, preserve o script
  e os parâmetros necessários para reproduzir o resultado.

## Exportação e integração no Godot

- Siga o formato adotado no projeto. Prefira `.glb` em novos fluxos glTF
  autocontidos. Quando usar `.gltf` com arquivos separados, entregue também
  buffers e texturas. Importe `.blend` diretamente quando o projeto adotar
  esse fluxo e tiver Blender configurado nas máquinas de importação.
- Confira frente, cima e dimensões na cena Godot após a conversão de eixos.
  Reuse a cena importada em uma `.tscn` quando precisar acrescentar lógica,
  colisões ou pontos de interação que devem persistir nas reimportações.
- Use colisão somente onde o objeto a exigir. Prefira primitivas e formas
  convexas simplificadas para objetos móveis. Para geometria estática que
  precisar de concavidades, avalie uma malha de colisão simplificada conforme
  o uso. Siga as convenções de camadas, máscaras e importação do projeto.
- Ajuste texturas, materiais e distâncias de transição entre níveis de detalhe
  em uma cena com iluminação e quantidade de instâncias representativas.

## Aceite da entrega

- Registre a [contagem de triângulos no Godot](validation-export.md#contagem-de-triângulos-no-godot)
  por modelo e confira a qualidade visual na distância de uso.
- Confirme que o asset importa e instancia em uma cena representativa. Verifique
  dimensões, orientação, pivô, encaixes e colisões exigidas pelo jogo.
- Confira materiais e texturas no renderer adotado, sob iluminação
  representativa. Valide a reimportação quando houver cena de integração.
  Use o [guia de QA e exportação](validation-export.md) para medições ou
  plataformas afetadas e registre se a checagem foi visual ou headless.
- Entregue os caminhos da fonte editável, do asset importável, das dependências
  e da cena de verificação quando aplicável. Informe as versões das ferramentas
  e as verificações realizadas. Quando o Blender estiver indisponível, valide
  os assets existentes que puder usar e registre a autoria ou exportação
  pendente. Identifique o que falta conferir no editor ou na plataforma alvo.

Referências oficiais [glTF no Blender](https://docs.blender.org/manual/en/latest/addons/import_export/scene_gltf2.html) · [Importação 3D no Godot](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html) · [Colisões 3D no Godot](https://docs.godotengine.org/en/stable/tutorials/physics/collision_shapes_3d.html).
