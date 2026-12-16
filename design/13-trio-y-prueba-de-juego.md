# Los tres defienden la casa

## Cómo jugar esta versión

El [mapa de controles](../README.md#cómo-jugar-los-seis-actos-del-prototipo) incluye los dos puestos del teclado. La llamada a Tiimo se conserva al subir el vínculo. Con vínculo 2, la cruceta abajo presta un puesto a Tiimo. Volvé a tocarla para recuperar al mismo hermano. El otro jugador conserva su cámara, su inventario y su cuaderno. El hermano que espera puede ser atrapado. En ese caso recuperás su control de escape. La finta automática de explorador deja prioridad a la mordida manual.

- En la cocina y el garaje, acercá a los hermanos al estante alto y usá cruceta izquierda para hacer caballito. El segundo confirma. En solitario, dejá al compañero en modo Seguir.
- Después de completar el dibujo de Máximo se puede hacer un segundo pedido. El premio de EXP por acertar se paga una sola vez. Al preparar una trampa compleja, Constantino puede hacer de campana y Tiimo puede avisar con un ladrido.
- El olfato muestra por un instante a los intrusos cercanos y por dónde pasaron. La mordida dura tres segundos y hace soltar la bolsa. Una marca sobre el ladrón deja un charco para un segundo intruso y un residuo que puede hacer resbalar brevemente a un tercero. Las trampas próximas pueden aprovechar la dirección del resbalón. Sentarse tras la broma y fuera de la luz da 10 EXP base.
- La voz de Constantino sale del walkie cuando alcanza el tercer nivel de su rama de chamuyo. Tiimo puede llevarlo o soltarlo cerca de una trampa y volver. Si el walkie sigue con Tiimo, el señuelo viaja con él.
- Si alguno de los dos llega al 20 % de batería, Tiimo puede recoger un estuche junto al control de la tele y llevarlo a cualquiera de los dos. Con vínculo 2, usá **A** al recoger y de nuevo al entregar. Sólo sirve si quedan repuestos y Tiimo tiene el hocico libre. La linterna se recarga cuando los dedos cierran sobre el asa.
- Los cinco intermedios aparecen con el resultado de los actos 1 a 5. Se puede avanzar enseguida. Las 26 frases en español son voces ficticias, sintetizadas localmente con Qwen3-TTS VoiceDesign y Base. Se usaron exclusivamente voces generadas para el reparto. La animación sigue los sonidos del texto y atenúa la apertura de la boca durante las pausas del audio. Se conserva el aullido de Tiimo. Los otros idiomas tienen texto y animación facial.

## Pruebas del álbum del 16 de diciembre de 2026

Se comprobaron las diez condiciones con escenas preparadas, las cuatro partidas y la lectura de archivos anteriores. En la prueba de pausa se usaron dos mandos simulados y teclado. También se recorrió el tutorial de 19 pasos con eventos de mando. Estas pruebas verifican los disparadores y los controles. Queda por medir con personas la frecuencia con la que se consiguen tres retiradas con un solo ventilador y tres caídas en el mismo charco.

## Prueba del 15 de diciembre de 2026

Godot 4.7.1, dificultad Normal (`banda_del_barrio`), semilla 1703, mandos virtuales, tiempo real. Se corrieron los actos 1–3 y 4–6 en procesos separados. El primer grupo incluye el prólogo y los 19 pasos del tutorial. El segundo empieza con los hitos de campaña del acto 4. Tras perder el quinto en cooperativo, se inició el sexto de forma independiente y se repitió el quinto cambiando la estrategia. La tabla muestra objetos robados sobre el límite que produce derrota.

| Acto | 1P | 2P |
|---|---|---|
| 1 | S · 0/1 | S · 0/1 |
| 2 | S · 0/2 | A · 1/2 |
| 3 | A · 1/2 | A · 1/2 |
| 4 | A · 1/3 | A · 2/3 |
| 5 | A · 1/3 | C · 3/3, derrota. A · 2/3 al repartir accesos |
| 6 | A · 2/3 | A · 1/3 |

El piloto `player` lee el estado del juego. En la repetición `cover`, Constantino puede anticiparse al aviso de otra planta cuando Máximo ya está siguiendo al mismo intruso sin bolsa. También hubo menos escapes de agarre en esa repetición, seis en vez de once. No alcanza para distinguir el efecto de esa estrategia de la variación entre partidas. Se conservaron los umbrales. A partir del acto 4, cada aviso en cooperativo sugiere P1 o P2 según el acceso, la posición y la disponibilidad al sonar la alarma. La recomendación se mantiene mientras dura ese aviso. Ningún mando cambia de dueño.

En el final solitario ambas baterías llegaron a cero. El piloto sabe dónde están los ladrones aun sin verlos. Para medir si una persona puede tomar decisiones en esa situación, conviene observar cuándo usa el olfato, qué ruido la lleva a las escaleras y cuántas veces llega al piso equivocado. El piloto de campaña tampoco evalúa por sí solo la facilidad de aprender las acciones de Tiimo. Las comprobaciones de control directo, sinergias y diálogos se ejecutaron aparte.

## Qué aprovechamos del cuaderno de consejos

1. **Una señal debe ayudar a decidir.** El timbre y los golpes permiten mirar por la ventana antes de dejar la posición. El aviso de acceso sugiere quién puede cubrirlo. Esta ayuda usa la distancia al acceso o al próximo tramo de escalera y no consulta a enemigos invisibles.
2. **Contraste local y huellas.** Tiimo distingue su entorno inmediato y puede olfatear sin encender la casa. La lluvia deja rastros que pierden fuerza al secarse. Un reflejo de auto o una visita pueden distraer al jugador. La señal del acceso real conserva su propio tiempo.
3. **Medir el contacto mientras se mueve el cuerpo.** En el caballito se comprobaron las dos combinaciones de hermanos, la separación de las manos y la trayectoria del premio al bajar. Se revisaron aparte las escaleras, el agarre de objetos y los siete ladrones.
4. **Combinar pruebas de reglas con revisión visual.** El piloto registra robos, tiempos, entradas y escapes. Las capturas del juego permiten ver problemas que esos números omiten, como dos carteles tapándose cuando un jugador controla a Tiimo.

Para una próxima prueba artística, compararía un material repetible de pared de Material Maker en el mismo plano con la luz apagada, linterna y relámpago. VAT e impostores quedan para grupos lejanos si un perfil de rendimiento muestra que hace falta. En las manos, caras, escaleras e interacciones cercanas importan los ajustes de pose en tiempo real. El piloto local ya expone observaciones y acciones suficientes para las pruebas actuales, sin instalar un servicio de control externo.
