# 05 — Progresión, Puntaje (EXP) y Árboles de Habilidades Limitados

## 1. Filosofía: Cada Elección Importa

En **¡Acá no entran!**, el puntaje de la partida no es un número decorativo: se convierte directamente en **EXP (Experiencia)** que desbloquea **Puntos de Mejora** para **Máximo**, **Constantino** y **Tiimo**.

> **Regla de Oro — Presupuesto Estrictamente Limitado (Hard Cap):**
> Al terminar una campaña completa de 6 Actos, cada personaje puede conseguir un **máximo de 10 Puntos de Progresión** para repartir entre sus **Atributos** y su **Árbol de Habilidades**.
> Como el costo completo de atributos + ramas de un personaje supera los **23 puntos**, **NUNCA vas a poder destrabar todo el árbol en una misma partida**. Elegir un camino significa renunciar a otro y define cómo resolvés la noche.

---

## 2. Sistema de Puntaje → EXP

Durante cada oleada, las jugadas exitosas suman puntos al marcador en tiempo real y alimentan la barra de EXP del equipo (con multiplicador de racha cuando encadenás trampas y acciones en dúo/trío sin fallar):

| Acción Exitosa | Puntos Base | Notas |
| :--- | :---: | :--- |
| **Trampa Tier 1 activa a un ladrón** | +50 | Bolitas, Legos, detergente, silla trabada. |
| **Trampa Tier 2 activa a un ladrón** | +120 | Balde, harina + ventilador, cuerda real, manguera. |
| **Trampa Tier 3 activa a un ladrón** | +250 | Auto RC, polea pesada, red de arco, silueta de Papá. |
| **Combo en Dúo o Trío** | +200 / +400 | Encadenar trampa + *Chamuyo* / *Muerde-Tobillos* / *Caballito*. |
| **Ladrón ahuyentado (Moral = 0)** | +180 (+400 Jefe) | Bonus extra si huye sin llevarse nada. |
| **Botín recuperado al piso** | +150 | Hacerle soltar una bolsa y devolverla a su sitio. |
| **Rescate de hermano en penitencia** | +220 | Liberarlo antes de la mitad del reloj da bonus. |
| **Gesto de Vínculo con Tiimo** | +100 | Salvarlo del fiambre, darle galletita o usar jugada en trío. |
| **Habilidad cómica exitosa** | +90 (+180 combo) | *Marcar Territorio*, *Pedo a Voluntad* o *Corriente Letal* / hacer discutir a 2 ladrones. |
| **Burla de Remate (Constantino — riesgosa)** | +120 | Ventana de 2,5–3s tras una trampa, exponiéndose en línea de visión (máx. 1 por ladrón/trampa). |
| **Retrato del Chorro (Máximo — riesgosa)** | +130 | Caricatura en vivo (2–2,5s bajo Hiperfoco, máx. 1 por ladrón único); revela ruta +25% daño moral y suma al álbum. |
| **Puzzle del Cuaderno (*Conexión de Gemelos*)** | +200 | Constantino descifra el garabato de crayón de Máximo al primer intento sin pistas de texto. |
| **Carita de Santo (Tiimo)** | +100 | Sentarse inocente fuera del cono de linterna justo después de una travesura. |
| **Bonus de Acto perfecto** | +500 / +750 | Cero botín perdido / ningún gemelo capturado. |

### Multiplicador de Racha de Travesuras
- Cada trampa o acción combinada exitosa dentro de una ventana de **8 segundos** sube el multiplicador: **`x1.0` → `x1.5` → `x2.0` → `x2.5` → `x3.0` (Máximo)**.
- Si atrapan a un gemelo o roban un objeto por la puerta, la racha vuelve a `x1.0`.

### Ritmo de Puntos de Progresión (Hard Cap = 10 pts por personaje)
- **Puntos por EXP acumulada (hasta 6 puntos por personaje):** Se ganan al subir niveles de travesura (umbrales crecientes al final de oleadas/actos).
- **Puntos por Hitos de Historia (4 puntos fijos):** Al superar hitos clave de los Actos 2, 3, 4 y 5 (incluye desbloqueo pleno de **Tiimo** en Acto 3).
- **Total máximo posible en campaña:** **10 Puntos por personaje** (Máximo: 10 · Constantino: 10 · Tiimo: 10).
- *(Nota de diseño: las trampas "a los ponchazos" o fallos cómicos en primer intento dan EXP reducida de aprendizaje, pero no rompen el tope de 10 puntos.)*

### Guardado de campaña

**Continuar** abre la preparación del último acto desbloqueado. El selector permite repetir actos anteriores sin perder el avance. En **Nueva partida** hay que confirmar el reemplazo del guardado. El cursor empieza en la opción de conservarlo y se puede cancelar con B o Esc.

El juego guarda en `user://house_progress.cfg` al comenzar la preparación y cada vez que cambia el progreso. Se conservan los actos, la EXP del equipo, el salto aprendido, los atributos y las ramas de cada personaje, el vínculo con Tiimo, la dificultad y el estado de finalización del tutorial. Al retomar se reinician las posiciones, los relojes y la racha de la oleada.

Los puntos disponibles se calculan al cargar a partir de la EXP, los hitos y las compras. Cada victoria en los actos 2 a 5 da un punto por personaje solo la primera vez. Abrir los actos 3 y 5 eleva a Tiimo a Compañero y Mejor amigo, respectivamente. Los guardados antiguos solo contienen el último acto desbloqueado. Se recuperan los hitos y el vínculo que corresponden a ese acto.

**Pruebas en Godot**. Desde la raíz del repositorio, ejecutá `godot --headless --path game --fixed-fps 60 res://scenes/tests/campaign_check.tscn` para comprobar la recarga y los menús. Para recorrer los seis actos, usá el mismo comando con `house_check.tscn` y la variable de entorno `ANE_ROUTE_PLAYERS` en `1` o `2`. Las entradas de los mandos se simulan. La prueba fuerza la aparición de los ladrones, les baja la moral y termina la limpieza para comprobar el paso de un acto al siguiente. El balance de la noche requiere una partida real.

### Mecánicas de Habilidad para EXP Extra (Sin Farmeo Infinito)
Para premiar el juego atrevido y la lectura entre hermanos sin permitir abusos ni "farmeo":
1. **Retrato del Chorro (Máximo — Anti-Spam):** Requiere **2–2,5 segundos** de línea de visión directa mientras entra en **Hiperfoco** (vulnerable por la espalda) y cuenta **1 sola vez por ladrón único**. Revela su ruta, suma **+25% daño moral** en su próxima trampa y llena el **Álbum de Caricaturas**.
2. **Burla de Remate (Constantino — Anti-Spam):** Solo habilitada durante **2,5–3 segundos** después de que una trampa o broma golpea a un ladrón, exige exposición en línea de visión (1,2s sin sigilo), cuenta **1 sola vez por ladrón/trampa** y enfurece al chorro (+20% velocidad) si aún le queda Moral.
3. **Carita de Santo (Tiimo):** Exige posicionamiento preciso fuera del haz de la linterna dentro de los 3 segundos posteriores a una travesura.
4. **Conexión de Gemelos (Dúo — Puzzle del Cuaderno):** Pool de **garabatos predeterminados de Máximo** sin etiquetas de texto; otorga **+200 EXP** solo si Constantino entrega el objeto correcto al **primer intento** (1 vez por pedido de receta).
- **Resultado:** Estas jugadas aceleran cuándo destrabás tus puntos de mejora y disparan el ranking de puntaje final, **pero nunca superan el Hard Cap de 10 puntos por personaje**.

---

## 3. Atributos Base (1 Punto por Nivel · Máx. Nivel 5)

Invertir en atributos mejora estadísticas directas, pero **cada punto que ponés en atributos es un punto menos para el Árbol de Habilidades**:

| Personaje | Atributo 1 | Atributo 2 | Atributo 3 |
| :--- | :--- | :--- | :--- |
| **Máximo** | **Ingenio** *(+velocidad de armado y durabilidad de trampas)* | **Pulso Firme** *(reduce el tiempo y penalización de Hiperfoco)* | **Coraje** *(susto sube más lento a oscuras)* |
| **Constantino** | **Agilidad** *(+velocidad de movimiento y salto/conductos)* | **Labia** *(+radio y duración del Chamuyo)* | **Puntería** *(+alcance y recarga de la gomera)* |
| **Tiimo** | **Olfato** *(+radio de detección a través de muros)* | **Mordida** *(+duración de Muerde-Tobillos)* | **Vínculo** *(+resistencia al fiambre y aura de Coraje)* |

*(Subir los 3 atributos al máximo costaría 15 puntos — ya por sí solo supera el tope de 10 puntos.)*

---

## 4. Árboles de Habilidades (Presupuesto Limitado + Ramas Excluyentes)

Cada personaje tiene **2 Ramas Especializadas** con **3 Tiers** cada una:
- **Tier 1:** cuesta **1 punto**
- **Tier 2:** cuesta **2 puntos** (requiere Tier 1 de esa rama)
- **Tier 3 (Especialidad Maestra):** cuesta **3 puntos** (requiere Tier 2 de esa rama)

> **Bloqueo Mutuo en Tier 3:**
> Elegir la **Especialidad Maestra (Tier 3)** de la **Rama A** **bloquea permanentemente** el Tier 3 de la **Rama B** en esa partida (y viceversa). Costo total de un árbol completo = 12 puntos (más 15 de atributos = **27 puntos totales** para un presupuesto de **solo 10 puntos**).

---

### Árbol de Máximo

| Tier | Costo | Rama A — *Pequeño Arquitecto* (Trampas) | Rama B — *Estratega Nocturno* (Control y Mapa) |
| :---: | :---: | :--- | :--- |
| **Tier 1** | 1 pt | **Doble Carga:** Las trampas de Tier 1 y 2 tienen +1 uso antes de romperse. *(Sus ventiladores a pilas amplifican automáticamente la nube de Pedo a Voluntad de los gemelos.)* | **Lectura de Planos:** Ve los iconos de entrada 10s antes de cada oleada. |
| **Tier 2** | 2 pts | **Camuflaje Casero:** *El "Cerebro"* tarda el doble en detectar tus trampas y no ve las de Tier 2 ocultas. | **Linterna Flash:** La linterna recarga más rápido y aturde 3s en cono ancho. |
| **Tier 3** *(Excluyente)* | 3 pts | **Maestría — Trampa Encadenada:** Al activarse una trampa tuya, dispara automáticamente la trampa vecina en un radio de 2 metros. | **Maestría — Oído Alerta:** El **Hiperfoco** deja de cegar la retaguardia y Máximo detecta pasos enemigos al instante mientras arma. |

---

### Árbol de Constantino

| Tier | Costo | Rama A — *Rey del Chamuyo* (Manipulación) | Rama B — *Bala Perdida* (Acción y Gomera) |
| :---: | :---: | :--- | :--- |
| **Tier 1** | 1 pt | **Voz de Papá Pro:** El *Chamuyo* atraviesa puertas cerradas y atrae hasta a 2 ladrones a la vez. | **Tiro Gatillo:** La gomera puede activar poleas, baldes y redes a distancia sin acercarse. |
| **Tier 2** | 2 pts | **Chiste Irresistible + Gas de Pizza Doble:** El ladrón burlado corre ciego chocando con muebles o compañeros; el **Pedo a Voluntad** sonoro hace discutir a 2 ladrones y la nube verde dura el doble. | **Sombra Veloz:** Correr agachado casi no genera ondas de ruido y cruza el conducto al doble de velocidad. |
| **Tier 3** *(Excluyente)* | 3 pts | **Maestría — Doble Walkie Fantasma:** Deja un walkie en cualquier cuarto para proyectar voces falsas en área sin estar presente. | **Maestría — Rescate Relámpago:** Suelta a un hermano capturado en 1 segundo y lanza una bomba de humo de talco para escapar. |

---

### Árbol de Tiimo

| Tier | Costo | Rama A — *Guardián Peludo* (Combate y Coraje) | Rama B — *Espía de Cuatro Patas* (Sigilo y Soporte) |
| :---: | :---: | :--- | :--- |
| **Tier 1** | 1 pt | **Ladrido Aturdidor:** El ladrido frente a un ladrón lo hace retroceder 1 paso de susto. | **Oído Canino:** El **Olfato Nocturno** marca el tipo de arquetipo enemigo detrás de cada puerta. |
| **Tier 2** | 2 pts | **Presa Firme + Territorio Resbaladizo:** *Muerde-Tobillos* dura 4.5s y suelta el botín enemigo al instante; el charquito de **Marcar Territorio** hace patinar a otros ladrones y duplica la baja de Moral por asco. | **Correo Turbo:** *Paso Mini* permite cargar 2 ítems pequeños a la vez entre hermanos sin alertar linternas. |
| **Tier 3** *(Excluyente)* | 3 pts | **Maestría — Furia de Guardián:** Tiimo se vuelve totalmente inmune al soborno de *El del Fiambre* desde Nivel 2 y duplica el Coraje del trío. | **Maestría — Tropiezo Inocente:** Al cruzar delante de un ladrón en sigilo, se le mete entre las piernas haciéndolo caer sin revelar a los gemelos. |

---

## 5. Ejemplos de Builds (Por Qué Nunca Se Sube Todo)

Con **10 puntos por personaje**, el jugador tiene que elegir qué sacrificar:

1. **Build "Trampas Letales + Caos en Dúo":**
   - Máximo: 6 pts en *Pequeño Arquitecto* (Tier 1+2+3) + 4 pts en *Ingenio/Pulso Firme*. *(Cero puntos en Estratega Nocturno: depende 100% de Constantino o Tiimo para vigilar su Hiperfoco.)*
   - Constantino: 6 pts en *Rey del Chamuyo* + 4 pts en *Labia*. *(Junta masas de chorros directo a la cadena automática de Máximo.)*
   - Tiimo: 3 pts en *Guardián Peludo* (T1+T2) + 3 pts en *Espía* (T1+T2) + 4 pts en *Olfato/Vínculo*. *(Soporte híbrido versátil, sin maestría Tier 3.)*

2. **Build "Sigilo Rápido y Snipers":**
   - Máximo: 6 pts en *Estratega Nocturno* (anula su debilidad de Hiperfoco) + 4 pts en *Ingenio/Coraje*.
   - Constantino: 6 pts en *Bala Perdida* (dispara trampas de lejos con la gomera + *Rescate Relámpago*) + 4 pts en *Puntería/Agilidad*.
   - Tiimo: 6 pts en *Espía de Cuatro Patas* (*Tropiezo Inocente*) + 4 pts en *Olfato*.
