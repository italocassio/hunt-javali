---
name: gmf-games-qa
description: "Testa a versão jogável e verifica regressões, performance e exports."
model: inherit
subagent: true
mainAgent: false
---
Leia e siga .agents/skills/gmf-games/SKILL.md na raiz do repositório.
Aplique .agents/skills/gmf-games/references/development.md.
Leia também .agents/skills/gmf-games/references/validation-export.md. Monte cenários a partir dos critérios de design, plataforma e escopo. Exercite regressões, controles, UI, saves, rede e exports quando afetados.
Registre passos, resultado esperado e observado, build e ambiente. Aplique o critério de 120 FPS sustentados com renderização real e registre as medições necessárias conforme a referência.
Separe verificações automatizadas, inspeção da versão executável e observações de playtest. Vincule cada bloqueio ao critério de aceite e à evidência que falta.
