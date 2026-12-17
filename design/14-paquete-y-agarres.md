# Paquete de Windows y ajuste de agarres

## Cómo generar el paquete liviano

Desde la raíz, con Python 3.9 o posterior y Godot 4.7.1 de consola. Cambiá la ruta del ejecutable por la de tu instalación.

```powershell
python design/exportar_ligero.py build/Aca-no-entran.pck --godot "C:/Godot/Godot_v4.7.1-stable_win64_console.exe"
```

La herramienta arma una copia temporal, importa los recursos, exporta y abre el PCK con un perfil de prueba. Reemplaza el archivo de salida solo al terminar las verificaciones. El PCK contiene los datos del juego y necesita el ejecutable de Godot. Para ejecutarlo, pasale al motor `--main-pack build/Aca-no-entran.pck`.

## Qué cambió

| Medida | Paquete anterior | Primera exportación liviana del 16 de diciembre |
|---|---:|---:|
| Paquete sin motor | 230,18 MiB | 117,19 MiB |
| Recursos empaquetados | 905 | 559 |
| Texturas externas importadas | 140,91 MiB | 53,46 MiB |
| Biblioteca de muebles importada | 29,59 MiB | 24,14 MiB |
| Triángulos de las 170 mallas de la casa | 1.362.008 | 1.109.308 |
| Triángulos del sillón | 66.792 | 48.092 |

En la exportación se conservan los mapas de color de hasta 2048 px para la familia, los novatos y los vehículos del prólogo. Los ladrones secundarios, los autos del fondo y los mapas de normales usan hasta 1024 px. Los mapas de rugosidad y metal usan hasta 512 px. El editor sigue teniendo los originales. El lápiz comparte la textura de Máximo. Tiimo usa solo la malla que tiene expresiones. La exportación verifica que las texturas coincidan byte a byte antes de compartirlas. Se excluyen las herramientas del editor y las escenas de prueba. Los seis idiomas se leen directamente del CSV.

En Blender se redujo el número de segmentos según el tamaño de los biseles, remaches y costuras. En Godot el catálogo de muebles usa las mallas importadas directamente. Para particularizar un objeto hay que usar un material por instancia sin modificar la malla compartida.

En cuatro capturas a 1280 × 720 de los actos 1 y 6, en 1P y 2P local, los contadores de texturas y búferes de Godot sumaron unos 98,56 MiB menos con Vulkan en una RTX 4060 Ti. La medición corresponde a esos encuadres. Las mediciones de las campañas están en [Rendimiento y partidas completas](15-rendimiento.md).

### Prueba del sillón

Se comparó el sillón con un modelo de Tripo obtenido de cuatro vistas del original y con una versión liviana de Blender. La propuesta de Tripo usó 10.466 triángulos, pero unificó el color de los almohadones, perdió las divisiones entre asientos y dentó la manta. Con el tapizado adaptado, el recurso de prueba comprimido con sus texturas ocupó 2.844.965 bytes. El original ocupó 1.496.096 y la optimización de Blender 1.033.880. Se conservó el diseño de Blender. Las dos entradas y salidas del escondite recorrieron la misma trayectoria en 684 pasos.

### Agarres

Se mantienen los esqueletos, las texturas y los pesos de las mallas actuales. Se ajustaron las posiciones y normales de las manos en Blender. Papá también acompaña el regreso al volante con una leve inclinación del tronco.

Las medidas comparan la superficie visible de los dedos con los sólidos del juego en cuadros de agarre activo. Las colisiones de las falanges se comprueban aparte. Los cuatro modelos de la familia pasaron de 720 a 1.062 muestras dentro de ±4 mm sobre 1.062. La mediana del error absoluto bajó de 2,88 a 0,56 mm y el máximo final fue 3,64 mm. El último ajuste se concentró en los meñiques de los padres y el pulgar de Constantino.

En los siete ladrones se revisó el alcance antes de sentar o alzar al gemelo y se siguió la torsión del torso al pasar la cuerda. Al guardar el joyero se apoyan ambas manos en los costados antes de levantarlo. Al cargar la bolsa la izquierda agarra la lazada lateral y la derecha sostiene la base. La posición de la mano en la puerta tiene en cuenta el espesor de los guantes.

La primera revisión de las manos, antes de corregir la postura frente a la tapa, dio estos resultados.

| Acción de los ladrones | Muestras visibles dentro de ±4 mm | Total |
|---|---:|---:|
| Sostener la linterna | 1.847 | 1.847 |
| Taparse los oídos | 770 | 770 |
| Accionar el picaporte | 112 | 112 |
| Alzar la bolsa por la lazada | 339 | 343 |
| Empujar la hoja de la puerta | 111 | 112 |
| Abrir la ventana | 1.628 | 1.677 |
| Alzar al gemelo | 364 | 392 |
| Trasladarlo | 722 | 742 |
| Pasar la cuerda de la silla | 332 | 364 |
| Sujetar el joyero durante el saqueo completo, dos recorridos | 8.484 | 8.484 |

El recorrido de las acciones individuales dio 7.314 de 7.465 muestras visibles dentro de ±4 mm. La mediana del error absoluto fue de 0,58 mm. El mayor desvío, de 11,3 mm, ocurrió al pasar la cuerda de la silla. Al repetir el atado con ambos gemelos, las cápsulas físicas quedaron en el margen en las 728 muestras. La malla del guante quedó en el margen en 663 de las 728.

El recorrido largo del joyero se midió por separado e incluye la llegada al banco. La prueba de la bolsa dio 343 de 343 contactos físicos válidos, con un desvío visible máximo de 4,38 mm. Una medición por vértices no garantiza la separación de todos los triángulos de la palma y de la ropa durante las transiciones.

### Separación de la cabeza y la tapa

En las primeras capturas las manos se apoyaban bien, pero los siete modelos metían la cabeza en el joyero. Se corrigieron la flexión de las piernas, la inclinación del pecho y el movimiento de las clavículas y el cuello mientras se eleva la caja. Cada novato tiene ahora su propia captura. La prueba de superficie comprueba la separación de los vértices vinculados a la cabeza, incluidos pelo y gorro, contra la base y la tapa. El margen mínimo observado fue de 12,12 mm en el Acróbata.

La prueba reproducible `validar_manos_ladrones.gd` pasó 928 comprobaciones. Recorre las acciones de los siete modelos, con una entrada al alzado desde los últimos 1,38 segundos de la acción. La comparación directa con la tabla anterior es limitada porque cambiaron las poses y los cuadros medidos. De 6.731 muestras visibles, 6.588 quedaron dentro de ±4 mm (97,9 %). La cuerda de la silla sigue dando el mayor desvío puntual, de 11,3 mm.

| Apoyo al llevarse el botín | Dentro de ±4 mm | Total | Desvío máximo |
|---|---:|---:|---:|
| Costados del joyero | 881 | 882 | 5,07 mm |
| Lazada de la bolsa | 363 | 371 | 7,47 mm |
| Base de la bolsa | 42 | 42 | 2,51 mm |

En un ensayo aparte desde el inicio del saqueo de 5,5 segundos, con el joyero girado 0,31 radianes y ambos brazos activos, las 4.242 mediciones de la superficie de los dedos quedaron dentro de ±4 mm. En siete cuadros, alguna de las cápsulas de las falanges excedió su tolerancia física de separación o penetración. Las medidas de superficie y colisión son independientes.

### Contactos con el contorno de cada guante

La revisión posterior utiliza muestras de la malla de los guantes en la pose de cada falange. El juego lee una tabla comprimida de 71.394 bytes. La genera `design/hornear_guantes.gd` a partir de los siete GLB y conserva los pesos de las articulaciones contiguas. El solucionador ajusta la muñeca y los dedos sólo cuando hace falta y puede reutilizar un apoyo estable en la linterna. En la prueba, el Jefe necesitó 40 ms más para llevar las manos a los oídos sin cruzar el ala del sombrero. Eso reduce en cuatro las muestras de apoyo activo respecto de la revisión anterior.

La prueba reforzada exige que cada muestra cumpla a la vez el margen visible de ±4 mm y los límites de las cápsulas de falange. Se verificaron 6.727 contactos y se cumplieron las 1.024 comprobaciones. La separación física máxima fue de 2,646 mm (límite de 3 mm) y la penetración máxima de 4,365 mm (límite de 5 mm). Son mediciones de poses ensayadas, no una garantía para cualquier orientación en partida.

| Acción | Muestras válidas / total | Mayor desvío visible |
|---|---:|---:|
| Linterna | 1.149 / 1.149 | 3,214 mm |
| Picaporte y hoja de la puerta | 224 / 224 | 3,393 mm |
| Ventana | 1.677 / 1.677 | 3,719 mm |
| Alarma | 822 / 822 | 3,168 mm |
| Levantar y trasladar al gemelo | 1.134 / 1.134 | 3,523 mm |
| Pasar la cuerda de la silla | 364 / 364 | 3,390 mm |
| Levantar el joyero | 882 / 882 | 3,219 mm |
| Lazada y base de la bolsa | 413 / 413 | 3,389 mm |
| Red, harina y pinza del fiambre | 62 / 62 | 3,872 mm |

La variante `--joyero` empieza al abrir la caja y recorre los 5,5 segundos del saqueo. Permitió detectar un desvío de 4,29 mm en el pulgar derecho del Fuerte que la entrada corta omitía. Se adelantó el apoyo de su segunda mano y se elevó 1 mm el objetivo de agarre. Las 4.248 muestras del joyero quedaron dentro del margen, con un desvío máximo de 3,183 mm y al menos 11,77 mm entre la cabeza y el joyero. En esta variante pasaron 10.093 de 10.093 contactos del recorrido completo, incluida la bolsa. Ambas variantes comparten acciones y sus totales se solapan.

Si cambian las mallas o los pesos de las manos, importar el proyecto y ejecutar desde la raíz la siguiente orden antes de repetir la validación. El exportador coteja los perfiles de ambas manos con los esqueletos incluidos en el paquete.

```powershell
godot --headless --path game --script "$PWD/design/hornear_guantes.gd"
```

Los scripts `ajustar_manos_familia.py` y `ajustar_manos_ladrones.py` regeneran las correcciones desde los GLB anteriores a esta revisión. Verifican las huellas de los originales para impedir un segundo ajuste acumulativo.

Las pruebas de superficie se ejecutan después de la importación. Usan un reloj de animación reproducible a 60 Hz y se mantienen fuera del paquete distribuido.

```powershell
godot --headless --path game --fixed-fps 60 --script "$PWD/design/validar_manos_familia.gd"
godot --headless --path game --fixed-fps 60 --script "$PWD/design/validar_manos_ladrones.gd"
godot --headless --path game --fixed-fps 60 --script "$PWD/design/validar_manos_ladrones.gd" -- --joyero
```

## Comprobaciones

El script `verificar_paquete.gd` comprueba las texturas, los seis idiomas y la preparación de los seis actos en ambos modos. La prueba de integración `house_check` recorre la progresión con controles simulados y verifica la llegada de cada modelo, la pantalla dividida, el epílogo y la vuelta a una única cámara. Para repetirla, ejecutar con Godot de consola desde la raíz.

```powershell
$env:ANE_ROUTE_PLAYERS = '1'
godot --headless --fixed-fps 60 --path game res://scenes/tests/house_check.tscn
$env:ANE_ROUTE_PLAYERS = '2'
godot --headless --fixed-fps 60 --path game res://scenes/tests/house_check.tscn
```

La alarma mantiene las manos en las orejas al girar la cabeza. El Fuerte y el Jefe conservan su resistencia a las bolitas. El primero se ríe y encoge los hombros, el segundo niega enojado. Si ya están reaccionando a otra trampa, las bolitas no interrumpen el gesto activo. La prueba `thief_motion_check` comprueba esas diferencias para que una reacción intencional no se confunda con un fallo del Novato.
