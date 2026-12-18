# Qué podés jugar y qué falta

Revisión del 18 de diciembre de 2026. La [guía de la defensa](09-acto-1-y-defensa.md) explica los controles actuales. Los documentos 01 a 07 describen también objetivos de producción. Para resolver diferencias entre ellos, esta revisión contrasta el plano, la configuración que carga Godot, el código y las escenas de prueba.

## Las diez jugadas del equipo

| Jugada de [02](02-personajes-y-enemigos.md) | Estado en solitario y cooperativo local | Comprobación o pendiente |
| --- | --- | --- |
| Caballito | Jugable en cocina y garaje. Un gemelo se sube a los hombros del otro para alcanzar el estante. | `twin_synergy_check` y `lift_approach_check`. |
| Campana anti-hiperfoco | Jugable. Constantino hace de vigía durante el armado de Máximo. Tiimo también puede alertarlo. | `lookout_check`. |
| Chamuyo y emboscada | Jugable. El señuelo de Constantino conduce a una trampa de Máximo. Se admite un remate durante la recarga con línea de visión. | `campaign_check`, `traps_check` y `bucket_check`. El balde de servicio admite activación manual después de leer en el garaje. |
| Linterna y armado | Jugable. El haz de Máximo sobre las manos de Constantino reduce el tiempo mientras lo alumbra. | `pair_synergy_check` comprueba iluminación parcial y obstrucción. |
| Walkie en tándem | Jugable. Tiimo transporta el walkie y puede dejarlo en el lugar de la emboscada. Puede llevar también un estuche de pilas en un viaje aparte. | `tiimo_play_check`, `dog_courier_check` y `battery_event_check`. |
| Rescate | Jugable. El mapa marca la ruta hacia el cautivo. Ambos pueden desatar al otro. Desde vínculo 2, Tiimo puede cubrirlos. | `rescue_map_check`, `rescue_motion_check` y `rescue_cover_check`. |
| Equipo Completo | Jugable con red, rastro, Chamuyo y contacto de Tiimo. El perro decide cuándo marcar. | `trio_check` y `tiimo_signals_check` distinguen el señuelo del reloj y comprueban los avisos de cada puesto. |
| Corriente Letal | Jugable con el ventilador de harina de Máximo y la nube de Constantino. | `pair_synergy_check` cubre la distancia y el límite de la habitación. |
| Ducha canina | Jugable con Tiimo. El charco de Tiimo permite encadenar hasta tres resbalones. | `tiimo_play_check` y `skating_check` verifican el residuo y el tercer resbalón. |
| Conexión de Gemelos | Jugable desde el acto 2. Dibujo en la mano y en la interfaz, búsqueda física, decisión y regreso. | `twin_request_check`, `twin_handoff_check` y `partner_travel_check`. Hay hasta dos pedidos por acto. El acierto inicial da 200 EXP base por partida y acto. |

En 1P, el control pasa a Constantino al terminar el dibujo. En 2P, el nombre del material se muestra sólo del lado de Máximo mientras dibuja. Ambos jugadores comparten monitor y pueden ver la otra mitad. Las muestras salen de los muebles ya instalados. Son independientes del espacio en la mochila. El pedido es opcional y no desbloquea ni adelanta oleadas.

## Revisión por documento

| Referencia | Implementado | Falta o difiere de la propuesta |
| --- | --- | --- |
| [01 · Historia](01-historia-y-mundo.md) | Seis viñetas 3D, salida de los padres, apagón, seis actos, cinco intermedios, tormenta y reunión familiar. | Revisar la continuidad de los diálogos y la puesta en escena al cerrar la campaña. |
| [02 · Personajes](02-personajes-y-enemigos.md) | Dos gemelos intercambiables, Tiimo jugable desde vínculo 2, dos novatos distintos y cinco incorporaciones. | Medir con jugadores cuándo conviene tomar el control de Tiimo o dejarlo vigilar. |
| [03 · Modalidades](03-modalidades-y-mecanicas.md) | Solitario con compañero, cooperativo local, pantalla dividida, cuaderno y pausa por jugador. | Tercer jugador, cola de órdenes y sesión de red completa. La LAN actual interpola posiciones de gemelos. Faltan enemigos, inventario, eventos, trampas y resultados sincronizados. |
| [04 · Niveles](04-niveles-y-trampas.md) | El reparto real crece de dos a siete. Entra el Acróbata en el cuarto y el Cerebro en el quinto. La casa acumula 2, 6, 9, 15, 18 y 21 espacios. El balde funciona en la puerta del lavadero y la manguera jabonosa en la galería desde el acto 3. En el acto 5 los hermanos pueden animar a Tiimo con [el guante de mamá](09-acto-1-y-defensa.md#el-guante-de-mamá) y preparar [el auto RC](09-acto-1-y-defensa.md#el-auto-rc) que también está en el sexto. El acto 6 incorpora [la sombra de Papá](09-acto-1-y-defensa.md#la-sombra-de-papá). | Faltan la variante de escalera del balde y revisar el orden narrativo. El mando del auto se conecta en el hall y usa pila de Máximo. El auto del sótano sigue siendo botín. El encuentro de Tiimo amplía el alcance de su aura. El vínculo 3 conserva el acceso al sótano y la inmunidad al fiambre desde el inicio del acto. |
| [05 · Progresión](05-progresion-y-habilidades.md) | Compras por personaje, cuatro archivos de campaña, vínculo, piezas y recetas habilitadas por acto. El manual de papá habilita la polea y la manguera por partida. | Faltan otras recetas, recuerdos, aprendizaje por fallos y recompensas específicas. Revisar el tope de puntos antes de agregar más EXP. El vínculo mínimo depende del acto desbloqueado. |
| [06 · Economía y eventos](06-economia-eventos-y-ux.md) | Falsa alarma de auto, regreso breve de luz, visitas, pilas bajas, limpieza, nota y controles por dispositivo. El mapa indica repuestos y Tiimo puede llevar una recarga. | Las [diez figuritas](09-acto-1-y-defensa.md#álbum-de-la-noche) se guardan por partida local. Para el repartidor se usa el ventanal. La nota S usa limpieza, robos, capturas y expulsiones. Falta integración con Steam. |
| [07 · Arquitectura](07-arquitectura-tecnica.md) | Godot 4.7, configuración en JSON, escenas separadas, navegación con AStarGrid2D por planta. | Validar red y publicación. Quedan pendientes salas, plataformas y pruebas con otras máquinas. |
| [08 · Plano](08-plano-casa.html) y [09 · Defensa](09-acto-1-y-defensa.md) | [Plano cargado por el juego](../game/config/house_plan.json), accesos, escalera compartida y conducto. El compañero de 1P puede reencontrarse por la escalera. | Seguir midiendo los recorridos entre pisos y la legibilidad de avisos con jugadores humanos. |
| [10 · Arte](10-arte-y-animacion.md), [11 · Herramientas](11-herramientas-para-el-juego.md) y [Effekseer](effekseer/README.md) | Biblioteca de 170 mallas, personajes articulados, contactos de manos, vehículos, fuentes y atlas de efectos. | La detección de dedos usa volúmenes aproximados. Se reproducen atlas y shaders. El plugin de Effekseer y PartPacker no son dependencias de ejecución. Revisar rutas locales en las herramientas de autoría. |

## Pruebas de Normal con reloj a 1×

Para la pasada del 15 de diciembre y sus limitaciones, consultá [Los tres defienden la casa](13-trio-y-prueba-de-juego.md). Esta tabla conserva la tanda anterior.

Resultados del 14 de diciembre con Godot 4.7.1, `ANE_DIFF=banda_del_barrio`, piloto `player` y semilla 1703. Cada celda indica la calificación y los robos sobre el límite de derrota. Se dejó correr el prólogo, los 19 pasos de práctica, la preparación, el asedio y la limpieza cuando correspondía. La tabla muestra la última ejecución de cada acto iniciado por separado tras corregir el garaje y el aparador. Cada defensa conservó sus tiempos y la semilla no fija todas las decisiones de la física.

| Acto | Preparación 1P / 2P | Solitario | Cooperativo local |
| --- | --- | --- | --- |
| 1 | 50 / 45 s | Victoria S · 0/1 | Victoria S · 0/1 |
| 2 | 61 / 55 s | Victoria S · 0/2 | Victoria S · 0/2 |
| 3 | 72 / 65 s | Victoria A · 1/2 | Victoria A · 1/2 |
| 4 | 83 / 75 s | Victoria A · 2/3 | Derrota C · 3/3 |
| 5 | 94 / 85 s | Victoria A · 1/3 | Victoria S · 0/3 |
| 6 | 105 / 95 s | Victoria A · 2/3 | Victoria A · 2/3 |

En la primera tanda, el acto 6 cooperativo terminó con tres robos. En la primera repetición después de mover el auto se perdió un solo objeto. La pasada de control desde el prólogo con semilla 7615 dio seis victorias en 1P y cinco en 2P, con derrota en el acto 6. Esa campaña se inició antes de terminar la revisión del garaje y las ayudas de Tiimo. Se verificaron por separado los pedidos, las acciones conjuntas y los rescates. Las defensas automáticas no usan todas las sinergias ni compran mejoras.

El piloto se quedó entre el auto y la pared durante una limpieza. Se movieron el auto y el aparador 25 cm cada uno, junto con sus colisiones, para dejar una celda de navegación libre de cada lado del muro. La prueba de ida y vuelta cruzó la puerta del comedor en ambos sentidos y en la primera repetición solitaria del acto 3 con el auto corregido se completaron las tres tareas de limpieza.

Con la semilla 7615 también se probó enviar a Constantino a cubrir avisos de otra planta en el acto 6. En esa comparación anterior al ajuste del aparador, los dos recorridos cooperativos terminaron con tres robos. Cambiar el reparto entre pisos redujo los escapes de 15 a 3. El piloto puede insistir en ir derecho cuando un objetivo está a menos de 1,15 m detrás de una pared. La prueba específica del pasillo verifica el trayecto pasando por la puerta.

### Segunda prueba del lavadero

El 16 de diciembre se compararon dos recorridos del acto 2 en Normal, a velocidad real, con la semilla 7615 y mandos simulados. Para repetir el segundo, usá la escena `live_run.tscn` con `ANE_POLICY=bucket`, `ANE_ACT=2`, `ANE_END=2`, `ANE_DIFF=banda_del_barrio`, `ANE_SEED=7615` y `ANE_PLAYERS=1` o `2`.

| Modo | Asedio de referencia | Asedio pasando por el balde | Resultado en ambos recorridos |
| --- | --- | --- | --- |
| Solitario | 44,05 s | 41,47 s | S · 0 robos · 0 capturas |
| Cooperativo local | 53,37 s | 29,19 s | S · 0 robos · 0 capturas |

En ambas visitas al lavadero, Máximo accionó el tirador a los 11 segundos de preparación. El tercer ladrón entró por Servicio y perdió 38 de moral. El recorrido también cambia qué provisiones recogen y qué otras trampas usan. Una semilla no permite atribuir la diferencia de tiempos sólo al balde ni justificar un cambio de dificultad. La variante manual, el derrame fallido, el reparto de experiencia y la interrupción de la lectura se ejercitan aparte en `bucket_check`, `workshop_manual_check` y `water_reaction_check`.

### Portón lateral del acto 3

Prueba del 17 de diciembre en Normal con Godot 4.7.1, reloj a 1×, mandos simulados y semilla 1703. El piloto `player` con `ANE_HOSE=1` empezó en el acto 3 sin mejoras compradas. Ambos modos completaron la lectura, el montaje, la defensa y la limpieza. Los tiempos se miden desde el inicio de la preparación.

| Modo | Lectura | Fijación | Canilla | Impacto | Robos | Limpieza | Rango |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Solitario con Seguir | 9,25 s | 14,02 s | 15,95 s | 111,97 s | 0 de 2 | 3 de 3 | A |
| Dos mandos locales | 9,25 s | 10,82 s | 14,50 s | 99,30 s | 1 de 2 | 5 de 5 | A |

El chorro quitó 52 de moral al Grandote en ambos recorridos. En solitario sobrevivieron hasta el final de los 100 s de asedio. En cooperativo terminaron la defensa en 68,06 s y se perdió el botín de Servicio. El piloto logró 18 escapes en solitario y 10 en cooperativo. Conviene contrastar esa frecuencia con una prueba humana antes de ajustar el tiempo de escape.

### Sombra de Papá en el acto 6

Dos defensas en Normal, con el perfil `cover`, semilla 41 y mandos simulados a velocidad real. El piloto parte del inicio del acto, recorre la casa y usa ambos puestos. Se activó una sola vez por partida, junto al ventanal.

| Modo | Armado desde el inicio | Activación desde el inicio del asedio | Robos | Resultado |
| --- | ---: | ---: | ---: | --- |
| Solitario | 7,95 s | 5,54 s | 0 | Victoria S, siete expulsados y limpieza 5/5 |
| Cooperativo local | 5,63 s | 5,55 s | 3 | Derrota C por robos en balcón, puerta al jardín y ventana de cocina |

El piloto salió de 15 agarres en solitario y 14 en cooperativo. Máximo agotó la linterna en ambas defensas. La próxima comparación debería probar una recarga de Tiimo y el reparto de los pisos entre jugadores. Una partida por modo no permite atribuir la diferencia al coste de la trampa.

### Repeticiones del asedio final

Partidas del 18 de diciembre con Godot 4.7.1 en Normal, reloj a 1×, inicio del acto sin compras, sin reintentos y con la sombra armada. Se mantuvieron 95 segundos de preparación en 2P, 105 en 1P, 145 de asedio, siete ladrones y derrota al tercer robo. Cada fila corresponde a una tanda de partidas nuevas. Las semillas comunes fueron 41, 1307, 1703, 3091, 5767 y 7615.

| Prueba | Piloto | Victorias | Total de robos | Escapes |
| --- | --- | ---: | ---: | ---: |
| Referencia con las seis semillas comunes | 2P cover | 0/6 | 18 | 62 |
| Más espacio, avisos de planta y soltar la bolsa al agarrar | 2P cover | 0/6 | 18 | 84 |
| Mismas reglas, semillas 252, 868, 5571 y 9217 | 2P relay | 0/4 | 12 | 43 |
| También pierden moral al fallar agarres repetidos | 2P cover | 4/6 | 10 | 76 |
| Control con 72, 697, 3015, 9931, 51736 y 55343 | 2P cover | 3/6 | 12 | 69 |
| Control con 72, 697, 1123 y 3015 | 2P relay | 2/4 | 8 | 53 |
| Control con 41, 1307 y 1703 | 1P cover | 3/3 | 0 | 54 |
| Retirada corregida, seis semillas comunes | 2P cover | 6/6 | 8 | 83 |
| Retirada corregida, semilla 41 | 1P cover | 1/1 | 0 | 15 |
| Retirada corregida, seis semillas de control | 2P cover | 5/6 | 12 | 80 |

Con las reglas finales, los pilotos ganaron 11 de 12 defensas cooperativas y perdieron 20 objetos. En la única derrota, con la semilla 72, los robos ocurrieron por el garaje, la ventana de los gemelos y el respiradero. El portón lateral concentró 7 de los 20 robos. Para comparar con la primera versión se usan sólo las seis semillas comunes, que pasaron de 0 a 6 victorias y de 18 a 8 robos. Las otras seis sirven para comprobar que el ajuste también funciona cuando cambia la entrada de la planta alta.

La columna Escapes cuenta sólo los aciertos de los jugadores en la barra de escape. Se excluyen las liberaciones por una nube y el retiro de los enemigos al cerrar la escena. Las repeticiones usan los [ajustes de la prueba completa](09-acto-1-y-defensa.md#partidas-completas-con-reloj-normal) con `ANE_GUIDE=0`, `ANE_ACT=6`, `ANE_END=6`, `ANE_SHADOW=1` y `ANE_DIFF=banda_del_barrio`.

El par del frente y la llegada del Fiambre conservan su ritmo. En 2P Normal, los intervalos siguientes pasaron de 12,9 / 14,9 / 16,9 / 16,9 a 14,4 / 16,9 / 19,4 / 19,4 segundos. El aviso de planta alta ocurre 7,5 segundos antes de la entrada y el del sótano y el altillo, 11 segundos antes. El Jefe aparece cerca del segundo 89 frente al 80 anterior. Las pruebas de la primera tanda encontraron el balcón en las seis partidas, con cinco robos del joyero. La tanda de control también cubrió la ventana de los gemelos.

La separación por sí sola alargó el asedio y dejó a varios ladrones repitiendo capturas. En Fácil y Normal del acto 6, a partir del segundo escape contra el mismo ladrón en 14 segundos se pierden 40 de moral y se abre una oportunidad de burla. El piloto aprovecha los escapes mucho mejor de lo que cabe suponer en una primera partida humana. En particular, la pareja que cubre pisos consume todas sus trampas muy pronto y rara vez recoge pilas. Conviene probar el tiempo de reacción al cierre de la bolsa con una pareja jugando en oscuridad antes de retocar la dificultad de nuevo.

En la prueba solitaria 41, un gemelo obstruía al Jefe junto al mueble del altillo. Se probó la retirada desde siete posiciones. Al principio, cinco quedaron bloqueadas. Con el rodeo temporal de las posiciones de los hermanos, el Jefe cruzó la claraboya en las siete, sin agotar el plazo de emergencia de 18 segundos. La prueba `final_defense_check` comprueba también que el cambio deja intacta la grilla para los demás.

### Tiimo en la escalera

La escena `basement_check` recorre el trayecto desde el living hasta el guante con entradas de mando. Desde el primer movimiento hasta el festejo pasaron 7,7 segundos simulados con dos mandos y 8,2 con un mando y el compañero en Seguir. Es una prueba de movimiento con pasos de física a 60 Hz, separada de las partidas completas del acto 6. También se verificaron el control directo de Tiimo, la interrupción al separarse, la pausa, el reinicio, las dos ramas de alcance y el cambio al acto siguiente. En el paquete exportado se comprobó la huella del plano y el aviso final a 1280 × 720.

### Defensas con el auto RC

Cuatro partidas con reloj a 1× en Godot 4.7.1, dificultad Normal, semilla 1703, sin compras ni reintentos. Cada una comienza en su acto. Los pilotos usaron mandos virtuales, la estrategia `cover`, `ANE_RC=1` y `ANE_SHADOW=1`. Los impactos se cuentan por las reacciones de los enemigos, incluso si el mismo ladrón recibe dos disparos.

| Acto | Modo | Asedio | Impactos de espuma | Robos | Resultado |
| --- | --- | ---: | ---: | ---: | --- |
| 5 | 1P | 118,20 s | 3 | 0 | Victoria S |
| 5 | 2P | 130,11 s | 2 | 1 | Victoria A |
| 6 | 1P | 114,78 s | 3 | 1 | Victoria A |
| 6 | 2P | 106,69 s | 0 | 2 | Victoria A |

En las cuatro partidas se armó el auto y se usó la bocina. Máximo terminó las cuatro sin batería. En el sexto cooperativo el equipo perdió los objetos del garaje y el jardín. Esta tanda comprueba que se puede terminar la defensa al usar el auto. Una semilla por modo no permite medir la ventaja frente a otras estrategias.

## Prioridades para la próxima prueba con jugadores

1. Pedir a una pareja que resuelva el primer dibujo sin mostrarle la guía. Anotar si distingue el botón para tomar una muestra del que llena la mochila y si entiende que tiene que regresar.
2. Comparar en el garaje y el sótano cuántas veces llegan al aviso a tiempo, pierden el botín o dejan al hermano atrás. Separar errores de orientación de falta de tiempo.
3. Probar el rescate y el trío sin explicar la solución. Si nadie reconoce la señal de Tiimo, mejorar la pista antes de sumar otra acción.

Las escenas de prueba se ejecutan desde la raíz con `godot --headless --path game --max-fps 60 res://scenes/tests/NOMBRE.tscn`. Para jugar una defensa completa con mandos simulados, usá [el procedimiento de reloj normal](09-acto-1-y-defensa.md#partidas-completas-con-reloj-normal) y la dificultad `banda_del_barrio`. Los pilotos ven posiciones internas y leen el indicador de escape. Una victoria del piloto no estima la tasa de éxito de personas que juegan a oscuras.
