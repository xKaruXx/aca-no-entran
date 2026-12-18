# Rendimiento de las campañas de ¡Acá no entran! en 720p

Medición histórica. Ver la [revisión del prólogo y las campañas en 1080p](16-pruebas-1080p.md).

## Recorrido medido

Se usó Godot 4.7.1 con Vulkan Forward+ en una GeForce RTX 4060 Ti. La ventana tenía 1280 × 720 píxeles y se desactivaron VSync y el límite de cuadros. Se ejecutó una campaña a la vez con el reloj normal, render activo, salida de audio Dummy y perfiles locales de prueba. Las dos partidas empezaron con el prólogo y siguieron los 19 pasos del tutorial. La dificultad fue Banda del barrio, la semilla 7615 y la estrategia del piloto `player`.

Los controles son mandos virtuales. El piloto lee el estado de la escena, decide el destino y manda ejes y botones. Los tiempos de las oleadas, las entradas, el botín y las condiciones de victoria y derrota son los del juego. Las partidas sirven para comprobar el recorrido y observar los tiempos de cuadro. Las decisiones y los reflejos del piloto no permiten deducir la dificultad para jugadores humanos. También hubo pruebas de lógica sin GPU en la misma PC.

Cada fila incluye preparación, asedio y limpieza cuando corresponde. La primera preparación incluye la guía. Se cuentan los intervalos entre señales `frame_post_draw` y se dividen los fotogramas por el tiempo de pared. P99 indica la duración en milisegundos que no superó el 99 % de los cuadros. La columna de pantalla dividida sólo incluye los períodos con dos vistas independientes. Un guion indica que ambos hermanos usaron la misma vista durante todo el intento. Los robos figuran como cantidad perdida sobre el límite que termina el acto.

Se ganaron los seis actos en ambos modos. En solitario hicieron falta dos reintentos y en local se completaron los seis al primer intento. El promedio global se pondera por duración e incluye las derrotas. No se incluye el prólogo, el epílogo ni el tiempo de carga entre actos.

| Modo | Tiempo de juego | Cuadros | FPS | FPS en asedio | Cuadros >50 ms |
|---|---:|---:|---:|---:|---:|
| Solitario | 22:38 | 139.387 | 102,6 | 98,4 | 6 |
| Cooperativo local | 14:21 | 118.906 | 138,2 | 130,6 | 7 |

| Modo | Acto | Intento | Tiempo | FPS | P99 (ms) | FPS en defensa | FPS dividida | Cuadros >50 ms | Robos | Resultado |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| Solo | 1 | 1 | 2:10 | 171,3 | 10,3 | 166,7 | — | 5 | 0/1 | Victoria |
| Solo | 2 | 1 | 1:58 | 112,1 | 14,4 | 107,0 | — | 0 | 0/2 | Victoria |
| Solo | 3 | 1 | 2:14 | 94,5 | 16,7 | 84,2 | — | 0 | 0/2 | Victoria |
| Solo | 4 | 1 | 2:48 | 96,5 | 16,5 | 97,7 | — | 0 | 2/3 | Victoria |
| Solo | 5 | 1 | 3:06 | 94,1 | 15,6 | 91,9 | — | 1 | 3/3 | Derrota |
| Solo | 5 | 2 | 3:19 | 98,2 | 16,8 | 104,6 | — | 0 | 2/3 | Victoria |
| Solo | 6 | 1 | 3:13 | 89,8 | 18,2 | 87,8 | — | 0 | 3/3 | Derrota |
| Solo | 6 | 2 | 3:51 | 89,5 | 18,4 | 90,3 | — | 0 | 1/3 | Victoria |
| Local | 1 | 1 | 1:57 | 195,9 | 10,7 | 144,1 | — | 6 | 0/1 | Victoria |
| Local | 2 | 1 | 1:47 | 134,2 | 12,4 | 129,9 | — | 0 | 0/2 | Victoria |
| Local | 3 | 1 | 2:02 | 118,0 | 14,0 | 112,5 | — | 0 | 1/2 | Victoria |
| Local | 4 | 1 | 2:24 | 120,0 | 15,2 | 114,3 | 88,3 | 0 | 2/3 | Victoria |
| Local | 5 | 1 | 2:50 | 124,4 | 15,5 | 118,4 | 94,9 | 1 | 1/3 | Victoria |
| Local | 6 | 1 | 3:20 | 143,8 | 12,7 | 157,4 | 127,8 | 0 | 2/3 | Victoria |

Los gemelos compartieron cámara la mayor parte del tiempo. Los períodos separados en los últimos tres actos sumaron unos 11 segundos y 1.083 cuadros a 101,4 FPS. Por eso, para evaluar el costo de la pantalla dividida se repitieron encuadres controlados. Las dos rutas de juego y la carga de enemigos fueron diferentes. Estos promedios no implican que sumar un segundo jugador mejore el rendimiento.

Las campañas se midieron en una copia con texturas de distribución, los dos visores de medio ancho y la primera corrección de manos y reacciones. A partir de sus registros se ajustaron la generación de caras, el prólogo, el audio y la carga del próximo ladrón. También se afinaron los contactos de las manos y la postura al levantar el joyero y se corrigió la ruta del compañero alrededor de la maceta y el perchero. Los cambios posteriores se verificaron con las pruebas de regresión y las comparaciones de paquetes que se detallan a continuación.

## Cambios de rendimiento

- Las dos cámaras de cooperativo dibujan media pantalla cada una cuando los hermanos se separan. La cámara de la ventana sigue disponible para orientar los controles y proyectar las etiquetas. Al reunirse se ocultan los dos visores y se recupera la cámara única.
- Durante las viñetas de introducción y cierre se dibuja el escenario de la historieta y se suspende el render 3D de la casa que queda detrás. La trama de puntos usa una malla compartida.
- Los cálculos de distancias y máscaras de la cara se comparten entre expresiones al construir las mallas. La comparación de los 71 gestos de la familia y los ladrones dio los mismos datos de vértices, normales, pesos y formas. Crear las expresiones en la prueba conjunta llevó 267 ms frente a 588 ms antes.
- El director pide en segundo plano sólo el modelo del próximo ladrón. La cuenta regresiva sigue controlando el instante en que entra, se crea su comportamiento y se enciende la linterna. Al salir se libera la solicitud pendiente.
- Los once efectos de trampas y aterrizajes se preparan fuera de Godot y se cargan al iniciar, como parte del [banco de efectos](sonido/README.md). El juego reutiliza hasta 16 reproductores para los sonidos puntuales de la casa. Las bolitas y gotas comparten la geometría del vidrio y las redes comparten las mallas de los nudos y cuerdas. La simulación de cada trampa conserva sus propios datos.

## Comparación de las dos exportaciones de Windows

En el acto 6 se midió la misma escena durante cinco segundos por encuadre, después de 1,8 segundos de estabilización. Se mantuvieron las luces, la resolución y el antialiasing. Cada ejecución abrió su propio perfil. El paquete de referencia fue la primera exportación liviana, de 117,19 MiB. La exportación utilizada para la comparación ocupa 117,20 MiB sin motor. El ajuste posterior de postura se verificó en Godot con capturas y mediciones de los siete modelos.

| Vista del acto 6 | FPS antes | FPS después | Llamadas de dibujo antes | Llamadas de dibujo después | P99 antes | P99 después |
|---|---:|---:|---:|---:|---:|---:|
| Una cámara | 136,47 | 136,41 | 3.302 | 3.302 | 9,99 ms | 10,38 ms |
| Dos pisos, a oscuras | 118,17 | 148,77 | 4.037 | 3.128 | 13,13 ms | 9,58 ms |
| Dos pisos, con luz | 75,26 | 89,64 | 8.155 | 6.603 | 19,38 ms | 13,86 ms |

La diferencia en solitario es mínima. El costo de la pantalla dividida se redujo porque la mitad izquierda ya no dibuja el sector oculto por el jugador de la derecha.

En una prueba adicional se reprodujeron las seis viñetas con el reloj normal y VSync desactivado. El prólogo pasó de 30,0 a 471,7 FPS de render en esta PC. La duración se mantuvo en unos 55 segundos. La cifra es la frecuencia de dibujo sin límite de pantalla, no la frecuencia de actualización del monitor ni la de la física. El P99 bajó de 45,15 a 3,88 ms. Persiste una pausa breve al pasar a la escena de la calle. El peor cuadro de transición bajó de 249 a 195 ms.

En ese ensayo separado se usó la opción de iniciar la oleada al terminar el prólogo sin tutorial. El cuadro en que aparece el primer novato bajó de 116,8 a 74,3 ms y el del segundo pasó de 20,3 a 13,8 ms. Las campañas completas de la tabla sí esperaron la llegada normal y se midieron con el tutorial habilitado.

## Verificación de la integración

Se ejecutaron las 53 escenas de comprobación del proyecto, con `house_check` tanto en solitario como en cooperativo. Las 54 ejecuciones terminaron sin fallos. Aparte, se comprobaron los [agarres visibles](14-paquete-y-agarres.md) y el exportador verificó 72 condiciones en el PCK. Estas pruebas pueden usar un paso fijo de simulación y no forman parte de las mediciones de FPS.

## Cómo repetirlo

Desde la raíz, con Python 3.9 o posterior y la consola de Godot. El primer comando crea una carpeta nueva para los registros y una copia temporal con los ajustes de textura de distribución. El segundo compara tres vistas controladas del acto 6 en un PCK exportado. Conviene ejecutar la prueba de vistas una vez por paquete a comparar, con el mismo equipo, resolución y controladores.

```powershell
python design/medir_campana.py build/partidas --resolution 1280x720 --godot "C:/Godot/Godot_v4.7.1-stable_win64_console.exe"
godot --main-pack build/Aca-no-entran.pck --disable-vsync --audio-driver Dummy --resolution 1280x720 --script "$PWD/design/medir_vistas.gd"
```

El registro de cada intento comienza con `SUMMARY`. Incluye el tiempo de cada fase, los fotogramas, los microsegundos medidos y los cuadros de más de 50 ms. Se permiten dos reintentos tras una derrota. El piloto y los scripts de medición quedan fuera del PCK.
