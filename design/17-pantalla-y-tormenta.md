# Pantalla, tormenta y trampa de charco

## Cómo jugar

En el menú del cuaderno, **Ajustes** abre el panel **Pantalla y sonido**. Ofrece los tamaños que caben en el escritorio y una opción de pantalla completa a resolución nativa. Se puede navegar con ambos mandos, teclado o mouse. A acepta, B vuelve. F11 alterna entre pantalla completa y ventana y conserva el tamaño de ventana siempre que entre en el área útil. La resolución elegida dura la sesión. No modifica las partidas, los ajustes del monitor ni la resolución de arranque.

La fila **Efectos** regula el volumen de la casa, la calle y los menús en intervalos del 5 %. Las flechas, la cruceta o el stick ajustan el nivel. A o Enter alternan entre silencio y el volumen previo. El altavoz también se puede pulsar con el mouse. Este valor se guarda entre sesiones y deja las voces del prólogo en su propio canal. Ver [efectos y fuentes](sonido/README.md).

Los actos 1 y 2 quedan secos. En los actos 3 a 5 hay un 50 % de probabilidad de tormenta al comenzar cada preparación. El acto final comienza con lluvia. Si hay tormenta, el primer chaparrón dura entre 26 y 43 segundos y se intercalan pausas secas de 10 a 21 segundos con chaparrones de 24 a 42 segundos. La oleada conserva el estado de la preparación. El cuaderno detiene el reloj.

- La lluvia queda afuera. Cada cámara ortográfica recorta las gotas que se superpondrían con el interior de la planta baja en la vista sin techo. El ventanal conserva la vista en perspectiva.
- Cuando un ladrón completa el cruce de entrada con lluvia deja un charco junto al umbral durante 28 segundos. Otra entrada por el mismo lugar renueva el agua sin duplicar la trampa. El cruce de salida no crea otro charco. Las huellas húmedas son un rastro aparte.
- Acercate y usá **Interacción**. El indicador muestra el botón del dispositivo activo. Completar el armado cuesta 20 puntos de batería de la linterna del personaje. Constantino tarda 0,74 s y Máximo 1,12 s. Sólo puede armar un hermano por vez. Una interrupción libera la reserva sin gasto.
- Una vez armado, el charco dura hasta 28 segundos. El primer ladrón que lo pisa recibe una descarga de caricatura. Pierde 36 puntos base de moral y queda aturdido 1,8 s. Si llevaba a un gemelo lo suelta. Si cargaba el botín lo devuelve y se retira después del gesto.
- La pose abre los brazos, flexiona las piernas y acompaña el salto. El dibujo sigue el esqueleto de cada modelo. La calavera usa el centro y el ancho medidos para las manos que se tapan los oídos. Un solo destello queda limitado al cuerpo y el charco.

## Rendimiento del acto 6

Windows, GeForce RTX 4060 Ti y Godot 4.7.1 con Vulkan Forward+. Se usó el mismo paquete exportado en cada proceso. El render 3D estuvo al 100 %, con audio Dummy, VSync desactivado y FPS sin límite. El monitor era 1920 × 1080. Para los formatos mayores se midió el búfer real renderizado en ventana, sin cambiar el modo físico del monitor.

Se comparan cuatro encuadres durante la preparación con lluvia constante y sin relámpagos. Se dejan 1,8 s de estabilización y se miden 5 s de tiempo real por vista. Después de cada intervalo se comprueban los píxeles de la salida y, al separar a los hermanos, los de ambas cámaras. Las tomas de pantalla quedan fuera de los intervalos medidos. Son muestras controladas de la misma escena, distintas de las [campañas completas a 1080p](16-pruebas-1080p.md).

| Resolución | Solo | 2P juntos | 2P separados | 2P separados con luz | P99 con luz (ms) |
|---|---:|---:|---:|---:|---:|
| 960 × 540 | 114,0 | 137,0 | 134,9 | 82,2 | 16,03 |
| 1024 × 768 | 116,5 | 156,5 | 124,4 | 80,1 | 17,06 |
| 1280 × 720 | 111,2 | 143,4 | 134,0 | 76,2 | 19,50 |
| 1280 × 800 | 125,2 | 159,1 | 134,0 | 81,0 | 17,04 |
| 1366 × 768 | 117,6 | 145,0 | 114,7 | 82,5 | 15,43 |
| 1600 × 900 | 117,2 | 136,1 | 121,3 | 71,9 | 22,85 |
| 1680 × 1050 | 115,4 | 150,4 | 126,4 | 77,3 | 17,73 |
| 1920 × 1080 | 115,0 | 140,3 | 125,1 | 81,2 | 16,10 |
| 1920 × 1200 | 110,9 | 144,6 | 119,0 | 82,1 | 16,40 |
| 2560 × 1080 | 103,9 | 134,4 | 115,9 | 77,3 | 16,12 |
| 2560 × 1440 | 115,6 | 123,3 | 122,2 | 79,8 | 17,03 |
| 2560 × 1600 | 111,4 | 148,3 | 124,7 | 78,7 | 17,91 |
| 3440 × 1440 | 98,8 | 131,1 | 118,5 | 74,5 | 19,04 |
| 3840 × 2160 | 97,4 | 96,2 | 108,4 | 70,1 | 18,86 |

Las cuatro columnas de modos indican FPS promedio. El P99 indica el tiempo que no superó el 99 % de los cuadros de la última vista. La relación de aspecto cambia la porción de la casa visible y la carga de dibujo. Hay variabilidad entre pasadas. Se repitió la medición a 1080p sin pruebas de lógica simultáneas.

## Tutorial y detergente

El material del detergente, el vidrio de las gotas y los efectos de impacto se preparan durante la carga. El agua de cada trampa conserva sus parámetros propios. Los objetos portátiles dejaron de instanciar la silla y su geometría anterior. El modelo de la silla se crea cuando se necesita.

Se repitió el primer acto completo en la revisión de trampas con la misma dificultad normal y semilla 7615 que en las campañas anteriores. Los dos recorridos terminaron en victoria e incluyeron el prólogo, los 19 pasos de la guía y la defensa con mandos virtuales en tiempo real. Se midió todo el paso de colocación y el primer cuarto de segundo tras activarse el detergente.

| Modo | Pico al colocar antes / después (ms) | Pico al activarse antes / después (ms) | FPS del acto |
|---|---:|---:|---:|
| Solitario | 111,07 / 27,57 | 121,01 / 28,31 | 176,5 |
| Cooperativo | 116,73 / 34,37 | 100,58 / 30,96 | 216,1 |

Quedó un intervalo superior a 50 ms por recorrido fuera de las dos acciones. El máximo del acto fue 81,17 ms en solitario y 75,87 ms en cooperativo. El primer acto se probó antes de integrar la tormenta y el selector. La tabla de resoluciones corresponde al paquete con esos cambios.

## Repetir la medición

Ejecutar desde la raíz con Python 3.9 o posterior y la consola de Godot. Usar carpetas de salida nuevas. El comparador generado en `comparar.html` necesita las subcarpetas con las imágenes. `vistas.csv` contiene además los tiempos máximos, cuadros de más de 50 ms y conteos de dibujo. Para medir sólo algunos tamaños, agregar por ejemplo `--resolutions 1280x720 1920x1080 2560x1440`.

```powershell
python design/medir_resoluciones.py build/Aca-no-entran.pck build/resoluciones --godot godot --captures
python design/medir_campana.py build/tutorial --resolution 1920x1080 --last-act 1
godot --path game --audio-driver Dummy --script "$PWD/design/validar_lluvia.gd"
godot --main-pack build/Aca-no-entran.pck --audio-driver Dummy --fixed-fps 60 --script "$PWD/design/validar_descarga.gd"
godot --headless --path game --fixed-fps 60 res://scenes/tests/puddle_check.tscn
godot --headless --path game --fixed-fps 60 res://scenes/tests/display_menu_check.tscn
```

El paso fijo se usa en las comprobaciones aisladas de poses y lógica. Las mediciones de rendimiento exigen render activo y reloj normal.
