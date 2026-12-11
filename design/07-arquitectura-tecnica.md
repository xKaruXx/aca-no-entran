# 07 — Arquitectura Técnica (Godot 4.7.2 · Steam + Coop)

Este documento fija las decisiones técnicas (ADRs), estructura de carpetas, contratos de configuración sin hardcodeo y hoja de ruta de ingeniería para **¡Acá no entran!**.

---

## 1. Decisiones de Arquitectura (ADRs)

| ID | Decisión | Motivo Técnico y Comercial |
| :--- | :--- | :--- |
| **ADR-001** | **Godot 4.7.2-stable (Portable en `E:`) + Forward+ + Jolt Physics 3D + Recast NavigationServer3D** | Licencia MIT (0% royalties para Steam), física AAA (`Jolt Physics`) y navegación (`Recast`) integradas de fábrica, iluminación dinámica excelente para el apagón y exportación directa a Windows `.exe` / Steam Deck. |
| **ADR-002** | **GDScript con tipado estricto (SOLID / DRY / KISS)** | Iteración veloz entre escenas `.tscn` y lógica tipada (`:=` y tipos explícitos en parámetros/retornos). Menor fricción al integrar `GodotSteam` y señales nativas. |
| **ADR-003** | **3D Estilizado *"Maqueta de Juguete"* (Cámara Ortográfica Isométrica + Cutaway)** | Perspectiva estilo *"casita de muñecas"* (`pitch -35.264°`, `yaw 45°`), paredes frontales con *cutaway* por proximidad/piso, conos de linterna en tiempo real y UI de **Cuaderno de Máximo** dibujada a crayón 2D. |
| **ADR-004** | **Cero Hardcodeo + Fail Fast (`ConfigLoader`)** | Todos los parámetros de ventana, cámara, puertos de red, timings, dificultades, economía y recompensas de EXP viven en `game/config/*.json` + overrides por variables de entorno (`OS.get_environment`) y `user://settings.cfg`. Si falta una clave obligatoria, el arranque falla rápido con error explícito. |
| **ADR-005** | **Multijugador Modular: Local + LAN (`ENetMultiplayerPeer`) + Steam (`GodotSteam`)** | La capa `NetworkManager` abstrae el transporte detrás de una interfaz común: `LocalCoop` (teclado + joysticks en misma PC), `ENet` para Red Local (LAN), y `SteamMultiplayerPeer` (`GodotSteam`) para Lobbies P2P Online, **Steam Remote Play Together**, Logros y Steam Cloud. |
| **ADR-006** | **Pipeline de Arte Híbrido (Sculta `.glb` + Low-Poly Estilizado + Crayón 2D)** | Arquitectura, muebles y props caseros en `.glb` (prototipables al instante con **Sculta**); personajes low-poly estilizados con materiales PBR suaves; bocetos, íconos y onomatopeyas en 2D hecho a mano. |
| **ADR-007** | **Internacionalización (i18n) y Transcreación para Steam (`es`, `en`, `pt_BR`, `ko`, `zh_CN`, `ja`)** | Cero textos visibles hardcodeados en `.gd`, `.tscn` o `balance_config.json`: toda UI, diálogos y onomatopeyas usan claves semánticas (`tr("KEY")`) cargadas desde `game/localization/translations.csv`. Fuente latina estilizada + fallbacks **Noto Sans CJK (KR/SC/JP, OFL)** en `FontFile.fallbacks` para evitar `□□□`, contenedores UI flexibles (+30% de expansión) y prioridad automática `ACA_NO_ENTRAN_LOCALE` → `user://settings.cfg` → Steam/OS → `en`. *(Nota: los garabatos de crayón de Conexión de Gemelos son naturalmente libres de idioma.)* |

---

## 2. Estructura de Carpetas del Proyecto

```text
E:\Repositorios\aca-no-entran\
├── design\                         # Biblia de Diseño (01 a 07)
├── game\                           # Proyecto Godot 4.7.2
│   ├── project.godot               # Configuración raíz, Input Map, Jolt Physics y Autoloads
│   ├── addons\
│   │   └── godot_ai\               # Bridge MCP para editar escenas/nodos en vivo con Antigravity
│   ├── config\                     # JSON externos (Cero Hardcodeo)
│   │   ├── game_config.json        # Ventana, cámara isométrica, red/puertos, i18n y timings
│   │   └── balance_config.json     # Dificultades (label_key), progresión (Hard Cap 10), EXP y combos
│   ├── localization\
│   │   └── translations.csv        # Tabla i18n oficial: es, en, pt_BR, ko, zh_CN, ja
│   ├── scenes\
│   │   └── main.tscn               # Escena raíz inicial
│   ├── scripts\
│   │   ├── core\                   # ConfigLoader, futuro EventBus, GameState, ProgressionManager
│   │   ├── characters\             # BaseCharacter + Máximo, Constantino y Tiimo (control + IA Vínculo)
│   │   ├── traps\                  # TrapBase + catálogo data-driven Tier 1/2/3 y combos
│   │   ├── enemies\                # ThiefBase + 6 arquetipos + navegación y Moral
│   │   ├── network\                # InputRouter + NetworkManager (Local / LAN ENet / Steam)
│   │   └── ui\                     # HUD de Coraje/Botín/Racha, Cuaderno de Máximo, Limpieza Exprés
│   └── assets\
│       ├── models\                 # .glb (muebles, props, personajes, trampas)
│       ├── textures\               # Paletas, crayón/papel para Cuaderno, onomatopeyas
│       └── audio\                  # SFX cómicos, pasos, ladridos, música dinámica de tensión
└── README.md
```

---

## 3. Contratos de Configuración y Autoloads

### Autoloads Activos en Base
- **`ConfigLoader` (`res://scripts/core/config_loader.gd`):**
  - Carga y valida en `_ready()` `res://config/game_config.json` y `res://config/balance_config.json`.
  - Aplica override de variable de entorno definida en `network.lan_port_env_var` (`ACA_NO_ENTRAN_LAN_PORT`).
  - **Fail Fast:** Si falta un archivo, falla el parseo JSON o falta una sección clave, registra `push_error(...)` y marca `is_valid = false` para detener cualquier sistema dependiente sin valores silenciosos por defecto.
- **`LocalizationManager` (`res://scripts/core/localization_manager.gd`):**
  - Valida y carga `res://localization/translations.csv` contra `supported_locales` en `ConfigLoader` (`es`, `en`, `pt_BR`, `ko`, `zh_CN`, `ja`), registra cada idioma en `TranslationServer` y resuelve el idioma activo (`ACA_NO_ENTRAN_LOCALE` → `user://settings.cfg` → `OS.get_locale()` → `en`).

### Autoloads Planificados para Gameplay (Hitos 2.1–2.5)
- **`EventBus`:** Señales desacopladas (`trap_triggered`, `thief_moral_depleted`, `twin_captured`, `tiimo_bond_changed`, `exp_awarded`, `blackout_event_started`).
- **`GameState`:** Flujo de acto (`PREP` → `SIEGE` → `INTERMISSION` → `EXPRESS_CLEANUP` → `RESULTS`), Pausa Táctica (`1P`) y estado del botín.
- **`ProgressionManager`:** Conversión Puntaje → EXP, multiplicador de racha (`x1.0` a `x3.0`), control estricto del **Hard Cap de 10 puntos** y bloqueo mutuo en Tier 3.
- **`InputRouter`:** Asigna dispositivos por slot (`Player 1` = Máximo o activo `1P`, `Player 2` = Constantino, `Player 3` opcional = Tiimo) con soporte simultáneo Teclado + Gamepads.
- **`NetworkManager`:** Transporte unificado para **Local**, **LAN (`ENet`)** y **Online (`GodotSteam` P2P)** con replicación autoritativa en el Host.

---

## 4. Hitos de Desarrollo — Fase 2 (Camino al Vertical Slice del Acto 1)

| Hito | Alcance Entregable | Criterio de Verificación |
| :---: | :--- | :--- |
| **2.0 (Completa)** | Godot 4.7.2 portable + `godot-ai` + Arquitectura + Proyecto base + JSON configs + `ConfigLoader` | `Godot --headless --quit` arranca con 0 errores y valida configs. |
| **2.1 (Completa)** | Maqueta 3D isométrica del Acto 1 (Living/Comedor), iluminación de apagón + movimiento directo WASD/Joystick de Máximo y Constantino | Ambos gemelos caminan, se agachan, cambian con `Tab` y alumbran con linterna en 1P/2P Local. |
| **2.2 (Completa)** | IA básica de *Chorro Novato* + 3 trampas Tier 1 (*Bolitas*, *Silla*, *Detergente*) + cono de visión + captura/rescate | Oleada completa jugable de principio a fin con Moral = 0 y huida cómica. |
| **2.2.5 (Completa)** | Pulido de jugabilidad, entorno interactivo y **Tutorial Guiado Obligatorio** (`TutorialDirector` + `act1_tutorial.json` + faro 3D + `TutorialPanel`): IA compañero en `1P` (`Seguime`/`Quedate`), Cámara Lenta Táctica (`Espacio`), `60s` prep, sillas físicas para trabar `FrontDoor`, pasador de ventanal, muebles revisables, escondites (`BigSofa`/`DiningTable`), radio a pilas cebo y maceta | Jugador completa los 8 pasos obligatorios antes de poder lanzar el asedio, interactúa con `[E]`, bloquea la puerta con silla física y controla cómodamente ambos gemelos en `1P`. |
| **2.3 (Completa)** | **Tiimo** (Vínculo 0→1 con pantufla/galletitas + `[V]`), habilidades de gemelos (`Q`/`R`: *Cuaderno*, *Retrato*, *Pedo de Nervios*, *Chamuyo*, *Burla*, *Pedo a Voluntad*) + **Apagón real, pila de linterna, adaptación visual, miedo con alucinaciones sombrías e inventario 2 bolsillos + mochila** | Todas las mecánicas distintivas del Acto 1, atmósfera de apagón y progresión EXP funcionando con 0 errores. |
| **2.4 (Completa)** | HUD **Cuaderno de Máximo** (`NotebookTheme`, progresión hard cap 10 pts, 3 atributos Nv. 5 y 2 ramas con exclusión mutua Tier 3, racha x1.0–x3.0), Menú Principal (`1P` / `2P Local` / dificultad / 6 idiomas / tutorial ON-OFF), **Limpieza Exprés** (15s + luz restaurada + Rank `S/A/B/C`) y soporte LAN (`ENet` host/join) | Partida completa del Acto 1 (`Preparación -> Asedio -> Limpieza Exprés -> Victoria/Resultados`), menú en vivo, LAN host/offline y gasto real de puntos en Cuaderno verificados con 0 errores y 0 warnings. |
| **2.5** | Pulido del **Vertical Slice del Acto 1** + integración inicial de `GodotSteam` (AppID de prueba 480 / Steam Input / Remote Play) | Build exportable `.exe` listo para playtesting interno en Steam. |
