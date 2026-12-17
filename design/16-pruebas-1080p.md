# Las dos campañas en 1080p

Los seis actos se ganaron al primer intento en los dos modos. Ambos recorridos incluyeron el prólogo, los 19 pasos del tutorial, las esperas de preparación, los asedios y la limpieza. La simulación usó el reloj normal del juego, con `time_scale = 1` y sin adelantar la entrada de los ladrones. Se ejecutó una campaña por vez con un piloto automático y controles simulados. Esta prueba no evalúa mandos físicos.

## Equipo y medición

Godot 4.7.1, Vulkan Forward+, GeForce RTX 4060 Ti, salida de 1920 × 1080, VSync desactivado, FPS sin límite y audio Dummy. Se usaron perfiles aislados, dificultad normal (Banda del barrio), semilla 7615 y estrategia `player`. El piloto ejecutó una copia del proyecto con los ajustes de texturas de distribución. Se comprobó el tamaño del render y se midió el tiempo entre cuadros dibujados.

Los promedios se calculan dividiendo la cantidad de fotogramas por el tiempo total de preparación, asedio y limpieza. Se excluyen las cargas y las cinemáticas. El P99 indica el tiempo en el que se dibujó el 99 % de los cuadros. En la columna de robos figura el botín perdido sobre el límite para perder el nivel.

| Modo | Tiempo de juego | Cuadros | FPS medios | FPS en asedio | Cuadros de más de 50 ms |
|---|---:|---:|---:|---:|---:|
| Solitario | 16:39 | 108.469 | 108,6 | 96,0 | 7 |
| Cooperativo local | 15:03 | 135.325 | 149,9 | 140,3 | 4 |

| Modo | Acto | Intento | Tiempo | FPS | P99 (ms) | FPS en asedio | FPS con dos cámaras | >50 ms | Robos | Resultado |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 1P | 1 | 1 | 2:05 | 156,0 | 12,9 | 123,4 | — | 5 | 0/1 | Victoria |
| 1P | 2 | 1 | 1:46 | 129,3 | 12,3 | 135,4 | — | 0 | 0/2 | Victoria |
| 1P | 3 | 1 | 2:56 | 108,0 | 15,9 | 88,2 | — | 1 | 0/2 | Victoria |
| 1P | 4 | 1 | 2:44 | 88,7 | 17,9 | 80,9 | — | 0 | 2/3 | Victoria |
| 1P | 5 | 1 | 3:17 | 107,9 | 15,4 | 105,1 | — | 1 | 1/3 | Victoria |
| 1P | 6 | 1 | 3:51 | 88,4 | 19,6 | 84,4 | — | 0 | 2/3 | Victoria |
| 2P | 1 | 1 | 2:06 | 206,9 | 11,5 | 172,6 | — | 3 | 0/1 | Victoria |
| 2P | 2 | 1 | 1:44 | 150,4 | 15,2 | 139,4 | — | 0 | 0/2 | Victoria |
| 2P | 3 | 1 | 2:02 | 137,3 | 13,5 | 126,1 | — | 0 | 1/2 | Victoria |
| 2P | 4 | 1 | 2:56 | 136,4 | 14,6 | 136,9 | — | 0 | 1/3 | Victoria |
| 2P | 5 | 1 | 2:58 | 140,9 | 15,1 | 138,9 | 115,4 | 1 | 1/3 | Victoria |
| 2P | 6 | 1 | 3:17 | 141,1 | 14,9 | 140,3 | 101,0 | 0 | 2/3 | Victoria |

Los recorridos y los encuadres fueron distintos. En cooperativo la cámara fue compartida casi todo el tiempo. Durante los 6,30 s con dos cámaras en los actos 5 y 6 se midieron 666 cuadros, 105,8 FPS y un máximo de 24,88 ms por cuadro. El promedio de toda la campaña cooperativa es poco representativo de jugar con los hermanos separados.

## Prólogo

El primer cambio a la calle tardaba 124,94 ms en el paquete anterior a 1080p. Ahora el juego prepara los recursos comunes al inicio y arma la próxima viñeta por partes mientras se ve la actual. La escena en espera se dibuja una vez, con su reloj detenido. Esto adelanta parte del costo a la carga inicial y mantiene una escena adicional en memoria durante la transición.

| Modo | Primer corte | Peor de los cinco cortes | Peor cuadro del prólogo | Cuadros de más de 50 ms |
|---|---:|---:|---:|---:|
| Solitario | 7,30 ms | 7,68 ms | 14,32 ms | 0 |
| Cooperativo local | 4,85 ms | 6,43 ms | 10,39 ms | 0 |

Durante el tutorial se registraron dos picos fuera del prólogo. Al colocar el primer detergente se midieron 111,07 ms en solitario y 116,73 ms en cooperativo. La primera activación coincidió con cuadros de 121,01 y 100,58 ms respectivamente. Fueron los únicos cuatro cuadros de más de 100 ms entre las dos campañas.

## Verificación del paquete

Después de las campañas se ajustó 1 mm la posición de agarre del Fuerte y se sincronizaron sus manos al levantar el joyero. Se repitieron los [ensayos de contacto corto y completo](14-paquete-y-agarres.md) y se exportó la revisión con ese ajuste. El PCK pasó 94 comprobaciones. Al reproducir el prólogo completo de esta exportación se midieron 54,85 s, un primer corte de 5,47 ms y un máximo de 6,06 ms entre los cinco cambios de viñeta. El cuadro más largo de toda la secuencia duró 32,01 ms y el P99 fue de 5,84 ms.

En el acto 6 se midieron tres vistas fijas del PCK. Cada muestra duró cinco segundos tras 1,8 s de estabilización. Se leyó la textura de salida y las dos mitades de la pantalla. Cada cámara cooperativa ahora renderiza a 960 × 1080 en una ventana de 1920 × 1080. Antes heredaba los 640 × 720 del espacio lógico del HUD.

| Vista en el acto 6 | FPS | P99 (ms) |
|---|---:|---:|
| Solitario | 112,98 | 13,16 |
| Dos cámaras a oscuras | 127,98 | 12,31 |
| Dos cámaras con luz | 80,63 | 17,84 |

## Repetir desde la raíz del repositorio

Usar una carpeta de salida nueva. La primera orden recorre las dos campañas. La segunda necesita un PCK exportado y toma las tres vistas del acto 6 por separado.

```powershell
python design/medir_campana.py build/partidas-1080 --godot "C:/Godot/Godot_v4.7.1-stable_win64_console.exe" --resolution 1920x1080 --retries 3
godot --main-pack build/Aca-no-entran.pck --windowed --resolution 1920x1080 --disable-vsync --audio-driver Dummy --script "$PWD/design/medir_vistas.gd" -- --1080p
```

Los registros `Campana1.log` y `Campana2.log` tienen una línea `SUMMARY` por intento. El campo `render.intro.cuts_ms` contiene la duración de los cinco cambios de viñeta. El campo `render.split.views` identifica la resolución de ambas cámaras cuando se separan.
