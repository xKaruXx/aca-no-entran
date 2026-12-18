# Efectos de ¡Acá no entran!

El juego trae 77 efectos a 32 kHz en [assets/sfx](../../game/assets/sfx). Godot importa los WAV breves y los efectos largos ya codificados en Ogg Vorbis. La lluvia y el motor del autito se repiten en bucle. Los diálogos conservan los archivos originales y su sincronización facial.

## Procedencia

Se usaron 63 tomas con licencia [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) para las capas de grabaciones.

- Kenney aporta 36 sonidos de [Impact Sounds](https://kenney.nl/assets/impact-sounds) y 24 de [RPG Audio](https://kenney.nl/assets/rpg-audio). Las copias provienen de [Open Game SFX Index](https://github.com/Mcamento8/open-game-sfx-index/blob/main/SOURCES.md). Se recortaron y combinaron con roces, resonancias y cambios de tono.
- El ladrido corto y el aviso doble de Tiimo combinan [Tiny Dog Bark de qubodup](https://freesound.org/people/qubodup/sounds/813120/) y [el ladrido de kwahmah_02](https://freesound.org/people/kwahmah_02/sounds/277058/). El aullido del prólogo parte de [Dog Howl de Latranz](https://freesound.org/people/Latranz/sounds/518566/).
- [fuentes.json](fuentes.json) conserva el enlace de origen, la URL de cada archivo utilizado, su licencia y el hash SHA-256. Las tres tomas caninas corresponden a las preescuchas HQ de Freesound.

La sintonía de la radio se compuso para el juego. [papa.py](papa.py) combina el cierre del perchero, el walkie y una voz caricaturesca sintetizada para la imitación de Constantino. No requiere modelos de voz ni grabaciones de actores adicionales. El resto del banco combina síntesis propia de agua, electricidad, los nueve señuelos, ambiente y gestos con el trabajo de sala de [foley.py](foley.py).

## Escucha

[El mezclador](../../game/scripts/core/sfx.gd) toma como referencia al personaje controlado más cercano, incluido Tiimo. Los sonidos puntuales se reproducen una vez incluso si están al alcance de los dos jugadores. Las acciones de la casa usan cinco posiciones estéreo según la orientación de la cámara. Los pasos de los ladrones alternan apoyo según su marcha y cambian entre madera, piso duro, pasto y superficies blandas. Con hiperfoco, Máximo sólo oye los pasos que tiene a 1,7 m o menos.

La calle usa el canal Ambiente. Este canal y las posiciones estéreo desembocan en SFX, con compresor y limitador. El ajuste de volumen y silencio de SFX se guarda en la sección audio de user://settings.cfg. Voces va directamente a Master. Las páginas del cuaderno disponen de un reproductor propio que sigue funcionando durante la pausa.

La distracción de la radio dura 5,5 s con el balance actual. El balde impacta a los 385 ms y la manguera a los 85 ms. La descarga acompaña la aparición del esqueleto desde los 85 ms hasta los 850 ms. Reproducir un sonido no emite eventos adicionales para la IA.

Desde el acto 4, al empezar un saqueo se oye la bolsa en el centro de la mezcla incluso entre plantas. [loot.wav](../../game/assets/sfx/loot.wav) dura 780 ms. La función `loot()` de [foley.py](foley.py) sintetiza el roce de la tela, los dientes del cierre y dos golpecitos del tirador de latón. Dos avisos separados por menos de 150 ms comparten el sonido. El cuaderno lo pausa y las interrupciones del saqueo no lo vuelven a disparar.

En los actos 5 y 6, mientras se maneja el autito, su cámara permite escuchar también lo que pasa cerca de él. La función `rc_car()` de [foley.py](foley.py) sintetiza los dos apretones de la bocina, la salida de espuma con burbujas y el roce de los neumáticos con la transmisión eléctrica. El motor sube de tono al acelerar y se apaga al frenar. El cuaderno pausa el bucle.

## Regeneración y prueba

Para jugar o exportar alcanzan los archivos incluidos en el repositorio. Para reeditar el banco se necesita Python 3.10 o posterior con NumPy y FFmpeg con libvorbis. Desde la raíz del proyecto, usá una carpeta de fuentes fuera de game. En PowerShell se puede usar la carpeta temporal.

```powershell
python -B design/sonido/generar.py "$env:TEMP/ane-fuentes" --descargar --ffmpeg ffmpeg
godot --headless --path game --import
godot --headless --path game --fixed-fps 60 res://scenes/tests/sfx_check.tscn
godot --headless --path game --fixed-fps 60 res://scenes/tests/display_menu_check.tscn
godot --headless --path game --fixed-fps 60 res://scenes/tests/weather_check.tscn
```

El generador sólo descarga los archivos que faltan si se le pasa `--descargar` y comprueba cada hash antes de usarlo. Con `--audicion RUTA` también escribe WAV sin comprimir para escucha. Conservá los ajustes de bucle de `rain.ogg.import` y [rc_motor.wav.import](../../game/assets/sfx/rc_motor.wav.import). El motor repite un segundo de audio entre las muestras 3200 y 35200 para dejar los fundidos y los primeros reflejos de la habitación fuera del empalme. El banco de precargas se genera en [sfx_bank.gd](../../game/scripts/core/sfx_bank.gd).

La escena de sonido decodifica el banco, comprueba las rutas de mezcla y reproduce con el controlador Dummy para verificar distancia, cambio de personaje, cooperativo, radio, pausa y límite de reproductores. [El verificador del paquete](../verificar_paquete.gd) revisa también los recursos después de exportar.
