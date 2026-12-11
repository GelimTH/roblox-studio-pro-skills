# Roblox Studio Pro Skills Pack (Anti-Generic Stylized Game Dev)

Pacote com **4 skills especializadas e calibradas** para **Claude Code** e **Antigravity** elevarem a qualidade de qualquer projeto no **Roblox Studio** — eliminando o visual genérico de plástico padrão, animações travadas, armas bugadas e modelos 3D com anatomia quebrada.

Funciona para **qualquer gênero ou tema** (RPG de Ação, Anime, Aventura, Pirata, Sci-Fi, Cozy/Simulator, Terror/Sobrevivência). Os exemplos incluídos no pacote são apenas *Golden Masters* calibrados para servir de referência técnica à IA.

---

## As 4 Skills do Pacote

| Skill | O que resolve no Roblox Studio |
| :--- | :--- |
| **`roblox-stylized-pbr-art`** | Direção de arte, 7 presets de iluminação multi-gênero (`Twilight`, `Daylight`, `GoldenHour`, `NightArena`, `CozyPastel`, `CyberNeonNoir`, `HauntedFog`), harmonia quente/frio e geração de texturas PBR seamless 4-mapas (`forge_dauntless_pbr.py`). |
| **`roblox-weapons-and-items`** | Contrato padronizado de armas/ferramentas sem bugs de `Tool` (`Handle` invisível + `RigidConstraint` + `Grip`/`OffhandGrip`/`SheathGrip`/`Trail`/`Hitbox`), detecção híbrida `Spherecast` + `OverlapParams` e objetos interativos de mundo (minérios, cristais, baús, terminais). |
| **`roblox-combat-animation`** | Posturas de combate (*Combat Stance*), `IKControl` para duas mãos, respiração e balanço com mola-amortecedor (*Weapon Sway* & *Follow-Through*), ataques em 5 fases (Leve/Médio/Pesado/Colossal), APIs modernas (`AnimationConstraint` + `Animation Graphs`) e animação de criaturas/chefes skinados via `Bone.Transform`. |
| **`roblox-stylized-modeling`** | Modelagem 3D estilizada sem anomalias: geração com **Hunyuan3D 2.1**, portão automático de QA anatômico no Blender (`<= 20k` triângulos, simetria, folha 6 vistas), **auto-rigging portátil** (`autorig_quadruped.py` com suavização por ângulo `42°` e pesos Laplacian), fallback procedural por spec e arquitetura modular `ProceduralModel`. |

---

## Instalação Rápida (1 Comando)

### Opção 1 — Via Git (Recomendado)
**Windows (PowerShell):**
```powershell
git clone https://github.com/GelimTH/roblox-studio-pro-skills.git
cd roblox-studio-pro-skills
.\install.ps1            # instala para Claude Code E Antigravity
# ou: .\install.ps1 -Target claude
# ou: .\install.ps1 -Target antigravity
```

**macOS / Linux (Bash):**
```bash
git clone https://github.com/GelimTH/roblox-studio-pro-skills.git
cd roblox-studio-pro-skills
chmod +x install.sh
./install.sh             # instala para Claude Code E Antigravity
# ou: ./install.sh claude
# ou: ./install.sh antigravity
```

### Opção 2 — Download Direto (.zip sem Git)
1. Baixe o pacote pronto na aba **[Releases (v1.0.0)](https://github.com/GelimTH/roblox-studio-pro-skills/releases/latest)** (ou clique em **Code → Download ZIP**).
2. Extraia a pasta e rode `.\install.ps1` (Windows) ou `./install.sh` (macOS/Linux).

### Instalação Manual (Copiar e Colar)
Se preferir copiar manualmente as 4 pastas dentro de `skills/`:
- **Claude Code (Global):** copie as 4 pastas para `~/.claude/skills/` (ou para `.claude/skills/` dentro de um projeto específico).
- **Antigravity (Global):** copie as 4 pastas para `~/.gemini/config/skills/` (ou para `.agents/skills/` dentro de um projeto específico).

Após copiar, reinicie/abra uma nova sessão do Claude Code ou Antigravity — as 4 skills passam a ser reconhecidas automaticamente.

---

## Pré-requisitos Opcionais (para os scripts externos)

As skills funcionam imediatamente para scripts Luau, iluminação, animação e ferramentas nativas do Roblox Studio (via **Roblox Studio MCP**). Para usar também os scripts opcionais de textura PBR e modelagem 3D externa:

1. **Python / `uv`** (recomendado — baixa dependências automaticamente sem configurar venv):
   - Instale [`uv`](https://docs.astral.sh/uv/getting-started/installation/) (`winget install astral-sh.uv` no Windows).
   - **Forja de Texturas PBR Seamless:**
     ```bash
     uv run --with pillow --with numpy python skills/roblox-stylized-pbr-art/scripts/forge_dauntless_pbr.py <albedo.png> <out_dir> <nome> <grass|wood|leather|metal|rock|fabric|ceramic|scifi_panel>
     ```
2. **Blender 4.x ou 5.x** (gratuito, para decimação `<20k` tris, QA anatômico 6 vistas e auto-rigging de criaturas):
   - Baixe em [blender.org](https://www.blender.org/download/).
3. **Conta gratuita Hugging Face** (somente para gerar criaturas 3D via Tencent Hunyuan3D 2.1):
   - Rode uma vez no terminal: `uvx hf auth login` (cole um token tipo **Read**).

---

## Como usar com a IA no seu projeto

Exemplos de prompts que ativam as skills automaticamente:
- *"Configura a iluminação e cria 4 materiais estilizados PBR para um mapa cyberpunk/medieval/cozy no Roblox Studio."*
- *"Cria uma espada pesada / katana / rifle com postura de combate, empunhadura correta, trail e hitstop sem usar Tool legado."*
- *"Gera uma criatura/chefe 3D a partir deste concept, valida a anatomia, faz o auto-rig no Blender e cria a IA + animações por Bone.Transform no Roblox Studio."*
