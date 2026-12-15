# Rostros y actuación

Los modelos originales de Tripo están en `game/assets/models/characters`. Los dos generadores usan Blender 5.2 y el NumPy que incluye Blender. Desde la raíz del repositorio, con Blender y Godot en el PATH, se pueden reconstruir las mallas y guardar una copia de trabajo fuera de la carpeta del juego.

```powershell
blender -b --factory-startup --python-exit-code 1 -P design/rostros_blender.py -- "$env:TEMP/Rostros.blend"
blender -b --factory-startup --python-exit-code 1 -P design/tiimo_blender.py -- "$env:TEMP/Tiimo.blend"
godot --headless --path game --import
```

Los scripts regeneran `game/assets/models/faces/humanos.glb` y `tiimo.glb`. Omití el argumento final desde `--` para exportar sólo el GLB. El archivo de bustos contiene copias recortadas para editar las expresiones y marcadores en la línea de tiempo. Las copias de referencia quedan fuera de la exportación. Si editás las formas a mano en Blender, guardá el editable antes de volver a ejecutar el generador. El generador parte de los modelos originales.

## Qué controla cada parte

- En `rostros_blender.py`, cada perfil fija ojos y boca en milímetros del modelo en reposo. La proyección de los triángulos da el color y la profundidad. Revisá estas medidas si cambia un GLB original. El metadato `boca` lleva centro, semiancho y escala a Godot.
- `facial_performance.gd` ancla las piezas al hueso Head. Las claves de la boca se mezclan entre sí. Los ojos se cierran por separado, incluso mientras el personaje habla o sonríe. Cada instancia conserva su propio reloj. Los puntos del rostro que antes seguían al cuello se transfieren gradualmente al enlace de la cabeza al crear la malla de Godot. El índice de enlace pertenece a la piel y puede diferir del índice del hueso. El giro al lado de la ventana, la llamada y el plano del cuaderno son las referencias para revisar esta unión.
- `speech_track.gd` estima apertura, redondeo, extensión de labios y posición de lengua a partir del texto traducido y su duración. En los parlamentos densos agrupa los sonidos y elige una postura dominante aproximadamente cada 160 ms. Las bilabiales y las pausas cierran la boca. Para ideogramas sin lectura se aproxima el ritmo. No genera audio.
- En los primeros planos, `gaze_target` apunta los ojos a la vez hacia los lados y en altura. `Vector2.INF` restablece el movimiento espontáneo. Las claves `Mira` y `MiraArriba` aceptan valores entre −1 y 1.
- `tiimo_face.gd` combina mandíbula, lengua, mirada, párpados y gesto con la carrera, los ladridos y las escenas familiares.

## Prueba visual y controles automáticos

```powershell
godot --path game --windowed --resolution 1600x1050 --script res://scripts/tests/facial_gallery.gd
godot --headless --path game res://scenes/tests/facial_check.tscn
godot --headless --path game res://scenes/tests/speech_check.tscn
godot --headless --path game res://scenes/tests/face_reactions_check.tscn
godot --headless --path game res://scenes/tests/tiimo_face_check.tscn
```

La galería se repite hasta cerrar la ventana. Para registrar 270 cuadros en nueve segundos de animación, agregá `--` y la ruta de una carpeta vacía existente. El encuadre oculta el accesorio del cuello del ladrón del salame sólo en la galería. Las pruebas y la galería quedan fuera de la versión de Windows.
