# Herramientas para ¡Acá no entran!

Revisión del 13 de diciembre de 2026. Evalué las 25 entradas generales, cuatro del anexo, diez de 3D y cinco de Godot del dossier de reels. Contrasté las opciones prioritarias y los mayores límites de memoria con las fuentes enlazadas. Las demás se clasificaron por el uso descrito en el dossier. Después de la selección se instalaron las herramientas de prueba en un laboratorio separado. Los requisitos de ejecución del juego siguen iguales.

## Resultado de la prueba local

- **PartPacker.** Se descargaron el código oficial, los pesos flow y VAE y el codificador DINOv2 Giant. Se comprobaron los SHA-256 de los tres archivos de pesos. El entorno Python 3.10 usa PyTorch con CUDA de la instalación local de Hunyuan y dependencias adicionales propias. Se usó kiui 0.2.20. La ejecución por consola recibe imágenes con transparencia de Blender. No requiere abrir el servidor de Gradio.
- **Alcance.** [La licencia de NVIDIA, apartado 3.3](https://huggingface.co/nvidia/PartPacker/blob/main/LICENSE), limita el uso del modelo a investigación no comercial. Se separó el ensayo de la producción. El paquete jugable contiene las mallas propias del [generador de Blender](muebles_blender.py). Los archivos de PartPacker quedan fuera del juego.
- **Effekseer.** El [complemento 1.80.5.1](https://github.com/effekseer/EffekseerForGodot4/releases/tag/1.80.5.1) se instaló y probó en un proyecto separado de Godot 4.7.1. Las ocho trampas y la pelota usan [efectos propios](effekseer/README.md) convertidos en nueve secuencias de 36 cuadros. El juego solo necesita las texturas y el shader. Se probaron la reacción del ladrón, el apagón, la pausa y los tiempos independientes.

| Objeto | Piezas reconstruidas | Triángulos en bruto | Triángulos del modelo propio |
|---|---:|---:|---:|
| Alacena con dos puertas | 39 | 741.712 | 36.764 |
| Mesa de luz | 4 | 916.040 | 8.728 |
| Sillón del estudio | 6 | 296.000 | 11.168 |

La prueba usó una vista por objeto, semilla 42, 36 pasos y una grilla de 256. Se contaron los componentes con más de diez caras antes de simplificar. La cantidad de componentes por sí sola dice poco sobre su movilidad. En la mesa de luz, los tiradores y la cubierta quedaron separados, pero los frentes de los cajones seguían unidos al cuerpo. Para los elementos interactivos conviene seguir definiendo los pivotes y recorridos en Blender y Godot.

## Selección inicial y criterios de evaluación

El equipo tiene una RTX 4060 Ti de 16 GB de memoria de video. El dossier parte de 12 GB. La casa corre en Godot 4.7.1 con Forward+ y Jolt, y los muebles se generan en Blender. Para decidir si incorporar algo importa cómo se ve al jugar con dos cámaras y las luces apagadas.

| Prioridad | Herramienta | Prueba y criterio de decisión |
|---|---|---|
| Usar ahora | [Krita](https://krita.org/en/features/) 5.3.5, instalado | Usar la vista de repetición para pintar una madera y una tela sin juntas. Probarlas en una puerta, un zócalo y la alfombra bajo la linterna. Conservarlas si se distinguen los materiales desde la cámara de juego sin distraer de las siluetas. |
| Primera instalación de prueba | [Effekseer para Godot 4](https://github.com/effekseer/EffekseerForGodot4) | Ya está el editor Effekseer 1.80.8. Se probó el complemento en una copia aislada con Godot 4.7.1. Comparar contra el efecto de harina existente en un mismo encuadre. Comprobar dos activaciones simultáneas, una por cámara, con y sin luz, y repetir en el ejecutable de Windows. Descartarlo si ilumina personajes ocultos, tapa controles o empeora el tiempo de cuadro frente al efecto actual sin una mejora visible. |
| Prototipo de mobiliario | [PartPacker](https://github.com/NVlabs/PartPacker) | Genera objetos por partes y declara unos 10 GB para inferencia FP16. Probar una alacena propia. Verificar que las hojas abran sin deformarse, corregir escala y pivotes en Blender, revisar UV y medir el tiempo hasta obtener un GLB utilizable. Comparar con modelar la alacena a mano. Revisar por separado licencias del código y pesos antes de usar resultados en producción. La estimación de memoria no prueba compatibilidad local. |
| Si crece el jardín | [Spatial Gardener](https://github.com/dreadpon/godot_spatial_gardener) | Sirve para pintar vegetación. El autor lo orienta a un jugador. Para la casa conviene usarlo en edición y conservar posiciones fijas si aporta variedad. Hoy seis canteros con nueve matas cada uno ya funcionan con MultiMesh en [room_details.gd](../game/scripts/world/room_details.gd). |
| Si se suman personajes | [UniRig](https://github.com/VAST-AI-Research/UniRig), [FreeMoCap](https://github.com/freemocap/freemocap) y [Puppeteer de Seed3D](https://github.com/Seed3D/Puppeteer) | Reservar UniRig para un modelo sin esqueleto. Evaluar captura o movimiento desde video si hacen falta nuevas actuaciones. Los gemelos ya tienen esqueleto. Para agarrar una taza o silla, primero ajustar mano, codo, punto de agarre y recorrido contra la geometría real. |

## Qué dejar afuera de esta versión

- **Generación 3D.** Hay una carpeta de Hunyuan3D-2GP en Pinokio, basada en la serie 2.0. No se comprobó si tiene pesos utilizables. [Hunyuan3D 2.1](https://github.com/Tencent-Hunyuan/Hunyuan3D-2.1) estima 10 GB para forma, 21 para texturas y 29 para ambas. Solo probaría la forma si el modelado actual se vuelve un obstáculo. [TRELLIS.2](https://github.com/microsoft/TRELLIS.2) pide 24 GB y [SAM 3D Objects](https://github.com/facebookresearch/sam-3d-objects/blob/main/doc/setup.md) pide 32 GB. Postergar Pixal3D hasta confirmar el consumo de la versión elegida. Modly es una interfaz y conserva los requisitos de cada modelo. HunyuanWorld 1.0 tiene escaso valor para una casa diseñada sobre medidas y rutas jugables.
- **Movimiento.** [HY-Motion 1.0](https://github.com/Tencent-Hunyuan/HY-Motion-1.0) publica mínimos de 24 GB para Lite y 26 para el modelo estándar. No haría depender la animación de este equipo de esas configuraciones.
- **Motor y exterior.** Mantener Jolt. [Godot Rapier Physics](https://github.com/appsinacup/godot-rapier-physics) implicaría cambiar el motor de física y volver a validar trampas, saltos y sillas. Godot Ocean Waves, Waterways y Sunshine Clouds 2 ofrecen poco para el patio y la vista breve desde la ventana. MoonRay y OpenVDB quedan para producción externa.
- **Ilustración e interfaz.** Qwen-SVG podría servir para bocetos de iconos. Fooocus y Claude Drawing quedan para explorar imágenes. Probar OpenToonz, Pencil2D o Synfig Studio solo si el prólogo requiere más animación dibujada que la que podamos hacer con Krita. SVG.js y Theatre.js quedan para la web.
- **Producción audiovisual.** OpenMontage, Friction, Natron, Manim Community, Motion Canvas, Bang Motion, Vox Director y Huashu Art Motion son candidatos para el tráiler o una presentación. Para evaluar el juego usamos capturas del motor. Whisper y Chatterbox quedan para pruebas de subtítulos o voces si se aborda el doblaje.
- **Otros usos.** Bitwarden, Plausible Analytics, Diagram Design, Humanizer, Ollama y Paperclip quedan fuera de esta mejora de escenarios y animaciones.

## Ideas aplicables sin instalar nada

Tomar como referencia el living y comedor. Al revisar otro ambiente, mantener el ángulo, la escala y la exposición. Comparar tres tomas del mismo objeto con luz, con linterna y a oscuras. Revisar bordes, contraste y materiales, y comprobar que una mano pueda alcanzar el objeto sin atravesarlo. Para el prólogo, fijar vestuario y colores entre viñetas y usar un encuadre de referencia por habitación. Mantener las propuestas narrativas del dossier como ideas sin cambiar la historia del juego.

Ver también [arte y animación](10-arte-y-animacion.md) y [pruebas de la casa](09-acto-1-y-defensa.md#prueba-automatizada).
