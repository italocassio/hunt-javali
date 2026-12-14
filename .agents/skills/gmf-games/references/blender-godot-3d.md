# Objetos 3D com Blender e Godot

Use este fluxo para criar, adaptar ou revisar objetos 3D, como naves, estações,
peças modulares, itens e elementos de cenário. A função do objeto e a câmera do
jogo orientam o nível de detalhe.

## Antes de modelar

- Inspecione os assets e uma cena equivalente. Confirme versões do Blender e
  do Godot disponíveis, renderer, alvos de exportação, caminhos e convenções de
  importação do projeto.
- Use o briefing e as referências aprovadas. Identifique dimensões, silhueta,
  orientação, pivô e pontos de encaixe. Defina o que é decorativo, o que colide
  e o que precisa mover ou animar. Use o orçamento técnico do projeto e a
  densidade de objetos na cena para decidir geometria e texturas.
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
- Decida LODs, tamanho de texturas e complexidade de materiais pelo custo
  observado e pela distância de uso. Avalie o objeto em quantidade e iluminação
  representativas quando desempenho estiver no escopo.

## Aceite da entrega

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
