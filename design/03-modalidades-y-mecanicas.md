# 03 — Modalidades de Juego, Mecánicas y Dificultad

## 1. Core Gameplay Loop

Cada acto de **¡Acá no entran!** sigue un ritmo de 4 momentos pensado para unir la planificación del *Tower Defense*, la táctica simultánea de *Commandos* y la progresión con decisiones limitadas:

1. **Preparación y Exploración (Antes de la oleada):**
   - Suena un reloj/aviso en la ventana (*"Faltan 45s para que bajen de la camioneta"*).
   - Máximo y Constantino recorren las habitaciones habilitadas juntando **recursos caseros** (bolitas, sillas, detergente, piola, harina, pilas), leyendo manuales o colocando trampas iniciales y trabando puertas.
   - Ubican a **Tiimo** (con la pantufla de papá en Acto 1, o moviéndolo directamente a partir de Acto 2–3) para cubrir un flanco oscuro.
2. **Asedio en Tiempo Real (Oleada):**
   - Los ladrones fuerzan ventanas, puertas o balcones alumbrando con sus linternas.
   - Controlás al equipo en simultáneo: activás trampas manuales, tirás señuelos, usás el **Chamuyo** de Constantino, cubrís el **Hiperfoco** de Máximo y usás el **Olfato / Muerde-Tobillos** de Tiimo.
   - **Medidor de Paciencia del Ladrón:** Cada trampa o jugada exitosa le baja su barra de *"Aguante / Moral"*. Al llegar a cero, el chorro sale corriendo en ridículo hacia la calle.
3. **Puntaje y Experiencia (Fin de oleada):**
   - Cada trampa efectiva, combo en dúo/trío, rescate y acción de amistad con Tiimo suma **Puntos de Puntaje → EXP** (con multiplicador de racha).
4. **Cuaderno de Planos y Árbol de Habilidades:**
   - Máximo registra las nuevas recetas desbloqueadas en su cuaderno y repartís los **Puntos de Mejora limitados** entre los atributos y ramas de habilidades de Máximo, Constantino y Tiimo (ver [05 — Progresión, EXP y Árboles de Habilidades](05-progresion-y-habilidades.md)).

---

## 2. Perspectiva Isométrica ("Casita de Muñecas")

La casa se presenta como una **maqueta isométrica abierta**:
- **Paredes recortadas (Cutaway):** Se ven varias habitaciones a la vez en tiempo real para coordinar a los tres personajes sin perder noción espacial.
- **Feedback visual estilo *Commandos*:**
  - **Conos de linterna / visión** de los ladrones (verde/amarillo si patrullan, naranja si escucharon ruido, rojo si vieron a un gemelo o a Tiimo).
  - **Ondas de ruido** al correr, hablar o armar una trampa "a los ponchazos".
  - **Burbuja de Hiperfoco** sobre Máximo (aviso visual de que su radio de alerta está reducido).
  - **Ícono de ánimo / Vínculo sobre Tiimo** (corazón si huele a Papá/Mamá o sube amistad, exclamación si olfateó un chorro, nube gruñona si está celoso).

---

## 3. Condiciones de Victoria y Derrota

### Cómo se gana un Acto
- **Sobrevivir a todas las oleadas del acto** manteniendo al menos el mínimo requerido del **Botín de la Casa** y con los gemelos libres al finalizar el último ladrón.

### Sistema de Botín (Defensa de la Casa)
En las habitaciones hay **Objetos de Valor** marcados con brillo dorado (la tele del living, la consola de los chicos, la alcancía/ahorros de mamá, la notebook de papá, el equipo de música, joyas).
- Si un ladrón llega a un objeto de valor, tarda unos segundos en embolsarlo y trata de escapar hacia la salida por donde entró.
- **Intercepción cómica:** Si pisa una trampa o **Tiimo** usa *Muerde-Tobillos* mientras lleva una bolsa, **suelta el botín en el piso** y los chicos pueden recuperarlo devolviéndolo a su lugar.
- Si los ladrones logran sacar de la casa más botín del permitido por la dificultad, **se pierde el acto**.

### Sistema de Captura y Rescate (¡Nada de "Game Over" instantáneo injusto!)
- Si un ladrón atrapa a **Máximo** o a **Constantino**, no hay violencia: lo agarra de la remera y lo deja **"en penitencia"** (encerrado en el placard más cercano o atado con cinta a una silla de la cocina).
- Se activa un **temporizador de rescate (25–35 segundos)** antes de que los ladrones aprovechen que quedó uno solo y tomen la casa.
- El hermano libre (solo o ayudado por **Tiimo** mordiendo al guardia o pasando una llave por **Paso Mini**) debe rescatarlo antes de que termine el reloj.
- **Derrota inmediata:** Si atrapan a **los dos gemelos al mismo tiempo** o si expira el temporizador de rescate.

---

## 4. Modalidades de Juego

### 1. Campaña 1 Jugador — Táctico Multicharacter (*Commandos* + Pausa Táctica)
- Controlás directamente con **WASD / Joysticks** a **Máximo (`1`)**, **Constantino (`2`)** y —al avanzar el Vínculo— a **Tiimo (`3`)**, alternando al instante con `Tab` o `LB`/`RB` (ver mapeo completo en [06 — Economía, Eventos, Controles y UX](06-economia-eventos-y-ux.md)).
- **Pausa Táctica / Cámara Lenta (`Espacio`):** Congela o ralentiza la acción para encadenar órdenes simultáneas entre los tres personajes (ej. *"Tiimo muerde al Grandote en la puerta → Constantino silba → Máximo suelta la polea"*). Al soltar la pausa, todos ejecutan a la vez.
- **Orden de "Seguime / Quedate":** Para moverse juntos en la oscuridad manteniendo el Coraje alto o dejar a uno haciendo campana.
- **Mini-Puzzle del Cuaderno (1P):** Al pedir materiales, el jugador ve el garabato de crayón predeterminado de Máximo y debe emparejarlo manualmente con el objeto real o la habitación correcta antes de que venza el reloj para llevarse el bonus de EXP.

### 2. Cooperativo 2 Jugadores (Local, Red Local LAN y Online + 3er Control Opcional para Tiimo)
- **Modo estándar 2P (Local en misma PC, Red Local LAN o Online):** Jugador 1 controla a **Máximo** y Jugador 2 controla a **Constantino** en tiempo real con **Movimiento Directo** (Teclado + Joystick, 2 Joysticks o cada uno en su PC vía LAN/Online). Cuando **Tiimo** alcanza control directo, cualquiera de los dos jugadores puede darle órdenes con un botón contextual de comando rápido (ej. *"Tiimo, vení / olfateá / mordé ahí"*).
- **Modo Caos 3P Opcional (cuando Tiimo es jugable):** Un tercer jugador amigo puede sumarse a controlar directamente a **Tiimo** durante los Actos 3 al 6 o en *Noche Interminable*.
- En modo Cooperativo no hay Pausa Táctica completa para conservar la adrenalina en vivo, reemplazada por **pings rápidos de voz/icono** (*"¡Ojo atrás!", "¡Listo el balde!", "¡Atraelo acá!"*).
- **Momento asimétrico *Conexión de Gemelos* (2P):** Máximo ve la lista real de materiales, pero al pasarle el pedido a Constantino la UI muestra únicamente el **garabato de crayón sin texto**; Constantino tiene que descifrar qué quiso dibujar su hermano mientras busca por la casa en vivo.
- La **cantidad de ladrones por oleada** escala automáticamente según el número de jugadores conectados.

### 3. Modo "Noche Interminable" (Supervivencia / Arcade)
- Toda la casa abierta con **Máximo, Constantino y Tiimo (Vínculo Nivel 3 desde el inicio)** enfrentando **oleadas infinitas**.
- Cada 3 oleadas aparece un modificador cómico aleatorio (*"¡Invasión de Grandotes!"*, *"¡Lluvia de Pilas!"*, *"¡Alerta de Fiambre!"*) y podés probar **builds distintos de habilidades** con puntaje global y récord de minutos resistidos.

---

## 5. Escalado de Dificultad (Cantidad e Inteligencia de Ladrones)

La dificultad modifica directamente **cuántos ladrones entran a la vez**, por cuántos accesos atacan en simultáneo y qué tan exigente es la gestión de botín y coraje:

| Parámetro | Fácil (*Chorros Novatos*) | Normal (*La Banda del Barrio*) | Difícil (*Los Pesados*) | Caos Total (*Experto / Coop*) |
| :--- | :--- | :--- | :--- | :--- |
| **Ladrones simultáneos** | 1–2 a la vez | 3–4 a la vez | 5–6 a la vez | 6–9+ a la vez |
| **Accesos atacados en paralelo** | 1 acceso por turno | 2 accesos simultáneos | 2–3 accesos simultáneos | Todos los accesos del acto |
| **Tiempo de preparación** | 60 segundos | 45 segundos | 30 segundos | 25 segundos |
| **Arquetipos activos** | Novatos y algún Grandote tardío | Novatos, Grandotes, Acróbatas y del Fiambre | Todos, incluido *El "Cerebro"* temprano | Escuadrones mixtos coordinados + Jefe |
| **Tolerancia de Botín perdido** | Hasta 4 objetos | Hasta 3 objetos | Hasta 2 objetos | 1 solo objeto (o 0 en Acto 6) |
| **Susto / Hiperfoco** | Penalización suave | Balance estándar | Susto rápido + Hiperfoco estricto | Susto exigente; requiere trío coordinado |
| **Pausa Táctica (1P)** | Pausa total ilimitada | Pausa total con cooldown corto | Cámara lenta (0.25x) | Cámara lenta breve |
| **Multiplicador de Puntaje / EXP** | x0.85 | x1.0 | x1.25 | x1.5 |
