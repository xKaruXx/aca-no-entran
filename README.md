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

[Resoluciones, lluvia y trampa de charco](design/17-pantalla-y-tormenta.md) · [Paquete liviano y pruebas de agarre](design/14-paquete-y-agarres.md) · [Campañas y FPS en 1080p](design/16-pruebas-1080p.md) · [Medición anterior en 720p](design/15-rendimiento.md)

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

## Cómo jugar los seis actos del prototipo

Consultá la [guía del trío y los resultados de las partidas en Normal](design/13-trio-y-prueba-de-juego.md) para ver las acciones combinadas y cómo se probaron los seis actos.

[Estado del juego y mecánicas pendientes](design/12-estado-del-juego.md) · [Cómo combinar las habilidades de los tres](design/09-acto-1-y-defensa.md#jugadas-en-equipo)

En el acto 2, buscá las lupas del plano cuando Máximo termine su primer dibujo. Con Tino, la cruceta izquierda sirve para sacar la muestra y entregarla. En los actos 5 y 6, los dos hermanos pueden preparar [el auto RC del hall](design/09-acto-1-y-defensa.md#el-auto-rc). Máximo conecta las pilas y Constantino conduce, toca la bocina con **Y**, lanza espuma con **A** y suelta el mando con **B**.

[Plano de la casa por acto](design/08-plano-casa.html) · [Pruebas, controles y habilidades en equipo](design/09-acto-1-y-defensa.md) · [Prólogo, gestos y muebles](design/10-arte-y-animacion.md)

Al principio solo se puede jugar el Acto 1. El prólogo avanza solo y también podés pasar de viñeta con **A / Enter** o saltarlo con **B / Esc**. El primer acto enseña las acciones con dos novatos. Al ganar se guarda el desbloqueo del siguiente acto en el equipo. Cada acto siguiente conserva los ambientes anteriores y suma un ladrón. El último abre los 21 espacios de la casa, con 11 accesos posibles y 7 intrusos. Después de ganar avanzás con **Y** o **F4**. Si perdés, el mismo botón reinicia ese acto.

Para esconderte, acercate a una esquina de la mesa o al sillón y tocá **A**, **E** o **L**. Dejá que termine el recorrido. Volvé a tocar el botón o soltá el control de movimiento y movete para salir. En las escaleras usá el mismo botón de interacción para cambiar de planta.

Elegí **Coop Local 2P** en el menú. Con dos mandos, el primero controla a Máximo y el segundo a Constantino. Con un solo mando, usá el teclado para Máximo y el mando para Constantino. En 2P el panel conserva los dos juegos de controles. La tarjeta azul corresponde a Máximo y la roja a Constantino. Cada una muestra la acción disponible cerca de ese jugador.

| Acción | Mando Xbox | Teclado P1 | Teclado P2 |
|---|---|---|---|
| Moverse | Stick izquierdo | WASD | Flechas |
| Sigilo | B | Shift | M |
| Interactuar, armar o escapar | A | E | L |
| Elegir trampa | X | Z | K |
| Habilidad especial | Y | Q | I |
| Habilidad cómica | RB | R | O |
| Linterna | RT | F | Enter |
| Mirar por el ventanal | Mantener LT | Mantener H | Mantener J |
| Cuaderno de habilidades | View o Start en 2P, View en 1P | N | P |
| Llamar a Tiimo con vínculo | Cruceta arriba | V | — |
| Mostrar el dibujo, tomar la muestra o entregarla | Cruceta izquierda | T | 9 |
| Iniciar la oleada | Cruceta derecha | G | G |
| Cambiar de personaje en 1P | LB | Tab | — |
| Ver mapa y controles en 2P | Mantener LB | Mantener Tab | Mantener Tab |
| Pausa táctica en 1P | Start | Espacio | — |
| Seguir o quedarse en 1P | Clic del stick derecho (RS) | C | — |
| Manejar a Tiimo o volver al gemelo | Cruceta abajo | 3 | 0 |

**Jugar con Tiimo.** Al desbloquear el acto 3, el vínculo llega al nivel 2. Pulsá el selector de Tiimo para prestarle tu puesto. En cooperativo, el otro jugador conserva a su hermano y su inventario. El gemelo que dejás espera donde estaba y sigue expuesto. Si lo atrapan, recuperás el control para escapar. La pausa y las mejoras siguen perteneciendo al mismo jugador. El control directo está pensado para partidas locales.

| Acción de Tiimo | Mando Xbox | Teclado P1 | Teclado P2 |
|---|---|---|---|
| Seguir rastros y ver siluetas cercanas | RT | F | Enter |
| Ladrar para distraer o avisar a Maxi | Y | Q | I |
| Morder el tobillo y hacer soltar la bolsa | RB | R | O |
| Levantar la pata y dejar un charco | X | Z | K |
| Sentarse quieto o caminar despacio | B | Shift | M |
| Escalera, conducto, walkie o estuche de pilas | A | E | L |
| Bajar si el descanso tiene dos salidas | B + A | Shift + E | M + L |

**Pilas bajas.** Al llegar al 20 %, mirá el mapa para ubicar los repuestos. Con vínculo 2 podés manejar a Tiimo y tocar **A** junto al control de la tele en el living. Seguí la flecha hacia el gemelo que necesita luz y tocá **A** otra vez junto a él. En teclado usá **E** o **L**, según tu puesto. La entrega recupera 65 puntos y respeta la decisión de dejar la linterna apagada.

Durante el asedio, marcá junto a un ladrón y dejá que el siguiente pise el charco. Si un tercero pisa lo que queda antes de que se seque, ganás la figurita **Patinaje artístico**. Si Tiimo se sienta fuera de la luz dentro de los tres segundos de la broma, gana el premio **Carita de Santo**. Desde el vínculo 3, al desbloquear el acto 5, acepta bajar al sótano y resiste el fiambre.

Con la rama de chamuyo de Constantino en nivel 3, acercá a Tiimo y usá **A** para llevar la radio. Podés soltarla con **A** lejos de las escaleras. Cuando Constantino use **Y**, su voz va a salir desde la radio incluso si está en otra planta. En solitario volvé a Constantino con **2** o cambiá de hermano con **LB**.

**Cuatro partidas.** Abrí *Mis partidas* con **Y** o **F2** en la portada. Elegí un espacio libre con **A** o **Enter** para empezar, o uno ocupado para volver a esa campaña. El juego recuerda la última partida que elegiste. Para reiniciar sólo la seleccionada, usá **X** o **R** y confirmá. Tu partida anterior sigue en el espacio 1.

**Álbum de la noche.** Abrí el cuaderno y tocá **Y** o **F3** para ver las diez figuritas. Usá la cruceta o las flechas para elegir una. **A** o **Enter** amplía el dibujo. **B** o **Esc** vuelve una página. Los dibujos a lápiz se llenan de color cuando completás el desafío. Cada partida conserva su [colección y avances](design/09-acto-1-y-defensa.md#álbum-de-la-noche).

En cooperativo, el cuaderno pausa la partida y abre la ficha de quien lo pidió. Usá ese mismo mando para invertir los puntos de tu personaje o de Tiimo. **A** confirma y **B** vuelve al juego. Con teclado, **N** abre la ficha de Máximo y **P** la de Constantino. Usá las flechas y **Enter** para elegir, y **Esc** para volver. Cerrá el cuaderno antes de pasarle el turno al otro jugador.

**Recuperar la bolsa.** Desde el segundo acto, si el ladrón está volviendo a la salida, acercate y usá la nube con **RB**. Cuando aparezca la indicación de burla, Constantino puede recuperar el objeto con **Y**. En solitario, **LB** cambia de gemelo. Con teclado usá **R** y **Q** en 1P, o **I** para la burla de P2 en cooperativo.

Desde el acto 2 hay un **[balde en la puerta de servicio](design/09-acto-1-y-defensa.md#balde-del-lavadero)**. Usá **A** en el tirador del lavadero para preparar el disparo automático. Desde el acto 3, Máximo puede leer el manual del garaje. Ambos hermanos podrán elegir **X** para prepararlo en modo manual y **A** para volcarlo durante el asedio.

En los actos siguientes se agregan **bloques y alarma** (2), **harina con ventilador** (3) y **red** (5). Buscá las cajas con destello para reponer trampas. En el [detalle de inventario](design/09-acto-1-y-defensa.md) figuran los objetos iniciales de cada hermano y dónde conseguir más.

Con teclado y mouse también podés usar el clic izquierdo para la linterna, el derecho para interactuar y la rueda para elegir trampa.

En pantalla dividida cada hermano tiene su tarjeta, su inventario y un mapa translúcido de su planta. LB amplía el plano del jugador que lo mantiene apretado. Tab muestra los de ambos. La guía se oculta al soltar.

**Avisos de entrada.** En cooperativo desde el acto 4, el mapa sugiere qué jugador puede cubrir cada acceso según la planta, la distancia y si tiene las manos ocupadas. Desde el acto 2, el indicador dorado avisa el piso, el acceso y los segundos que faltan. Si estás en otro piso, seguí la flecha de la escalera. Cuando el ruido llega al acceso, la marca pasa a naranja y desaparece a los pocos segundos. Al terminar el acto, el resumen de robos muestra cada objeto perdido, su ambiente y la salida que conviene cubrir.

Acercate al ventanal del comedor durante la preparación o el asedio. Podés mirar con el pasador puesto. En pantalla dividida, la vista de la calle aparece del lado de quien se asoma. Soltá el control o alejate para cerrar la vista.

**¡En equipo!** Probá dejar una trampa con Máximo y atraer a un ladrón con el chamuyo de Constantino. También podés hacerlo al revés usando la radio o un objeto de cuerda. Si el ladrón cae mientras investiga ese ruido, los dos hermanos ganan experiencia adicional. Desde el acto 2, acercate al destello de un mecanismo y usá la acción de interactuar. Tenés tres segundos para esconderte antes de que suene.

En el tutorial entran únicamente dos novatos. El primero prueba el ventanal y el segundo, la puerta. Cuando terminen de cruzar, acercate y tocá **A** (teclado **E** o **L**) para cerrar. Volvé a interactuar para poner el pasador o trabar la puerta si llevás una silla.

El mismo botón inicia el rescate de tu hermano (2 segundos) o te permite ponerte la mochila (1,5 segundos). Si te interrumpen, tenés que volver a empezar.

Desde el segundo acto, juntá a los gemelos y pulsá **cruceta izquierda** con Máximo. Cuando termine de dibujar, buscá con Constantino el material del garabato. Usá la misma dirección frente a un mueble y de nuevo al volver junto a Máximo. En solitario el control pasa a Constantino y la tecla sigue siendo **T**. Si acertás a la primera ganás **200 EXP base**. Las dos piezas sirven para fabricar una trampa aprendida aunque ya no queden unidades en el bolsillo.

## Hoja de Ruta

- **Fase 1 (Completa):** Historia, personajes, modalidades, niveles, catálogo de trampas, progresión limitada y economía/UX (`design/01` a `06`).
- **Fase 2 (En curso — Setup y Arquitectura):** Godot 4.7 portable + `godot-ai` + arquitectura técnica ([07-arquitectura-tecnica.md](design/07-arquitectura-tecnica.md)) + proyecto base en `game/` con un prototipo jugable de los seis actos.
- **Fase 3:** Producción completa de los 6 actos, `GodotSteam` (Logros, Lobbies, Remote Play), audio/VFX cómicos y lanzamiento en Steam.
