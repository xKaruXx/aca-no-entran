# Efectos de las trampas

Los proyectos de Effekseer, creados para el juego, usan las texturas de esta carpeta. La harina emite polvo y partículas con gravedad. La alarma genera cuatro pares de ondas y destellos. La animación de cada trampa avanza en Godot y se pausa al abrir el cuaderno.

| Activación | Efecto | Movimiento en Godot |
|---|---|---|
| Bolitas | Reflejos y aros | Las bolitas físicas se dispersan desde el contacto |
| Detergente | Burbujas y espuma | El charco reacciona y despide gotas |
| Bloques | Estrellas y trazos | Se desprenden bloques por carga |
| Red | Nudos y fibras | La red flexible acompaña al ladrón |
| Silla | Polvo y trazos de impacto | Un cuerpo rígido con asiento, respaldo y apoyos se vuelca al recibir el golpe |
| Alfombra | Polvo y pelusa | El pliegue se deforma bajo los pies |
| Harina | Nube y copos | El radio visual varía con la nube |
| Alarma | Ondas y destellos | El reloj vibra y salta |
| Pelota | Arcos de rebote | La pelota conserva su trayectoria física |

## Volver a generar los atlas

1. Crear un proyecto de Godot 4.7.1 aparte con resolución de 320 × 320, ventana sin escalado y el complemento [EffekseerForGodot4 1.80.5.1](https://github.com/effekseer/EffekseerForGodot4/releases/tag/1.80.5.1) habilitado. Copiar todos los PNG y el script de esta carpeta a su raíz.
2. Guardar cada proyecto de esta carpeta como archivo efkefc con Effekseer 1.80.8 junto a sus texturas. También se puede usar el ejecutable de la carpeta Tool/bin con los parámetros `-cui -in ruta/harina.efkproj -o ruta/harina.efkefc` y repetir para cada efecto. Copiar los nueve archivos efkefc a la raíz del proyecto de efectos.
3. Importar los efectos con Godot. Definir la variable de entorno `ANE_DEMO` con la ruta de una carpeta de salida existente y ejecutar desde el proyecto de efectos `godot --windowed --resolution 320x320 --fixed-fps 60 --disable-vsync --script res://bake.gd`. Hace falta un dispositivo gráfico.
4. Revisar los nueve PNG de salida y copiarlos a `game/assets/fx`. Cada grilla contiene 6 × 6 celdas de 256 píxeles. El shader [trap_burst.gdshader](../../game/shaders/trap_burst.gdshader) interpola los cuadros y usa el canal alfa para evitar contornos oscuros. El tiempo del efecto se controla en [toy_feedback.gd](../../game/scripts/traps/toy_feedback.gd).
5. Probar la alarma y la harina con luz y en apagón. El script necesita al menos 702 fotogramas para las nueve secuencias. La prueba `traps_check` verifica también la pausa y la eliminación de instancias que se superponen en el tiempo.
