# Prólogo, gestos y objetos de la casa

## Cómo revisar el resultado

Desde el menú elegí el Acto 1. Las seis viñetas cubren la despedida, la partida de los padres, el apagón, los teléfonos, la camioneta y el pacto de los hermanos. Se basan en la [historia](01-historia-y-mundo.md). Duran unos 51 segundos en total. Se puede avanzar con A, Enter, Espacio o clic, y saltar con B, Inicio, Esc o el botón en pantalla. Reintentar desde los resultados va directo a la preparación.

Las seis viñetas se animan en Godot. El [arte original](../game/assets/ui/prologo.png) queda como referencia de composición. El [cómic](../game/scripts/ui/comic_prologue.gd) monta un [mundo 3D independiente](../game/scripts/ui/prologue_stage.gd) por toma y dibuja encima los diálogos, los horarios y los botones. Conserva las claves `PRO_LINE_00` a `PRO_LINE_11` de [translations.csv](../game/localization/translations.csv). El motor del auto y el relé se oyen desde el barrio. El [aullido, el aviso del celular y el interruptor](../game/scripts/ui/prologue_sound.gd) siguen a los personajes y terminan al cambiar de viñeta.

| Hora | Duración | Qué mirar |
|---|---|---|
| 20:30 | 8,5 s | Mamá y papá se despiden en la entrada. Constantino responde al saludo. |
| 20:31 | 11,05 s | Mamá y papá abren, suben y cierran las puertas. Se despiden por la luneta. Los gemelos se vuelven hacia Tiimo en la ventana. |
| 20:36 | 4,8 s | Se apagan la lámpara y las ventanas de los vecinos. Los chicos se sobresaltan y Tiimo se apoya en la puerta. |
| 20:38 | 5,5 s | Máximo baja el auricular y Constantino revisa el celular. Los dos escuchan algo afuera. |
| 20:42 | 15,65 s | Frena la camioneta sin luces. Después de hablar, los novatos bajan, cierran y se acercan al porche. |
| 20:45 | 5 s | Máximo dibuja en su cuaderno, Constantino enciende la linterna y Tiimo se suma al pacto. |

Los tiempos de respuesta y la dirección de las últimas cinco tomas están en [prologue_story.gd](../game/scripts/ui/prologue_story.gd). La [escena de los teléfonos](../game/scripts/characters/prologue_phones.gd) y el [pacto](../game/scripts/characters/prologue_pact.gd) guían las manos desde los objetos. [Tiimo](../game/scripts/characters/prologue_tiimo.gd) usa sus huesos sin activar la IA de la partida.

Ejecutá `godot --headless --fixed-fps 60 --path game res://scenes/tests/prologue_check.tscn` para reproducir el prólogo de corrido. Comprueba la liberación de cada toma, los cambios de luz, la apertura y el cierre de las cuatro puertas, la distancia entre dedos y manijas, la caminata al porche y el paso único a preparación. Para probar el avance con los dos mandos simulados usá `pads_check.tscn` en la misma carpeta.

## Despedida en la entrada

La [cámara de los gemelos](../game/scripts/ui/family_farewell.gd) comparte el reloj de la viñeta. El [recibidor](../game/scripts/world/farewell_hall.gd) tiene su propio mundo, que se libera al avanzar o saltar. Los [gestos](../game/scripts/characters/farewell_pose.gd) se aplican después de los clips. Las caras siguen los turnos del diálogo y parpadean de forma independiente.

| Original | Esqueleto al importar con el mapa Mixamo | Movimiento |
|---|---|---|
| [Mamá](mama.glb) | `Armature/Skeleton3D` | Usa su clip `agree` y pasa a reposo cuando habla papá. |
| [Papá](papa.glb) | `Node/node_0/Armature/Skeleton3D` | El archivo viene sin clips. Usa `Idle` e `Idle_Talking` de la biblioteca del juego. |

Los dos archivos se copian con el mismo nombre a `game/assets/models/characters/` al ejecutar el taller de Blender. Para probar el cambio de turno, el avance con A y el salto con Esc, ejecutá `godot --headless --fixed-fps 60 --path game res://scenes/tests/house_check.tscn`.

## Calle y vehículos

El prólogo usa el [familiar rojo](vehiculos/Familiar.blend) y el [furgón de los novatos](vehiculos/Furgon.blend). En Blender, los fotogramas 1 a 4 cambian la cámara entre el frente, el tablero, el equipaje o la carga y la parte trasera. Desde el fotograma 5 hasta el 68 se ve el giro de las puertas. Para inspeccionarlas abiertas, andá al fotograma 29. Los mapas de 2048 × 2048 están dentro de cada archivo. La colección Estudio contiene las luces y las cámaras de revisión.

- El [familiar](vestir_familiar.py) parte de [la versión con pintura](auto_familia%20%281%29.glb). Recorta el parabrisas, seis ventanillas y la luneta sobre la malla original. El [interior](interior_familia.py) incluye las dos filas de asientos, instrumental, paneles, volante a la izquierda y equipaje.
- El [furgón](vestir_furgon.py) conserva los mapas de color, normales y rugosidad con metalicidad de [la versión con texturas](rusty%20van%203d%20model.glb). El parabrisas curvo permite ver el gesto del acompañante. Detrás de las butacas hay una zona de carga con cajas, rejillas, mantas y correas.

Para reconstruir los GLB y crear copias editables con Blender 5.2, ejecutá desde la raíz los siguientes comandos. Elegí una carpeta de salida nueva para conservar tus cambios manuales en los archivos de Blender. La reconstrucción vuelve a escribir los GLB de `game/assets/models/props`.

```sh
blender -b --factory-startup --python-exit-code 1 -P design/taller_vehiculos.py -- salida
godot --headless --path game --import
godot --headless --path game --fixed-fps 60 res://scenes/tests/prologue_check.tscn
```

Para exportar cambios manuales, volvé al fotograma 1 y seleccioná las mallas y los nodos vacíos del vehículo sin la colección Estudio y exportá a `auto_familia.glb` o `furgon_novatos.glb` con Y hacia arriba, sin animaciones. Conservá los orígenes de las cuatro ruedas y el material `Cristal`. [La calle](../game/scripts/world/prologue_street.gd) separa las ruedas de la suspensión, las hace girar según el recorrido y aplica [reflejos del cielo](../game/shaders/vehicle_glass.gdshader) a los vidrios. Los ocupantes mantienen sus esqueletos y ajustan el agarre al volante de cada vehículo.

Cada puerta gira sobre su bisagra y arrastra su ventanilla, espejo y forro. Conservá las ramas `PuertaNegX` y `PuertaPosX` con los marcadores `Tirador` y `Agarre`. El [pasajero](../game/scripts/characters/vehicle_passenger.gd) combina los clips de marcha y reposo con cinemática inversa de dos huesos. Sigue la manija con la mano y levanta cada tobillo en un arco independiente. El suelo de la toma es plano en las coordenadas del vehículo. Los objetivos de apoyo usan ese plano y el umbral del modelo.

Las acciones de la [calle](../game/scripts/world/prologue_street.gd) ocupan el ancho del cómic. La apertura, el portazo y las pisadas [se oyen al mover la puerta o apoyar el pie](../game/scripts/ui/vehicle_foley.gd). Los novatos terminan en el camino de la [entrada de la casa](../game/scripts/world/prologue_entrance.gd), antes del primer escalón. Este recorrido es parte de la cinemática y queda separado de la IA y del tiempo de preparación.

El [modelo de la cuadra](prologue_street.py) sigue aportando las fachadas y el auto que pasa durante la partida.

Los modelos estacionados se copian sin reexportar desde [el compacto](car%203d%20model.glb) y [la minivan](compact%20minivan%203d%20model.glb) a `game/assets/models/props/barrio_compacto.glb` y `barrio_minivan.glb`. El [barrio](../game/scripts/world/neighborhood_car.gd) y el garaje los usan con distintas pinturas. El auto que pasa durante la partida usa la carrocería animada con una pintura azul y los faros encendidos.

## Personajes

La banda tiene siete modelos para seis arquetipos. Los tres últimos vienen de Tripo, con su propia malla, esqueleto de 55 huesos y mapas de albedo, normales y rugosidad con metalicidad a 2048 × 2048. Las escalas compensan el tamaño de cada archivo en reposo.

| Personaje | Original de Tripo | Modelo en Godot | Altura aproximada |
|---|---|---|---|
| Acróbata | [ladron_ninja.glb](ladron_ninja.glb) | [ladron_acrobata.glb](../game/assets/models/characters/ladron_acrobata.glb) | 1,78 m |
| Cerebro | [ladron_trampero.glb](ladron_trampero.glb) | [ladron_cerebro.glb](../game/assets/models/characters/ladron_cerebro.glb) | 1,72 m |
| Jefe | [ladron_jefe.glb](ladron_jefe.glb) | [ladron_jefe.glb](../game/assets/models/characters/ladron_jefe.glb) | 1,80 m |

Para sincronizar los originales y regenerar el vestuario de los otros personajes, ejecutá desde la raíz `blender -b --factory-startup --python-exit-code 1 -P design/elenco_blender.py` y después `godot --headless --path game --import`. El [taller](elenco_blender.py) copia los GLB sin reexportarlos. Hacé los cambios de esos tres personajes en los originales de `design/`. La variable opcional `ANE_BLEND_DIR` permite conservar una escena editable de los accesorios en una carpeta existente.

Los tres importadores usan el [mapa de huesos Mixamo](../game/assets/retarget/mixamo_bone_map.tres) sobre `Node/node_0/Armature/Skeleton3D`. Si se cambia de exportador, revisá esa ruta antes de probar la marcha. Los gestos se ajustan en el espacio de reposo de cada cara, con menos deformación en los anteojos y el sombrero. Los novatos conservan el gorro original de cada modelo y el cuello libre. El segundo lleva una riñonera. El Grandote, el del Fiambre, Tiimo y los gemelos usan [accesorios](../game/scripts/characters/wardrobe.gd) sujetos a sus huesos. El [importador del vestuario](../game/scripts/characters/import_gouache.gd) lee el color de sus vértices.

Para comprobar los cambios de ritmo, el apoyo de pies y la mano de la linterna sobre piso plano, ejecutá `godot --headless --fixed-fps 60 --path game res://scenes/tests/thief_stride_check.tscn`. Para las interacciones usá `godot --headless --fixed-fps 60 --path game res://scenes/tests/thief_motion_check.tscn`. Completá la revisión mirando en movimiento las costuras, los contactos y las expresiones. Los controles de posición por sí solos no detectan todas las intersecciones de la ropa.

La [capa de gestos](../game/scripts/characters/facial_performance.gd) construye una malla por modelo con cinco expresiones mezclables. Cada instancia controla cuánto usa de cada expresión y cuándo parpadea. La boca auxiliar sigue la cabeza. La calibración de ojos, cejas y labios depende de las proporciones de cada cara.

- Probá el chamuyo de Constantino de frente. Inclina la cabeza, levanta la mano y hace una mueca. El susto de Máximo aumenta con el miedo. El esfuerzo al levantar peso y la concentración son más sutiles.
- El [modificador de brazos](../game/scripts/characters/humanoid_overlay_modifier.gd) calcula un objetivo por mano sobre los bordes del asiento. La silla física queda reservada hasta que termina el levantamiento. Una interrupción libera la silla.
- El tutorial usa solo los dos novatos. Observá cómo apoyan las manos en el marco y las sueltan al pasar. Al guardar el botín apagan la linterna, levantan el bulto y se lo cargan al hombro. Reaccionan a los bloques tratando de equilibrarse, a la alarma levantando las manos, a la harina cubriéndose y a la red forcejeando. El primer novato y el del Fiambre necesitan la corrección de silueta de los brazos en la importación porque su postura de referencia es en A.
- Tiimo usa su propio esqueleto. Gira antes de avanzar, ajusta el trote al desplazamiento y ladea la cabeza al escuchar el llamado. Para ir a otro piso busca el descanso adecuado en cada planta.

Si se incorporan primeros planos con diálogo hablado, conviene trabajar párpados, labios y mandíbula en Blender antes de animar fonemas. El cómic actual usa texto. No hace falta sustituir todos los cuerpos para mejorar una cara.

## Contacto de manos

La animación base sigue marcando el paso, el peso y la postura. Para los once personajes humanos, [ArticulatedHand](../game/scripts/characters/articulated_hand.gd) mide las dos palmas y las quince articulaciones de cada mano en reposo. El modificador del esqueleto resuelve hombro y codo, reparte la rotación entre antebrazo y muñeca y cierra los dedos con un pequeño desfase. El pulgar se opone al índice. La pinza usa la posición de las dos falanges distales.

[FingerPhysics](../game/scripts/characters/finger_physics.gd) ajusta la pose de cada mano activa con quince cápsulas, tres por dedo. Las puntas se estiman a partir del último segmento del rig. [GripSpace](../game/scripts/characters/grip_space.gd) consulta a Jolt en un espacio aislado, con las piezas ya en su posición de este cuadro. El margen adicional de 12 mm sirve para detectar separaciones y se descuenta de cada medición. La corrección flexiona cada dedo y ajusta el brazo dentro de su alcance. En la linterna se desplaza el mango para conservar la puntería. Las consultas no empujan al personaje ni activan trampas.

Para cada agarre físico, definí `solid` con [GripSolid](../game/scripts/characters/grip_solid.gd). Usá una esfera para un pomo, una cápsula para una barra o una caja para una superficie plana. Las dimensiones de la caja corresponden a su tamaño completo antes de aplicar la escala. En `obstacles` se pueden incluir piezas vecinas, por ejemplo la tapa del joyero. Los dedos se apartan de esos obstáculos y buscan el contacto con la pieza principal. Estas formas aproximan las superficies visibles. Al cambiar un modelo hay que cotejar el contacto en primer plano.

Cada acción entrega un diccionario `contacts` con las claves `Left` y `Right` que necesite. `target` es el punto de contacto en el mundo, `axis` indica el eje del mango, `normal` apunta a la superficie y `weight` controla el acercamiento y la suelta. Si solo cambia la expresión de los dedos, se puede omitir `target`. Los apoyos en la cara también pueden seguir un hueso después de animar el torso. Para sumar un objeto, calculá su contacto después de mover la pieza en `update_use`. Al cancelar, devolvé la pieza y liberá la reserva del jugador.

- En la entrada, los ladrones giran el pomo o abren las hojas del ventanal. Los gemelos alcanzan las manivelas desde el interior, cierran y traban. La puerta del garaje y la del balcón se deslizan para salvar los muebles. Comprobá ambos lados de la hoja y la cancelación a mitad del recorrido.
- En el living, probá la silla, la mochila, la radio y el control remoto con los dos hermanos. En Blender, `PilaControl` y `Galletita` son piezas independientes con el origen en el agarre. En el hiperfoco, Máximo apoya el lápiz sobre el plano de la hoja. Al rescatar al hermano sostiene una vuelta de cuerda mientras afloja la siguiente.
- En las seis trampas, [TrapContacts](../game/scripts/characters/trap_contacts.gd) mueve las piezas de montaje y entrega sus apoyos. [ThiefMotion](../game/scripts/enemies/thief_motion.gd) toma los apoyos del botín, las aberturas, el asiento y la simulación de la red.
- En el prólogo, revisá el saludo, la manija exterior y el tirador interior de cada vehículo, el volante, el celular, el auricular y el pacto final.

Ejecutá `godot --headless --path game --fixed-fps 60 res://scenes/tests/hand_contacts_check.tscn` para comprobar dedos, continuidad de las muñecas, agarres, interrupciones, dibujo y rescate. La prueba contrasta las consultas físicas con muestras geométricas de cada falange. Las escenas `act1_check`, `traps_check`, `thief_motion_check`, `thief_stride_check` y `prologue_check` cubren los recorridos en contexto. Las mediciones se hacen durante la modificación del esqueleto porque Godot restaura la pose original al final del cuadro. En la mano, `physics.gap` mide la distancia firmada a la pieza principal en metros, `depth` incluye la penetración en los obstáculos y `touching` cuenta los dedos a menos de 3 mm de la pieza.

## Muebles

El [generador de Blender](muebles_blender.py) exporta [hogar.glb](../game/assets/models/props/hogar.glb). Se puede regenerar desde la raíz con `blender --background --factory-startup --python-exit-code 1 --python design/muebles_blender.py`. La exportación se probó con Blender 5.2.3. Godot importa la biblioteca y [comparte las mallas](../game/scripts/world/home_furniture.gd) entre instancias. Las maderas y los tejidos reciben acabados de veta y trama. Los colores se exportan desde la entrada Base Color de cada material.

La biblioteca tiene 170 mallas con nombre, incluidas las de la galletita y la pila del control. Cada planta conectada muestra un solo tramo con barandas torneadas y alfombra bordó. El sótano y el hall muestran el ascenso. En la planta alta y el altillo se recorta el piso, se rodea el hueco con una baranda y se ve la bajada. El personaje sigue los peldaños antes del cambio de planta al bajar hacia el hall.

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
