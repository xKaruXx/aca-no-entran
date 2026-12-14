# Prólogo, gestos y objetos de la casa

## Cómo revisar el resultado

Desde el menú elegí el Acto 1. Las seis viñetas cubren la despedida, la partida de los padres, el apagón, los teléfonos, la camioneta y el pacto de los hermanos. Se basan en la [historia](01-historia-y-mundo.md). Duran unos 36 segundos en total. Se puede avanzar con A, Enter, Espacio o clic, y saltar con B, Inicio, Esc o el botón en pantalla. Reintentar desde los resultados va directo a la preparación.

El [arte del prólogo](../game/assets/ui/prologo.png) reúne las seis ilustraciones en dos columnas. El [control del cómic](../game/scripts/ui/comic_prologue.gd) superpone globos, nombres, horarios y progreso. Las réplicas quedan en [translations.csv](../game/localization/translations.csv) con claves `PRO_LINE_00` a `PRO_LINE_11` para poder cambiar diálogos e idiomas sin redibujar. El motor del auto y el corte eléctrico reutilizan sonidos del barrio.

## Personajes

La banda tiene siete modelos para seis arquetipos. Los tres últimos vienen de Tripo, con su propia malla, esqueleto de 55 huesos y mapas de albedo, normales y rugosidad con metalicidad a 2048 × 2048. Las escalas compensan el tamaño de cada archivo en reposo.

| Personaje | Original de Tripo | Modelo en Godot | Altura aproximada |
|---|---|---|---|
| Acróbata | [ladron_ninja.glb](ladron_ninja.glb) | [ladron_acrobata.glb](../game/assets/models/characters/ladron_acrobata.glb) | 1,78 m |
| Cerebro | [ladron_trampero.glb](ladron_trampero.glb) | [ladron_cerebro.glb](../game/assets/models/characters/ladron_cerebro.glb) | 1,72 m |
| Jefe | [ladron_jefe.glb](ladron_jefe.glb) | [ladron_jefe.glb](../game/assets/models/characters/ladron_jefe.glb) | 1,80 m |

Para sincronizar los originales y regenerar el vestuario de los otros personajes, ejecutá desde la raíz `blender -b --factory-startup --python-exit-code 1 -P design/elenco_blender.py` y después `godot --headless --path game --import`. El [taller](elenco_blender.py) copia los GLB sin reexportarlos. Hacé los cambios de esos tres personajes en los originales de `design/`. La variable opcional `ANE_BLEND_DIR` permite conservar una escena editable de los accesorios en una carpeta existente.

Los tres importadores usan el [mapa de huesos Mixamo](../game/assets/retarget/mixamo_bone_map.tres) sobre `Node/node_0/Armature/Skeleton3D`. Si se cambia de exportador, revisá esa ruta antes de probar la marcha. Los gestos se ajustan en el espacio de reposo de cada cara, con menos deformación en los anteojos y el sombrero. Los otros cuatro ladrones, Tiimo y los gemelos usan [accesorios](../game/scripts/characters/wardrobe.gd) sujetos a sus huesos. El [importador del vestuario](../game/scripts/characters/import_gouache.gd) lee el color de sus vértices.

Para comprobar los cambios de ritmo, el apoyo de pies y la mano de la linterna sobre piso plano, ejecutá `godot --headless --fixed-fps 60 --path game res://scenes/tests/thief_stride_check.tscn`. Para las interacciones usá `godot --headless --fixed-fps 60 --path game res://scenes/tests/thief_motion_check.tscn`. Completá la revisión mirando en movimiento las costuras, los contactos y las expresiones. Los controles de posición por sí solos no detectan todas las intersecciones de la ropa.

La [capa de gestos](../game/scripts/characters/facial_performance.gd) construye una malla por modelo con cinco expresiones mezclables. Cada instancia controla cuánto usa de cada expresión y cuándo parpadea. La boca auxiliar sigue la cabeza. La calibración de ojos, cejas y labios depende de las proporciones de cada cara.

- Probá el chamuyo de Constantino de frente. Inclina la cabeza, levanta la mano y hace una mueca. El susto de Máximo aumenta con el miedo. El esfuerzo al levantar peso y la concentración son más sutiles.
- El [modificador de brazos](../game/scripts/characters/humanoid_overlay_modifier.gd) calcula un objetivo por mano sobre los bordes del asiento. La silla física queda reservada hasta que termina el levantamiento. Una interrupción libera la silla.
- El tutorial usa solo los dos novatos. Observá cómo apoyan las manos en el marco y las sueltan al pasar. Al guardar el botín apagan la linterna, levantan el bulto y se lo cargan al hombro. Reaccionan a los bloques tratando de equilibrarse, a la alarma levantando las manos, a la harina cubriéndose y a la red forcejeando. El primer novato y el del Fiambre necesitan la corrección de silueta de los brazos en la importación porque su postura de referencia es en A.
- Tiimo usa su propio esqueleto. Gira antes de avanzar, ajusta el trote al desplazamiento y ladea la cabeza al escuchar el llamado. Para ir a otro piso busca el descanso adecuado en cada planta.

Si se incorporan primeros planos con diálogo hablado, conviene trabajar párpados, labios y mandíbula en Blender antes de animar fonemas. El cómic actual usa texto. No hace falta sustituir todos los cuerpos para mejorar una cara.

## Muebles

El [generador de Blender](muebles_blender.py) exporta [hogar.glb](../game/assets/models/props/hogar.glb). Se puede regenerar desde la raíz con `blender --background --factory-startup --python-exit-code 1 --python design/muebles_blender.py`. La exportación se probó con Blender 5.2.3. Godot importa la biblioteca y [comparte las mallas](../game/scripts/world/home_furniture.gd) entre instancias. Las maderas y los tejidos reciben acabados de veta y trama. Los colores se exportan desde la entrada Base Color de cada material.

La biblioteca tiene 168 mallas con nombre. Cada planta conectada muestra un solo tramo con barandas torneadas y alfombra bordó. El sótano y el hall muestran el ascenso. En la planta alta y el altillo se recorta el piso, se rodea el hueco con una baranda y se ve la bajada. El personaje sigue los peldaños antes del cambio de planta al bajar hacia el hall.

Desde el acto 2 se incorporan [señuelos de cuerda](../game/scripts/world/clockwork_decoy.gd) con la acción principal. El tutorial conserva su radio. La casa completa tiene 18 aparatos de nueve tipos. Podés darle cuerda al robot del dormitorio y esconderte antes de que empiece a tocar el tambor. Hay tres segundos para alejarse y 18 segundos desde la activación hasta poder rearmarlo. Funcionan durante el apagón. La mano derecha sigue el mando mientras el cuerpo se detiene frente al eje. Si se cancela, el mando vuelve al reposo y el otro gemelo puede usarlo.

Los sonidos atraen a ladrones cercanos que estén patrullando o entrando. El radio va de seis a nueve metros según el objeto. Para comprobar que los dos jugadores puedan turnarse y que el sonido se emita una sola vez, ejecutá `godot --headless --fixed-fps 60 --path game res://scenes/tests/clockwork_check.tscn`.

La alacena de la cocina tiene dos hojas corredizas y un único premio por búsqueda compartido por los jugadores. El gemelo se coloca frente a los tiradores. Si se interrumpe la búsqueda, se cierran las hojas y se conservan las provisiones. Hay diez cajones interactivos. El aparador del comedor, la biblioteca del living, el carro del garaje y el del taller, la cajonera del lavadero, la consola del pasillo y el mueble del baño entregan provisiones. Los dos dormitorios y el estudio tienen pilas en una mesa de luz. El altillo guarda otro juego en un cofre. Cada recarga da hasta 20 puntos una vez por acto y se ofrece con menos de 98 de batería.

Para probar un cajón, acercate de frente y usá la acción principal. El cuerpo se centra sobre el tirador. La izquierda abre y empuja el frente, la derecha lleva el contenido al bolsillo. Si se cancela, el cajón vuelve al reposo y se libera para el otro jugador. La radio tiene una perilla móvil y se activa al completar el giro. La prueba automática se ejecuta con `godot --headless --fixed-fps 60 --path game res://scenes/tests/furniture_check.tscn`.

Las mesas de luz tienen tiradores de arco y patas torneadas. El sillón del estudio lleva apoyabrazos tapizados.

En la mesa, cuando hay dos acciones, A permite esconderse y X toma la porción o la bebida. En teclado son E y Z para J1, L y K para J2. La mano acompaña el objeto hasta la boca. La porción se achica y el vaso vuelve a la mesa.

La selección de herramientas y las pruebas propuestas están en [Herramientas para el juego](11-herramientas-para-el-juego.md).

La colección se reparte por toda la casa. Incluye el taller de herramientas, la pérgola, la alacena con vajilla, la pava, el lavarropas, los cofres de provisiones, el globo del estudio y el caballito. Algunas son piezas móviles de un mismo objeto, como las aspas y la carcasa del ventilador. El arco tiene una red de 15 por 10 nudos con bordes fijos. Los cordones usan un único MultiMesh. En la calle, el cielo y la exposición de la ventana son independientes del interior. Para revisar el conjunto conviene encender la luz de forma temporal en una prueba, comparar desde la cámara isométrica y volver al apagón para comprobar la lectura de las siluetas.

| Sector | Elementos de referencia |
|---|---|
| Living y comedor | Sofá con manta, butaca, biblioteca, mueble de TV, parlantes, mesa ratona, comedor, vajilla, pizzera, silla, aparador y lámparas |
| Cocina y lavadero | Heladera, cocina, mesada, especiero, cafetera, canasto, lavarropas y ropa tendida |
| Habitaciones y estudio | Camas con mantas distintas, veladores, cuadernos, osos de peluche, biblioteca, portátil y silla tapizada |
| Baños y circulación | Bañera, patito, lavamanos, inodoro, escaleras con pasamanos, marcos y cortinas |
| Taller, garaje y patio | Auto familiar, cajas de herramientas, latas de pintura, auto a control remoto, baúles, parrilla, bicicleta, jardineras y naranjos |
| Interacción | Mochila, bolsa del ladrón, reloj, ventilador, piezas de repuesto y cuatro bloques |

El asiento usa la altura de agarre como origen. Las hojas de las puertas y ventanas, los accesorios y los modelos que se colocan sobre otros muebles usan su propio punto de montaje. Para cambiar dimensiones hay que comprobar las colisiones en [house_expansion.gd](../game/scripts/world/house_expansion.gd), los adornos en [room_details.gd](../game/scripts/world/room_details.gd) y los recorridos de los seis actos. La ampliación suma 1.439 m² en el plano contando exteriores y todos los pisos. Esta cifra sirve para comparar recorridos de juego.

## Revisión visual del living y del comedor

El sofá y la butaca tienen brazos curvos, capitoné y ribetes. Revisá la manta desde detrás del sofá y la unión de las patas con los asientos desde el costado de la mesa. Al levantar una silla, el personaje flexiona las piernas, acerca las manos al asiento y endereza el torso antes de recibir el peso. Probá también caminar, doblar y soltarla junto a una pared.

Durante el apagón se distingue la sombra del marco de la ventana. Al abrir la hoja, revisá el movimiento de las cortinas y de la lámpara del comedor. Con el regreso de la luz se ven mejor el tejido de la alfombra, la veta del piso y las incrustaciones de las mesas. El punto de luz y la pantalla de la lámpara deben oscilar juntos.

## Revisión de los actos 2 a 6

[La ambientación](../game/scripts/world/room_details.gd) coloca el mobiliario al abrir cada cuarto. Para los muebles con colisión, la función `_place` recibe el tamaño de la huella ya orientada. Una misma caja alimenta la física y la cuadrícula de navegación. Al mover un mueble, volvé a ejecutar las escenas de prueba `house_check` y `routes_check`.

- En el acto 2, acercate al cofre de la cocina con espacio en el inventario. Al abrirlo, una mano sigue la manija y la otra retira las provisiones. La interrupción debe cerrar la tapa y conservar el premio. El lavadero tiene un tambor que invierte el giro con electricidad y se frena por inercia durante el apagón.
- En el acto 3, verificá el portón libre de macetas y el paso debajo de la pérgola. Las guirnaldas se encienden durante el regreso de la luz.
- En el acto 4, revisá los banderines, el globo, el pato y la tapa del conducto. El atajo sigue reservado a Constantino.
- En el acto 5, comprobá los dos caminos entre las entradas del sótano y el botín, pasando junto al banco de trabajo y las barricas.
- En el acto 6, pasá cerca del caballito del altillo. El balanceo recibe un impulso al entrar en su radio y se amortigua hasta el reposo.

## Menú y cuaderno

Las ilustraciones de [inicio](../game/assets/ui/menu/main_menu_plate.png) y [habilidades](../game/assets/ui/menu/notebook_plate.png) se usan como fondos. Los rótulos traducibles, las marcas de selección, los candados y los indicadores de mando se dibujan encima. Si cambia el arte, probá el encuadre a 1280 × 720, el foco con cruceta y el área de clic con mouse. Verificá que la tilde del tutorial cambie al activarlo y que se pueda llegar a las dos ramas de habilidades desde los atributos.

## Repositorios revisados

| Herramientas | Aplicación en esta versión |
|---|---|
| [Krita](https://krita.org/en/features/), [OpenToonz](https://github.com/opentoonz/opentoonz), [Pencil2D](https://github.com/pencil2d/pencil) y [Synfig](https://github.com/synfig/synfig) | Son opciones para ilustrar o animar cuadros. Godot ya compone las viñetas y permite cambiar los textos durante el juego. |
| [Friction](https://github.com/friction2d/friction) y [Natron](https://github.com/NatronGitHub/Natron) | Los reservaría para piezas de video. Para revisar las acciones interesa capturar las animaciones reales del motor. |
| [Effekseer](https://github.com/effekseer/Effekseer) y [OpenVDB](https://github.com/AcademySoftwareFoundation/openvdb) | [Effekseer genera nueve animaciones](effekseer/README.md). Godot conserva las colisiones y el movimiento de las piezas. |
| [MoonRay](https://github.com/OpenMoonRay/openmoonray) y [FreeMoCap](https://github.com/freemocap/freemocap) | El render externo y la captura de actores quedan fuera de esta prueba. El agarre se adapta a la posición de cada silla en tiempo real. |
| [Theatre.js](https://github.com/theatre-js/theatre) y [SVG.js](https://github.com/svgdotjs/svg.js) | Posibles herramientas para una presentación web del plano. El juego usa la interfaz de Godot. |
| [ozz-animation](https://github.com/guillaumeblanc/ozz-animation), [meshoptimizer](https://github.com/zeux/meshoptimizer) y [Hunyuan3D](https://github.com/Tencent-Hunyuan/Hunyuan3D-2) | Se priorizaron el esqueleto existente y los muebles a medida. Antes de sumar otra biblioteca para animar u optimizar, corresponde medir el coste de la escena completa. |

No se agregó ninguna de estas dependencias para ejecutar el prototipo. Las [pruebas de integración](09-acto-1-y-defensa.md#prueba-automatizada) incluyen entradas simuladas. El ajuste fino de la dificultad y la comodidad con dos mandos requieren partidas de personas.
