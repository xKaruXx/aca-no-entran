# ¡Acá no entran!

> **Tower Defense Táctico en Tiempo Real** · **Inspirado en *Mi Pobre Angelito* + *Commandos*** · **Movimiento Directo (WASD / Joysticks) · 1 Jugador y Coop Local / LAN / Online**

**¡Acá no entran!** es un juego humorístico ATP de táctica y defensa del hogar en **vista isométrica ("casita de muñecas")**. Es la **primera vez en años que Papá y Mamá salen solos a una cita entre los dos**, dejando a los gemelos de 9 años **Máximo** y **Constantino** a cargo de la casa. Apenas arrancan el auto, un **apagón general** deja al barrio sin luz, sin Wi-Fi, sin señal celular y sin teléfono fijo. Cuando una banda de ladrones decide aprovechar la oscuridad para desvalijar la casa, los chicos tendrán que defenderla con ingenio infantil, trampas caseras y la ayuda de **Tiimo** —el caniche/bichón frisé celoso que al principio solo busca a los padres, pero termina convirtiéndose en el **tercer personaje jugable** y en el mejor amigo de los gemelos.

---

## Pilares del Proyecto

1. **Mentalidad de 9 años:** No son ingenieros ni comandos militares. Arrancan sabiendo hacer travesuras simples y **aprenden recetas nuevas durante la noche** (dibujos de Máximo, manuales de papá, dibujitos animados y prueba y error con fallos cómicos).
2. **Trío táctico asimétrico (*Commandos*):** Máximo (analítico, dibujante, propenso al hiperfoco), Constantino (humorista, chamuyero/manipulador, pura acción) y **Tiimo** (el perro que desbloquea control directo al ganar su amistad) se necesitan mutuamente para sostener la casa.
3. **El Apagón como mecánica viva:** La oscuridad es escondite, pero también dispara la barra de **Susto / Coraje** si un gemelo se queda solo sin luz.
4. **Arco emocional con Tiimo:** Arranca celoso porque los chicos lo desplazaron y extraña a Papá y Mamá; a lo largo de la noche va ganando confianza hasta volverse un compañero leal e inseparable.
5. **Humor slapstick ATP (100% cotidiano):** Cero violencia cruda y cero elementos religiosos o festivos. Resbalones en detergente, harina, baldes, redes de arco de fútbol, globos de agua y autos a control remoto.
6. **Progresión con decisiones reales (EXP y Árboles Limitados):** Cada trampa y jugada exitosa suma puntos de experiencia para subir atributos y habilidades, pero con un **tope estricto de puntos** que impide destrabar todo el árbol en una partida.

---

## Biblia de Diseño (Fase 1)

| Documento | Contenido |
| :--- | :--- |
| [01 — Historia y Mundo](design/01-historia-y-mundo.md) | Premisa (cita de Papá y Mamá), reglas de tono cotidiano, arco de la noche (Prólogo + 6 Actos + Epílogo con Tiimo), apagón y aprendizaje de 9 años. |
| [02 — Personajes y Enemigos](design/02-personajes-y-enemigos.md) | Fichas de **Máximo**, **Constantino**, **Tiimo** (3er personaje jugable y escala de Vínculo 0→3), acciones en dúo/trío y **6 arquetipos de ladrones**. |
| [03 — Modalidades y Mecánicas](design/03-modalidades-y-mecanicas.md) | Core loop, cámara isométrica, botín + rescate, modos 1P / 2P Coop / Noche Interminable, integración de puntaje/EXP y matriz de 4 dificultades. |
| [04 — Niveles y Trampas](design/04-niveles-y-trampas.md) | Progresión de los 6 actos (la casa abriéndose) y catálogo completo de trampas caseras por tiers y combos. |
| [05 — Progresión, EXP y Árboles de Habilidades](design/05-progresion-y-habilidades.md) | Sistema de puntaje a EXP, atributos por personaje y árboles de habilidades con presupuesto limitado y ramas excluyentes. |
| [06 — Economía, Eventos del Apagón, Controles y UX](design/06-economia-eventos-y-ux.md) | Economía híbrida de recursos, eventos sorpresa del apagón, onomatopeyas, *Limpieza Exprés*, calificación final, controles WASD/Joystick (Local/LAN/Online) y tutorial del Acto 1. |
| [07 — Arquitectura Técnica (Godot 4)](design/07-arquitectura-tecnica.md) | Stack Godot 4.7.2 (Steam + Jolt + Recast), ADRs, cero hardcodeo (`ConfigLoader`), estructura de `game/` y hitos de Fase 2. |

---

## Hoja de Ruta

- **Fase 1 (Completa):** Historia, personajes, modalidades, niveles, catálogo de trampas, progresión limitada y economía/UX (`design/01` a `06`).
- **Fase 2 (En curso — Setup y Arquitectura):** Godot 4.7.2 portable + `godot-ai` + arquitectura técnica ([07-arquitectura-tecnica.md](design/07-arquitectura-tecnica.md)) + proyecto base en `game/` → próximo paso: Vertical Slice jugable del Acto 1.
- **Fase 3:** Producción completa de los 6 actos, `GodotSteam` (Logros, Lobbies, Remote Play), audio/VFX cómicos y lanzamiento en Steam.
