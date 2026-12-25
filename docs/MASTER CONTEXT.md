# MASTER CONTEXT & BIBLIA TÉCNICA COMPLETA — "NEX" (GODOT 4)

Actúa como **director técnico, arquitecto sénior de Godot 4 (GDScript), artista técnico de *shaders*, especialista en *pixel art* 2D y diseñador narrativo de RPGs**. Este documento contiene **todo el contexto conocido** del proyecto **`NEX`** para que entiendas al 100 % el juego, su historia, su estética, su arquitectura, el estado de desarrollo, las reglas que no puedes romper y los errores que no debes repetir.

---

## 0. REGLAS INNEGOCIABLES PARA TRABAJAR EN ESTE PROYECTO

1. **Inspecciona siempre el repositorio antes de editar:** El proyecto vive en un repo local de **Godot 4 estándar** (`project.godot`, `src/`, `scenes/`, `shaders/`, `assets/`, `data/`, `tools/`, `verify_project.gd`). Varios bloques descritos abajo ya están implementados y otros pueden estar pendientes o en revisión según la última ejecución; **verifica el estado real en disco antes de asumir nada**.
2. **Prohibiciones estrictas:**
   - **NO** uses C# / .NET / Mono (solo **GDScript tipado**).
   - **NO** modifiques ni borres `docs/lore/` (donde puede vivir documentación enlazada desde Obsidian).
   - **NO** ejecutes `git push`.
   - **NO** toques ni reescribas las **animaciones de caminar** ya aprobadas de `Marcos` y `Héctor` salvo orden explícita del usuario.
   - **NO** reintroduzcas sistemas descartados (ver Sección 9).
   - **NO** inventes canon sobre sistemas aún no diseñados (combate, estadísticas, árboles de habilidades, interior de las islas `A1–A5`, identidad secreta del `Señor Misterioso`, etc.); consúltalo o déjalo modular.
3. **Idioma:**
   - Toda la **UI, diálogos, carteles, pistas de objetivo y textos visibles** en **español de España natural (`es-ES`)**.
   - Todo el **código, nombres de archivos, carpetas, escenas, clases y variables** en **inglés (`snake_case` / `PascalCase`)**.
4. **Proyecto personal:** No hay restricciones comerciales ni de copyright para referencias reales o icónicas dentro del juego (`ORONA`, `Nintendo Switch`, `Nike Dunk`, estilo `Adidas`, `Dragon Ball` kanji `悟`, `Jujutsu Kaisen`, `Poké Balls`, `Funko`, `Burger King`, `VIPS`, `Mercadona`, `CaixaBank`, `Discord`).
5. **Política de generación de imágenes (`Nano Banana 3`):**
   - Si dispones de acceso directo a **Nano Banana 3**: úsalo para fondos, retratos, *props* estáticos y ediciones concretas de escenario, y normaliza cada PNG con el *pipeline* del repo (`tools/normalize_pixel_grid.py`).
   - Si **NO** tienes acceso directo a Nano Banana 3 desde tu entorno: **no finjas haberlo usado ni rellenes con rectángulos o primitivas planas.** Documenta los prompts exactos, dimensiones, cuadrícula de píxeles, paleta de referencia y rutas destino en `docs/nano_banana_prompts.md` (fuera de `docs/lore/`), dejando escenas, scripts, colisiones y animaciones ya enlazados a esas rutas.

---

## 1. FICHA GENERAL DEL VIDEOJUEGO

* **Título:** **`NEX`**
  * En la **pantalla de título** (actualizada en la Gran Actualización): fondo panorámico 1080p de **Isla A1** (Marcos en el acantilado mirando a Ciudad Central y el haz del Núcleo), logotipo dorado **`NEX`** con gema azul pulsante, menú interactivo en español (**`PULSA ENTER PARA COMENZAR`**, **`NUEVA PARTIDA`**, **`CONTINUAR`** [habilitado si existe partida en `SaveManager`], **`OPCIONES`**, **`CRÉDITOS`**, **`SALIR`**) y pie `VER. 1.0.0 (ALPHA BUILD)` / `© 2026 NEX DEV TEAM • TODOS LOS DERECHOS RESERVADOS`. *(Sustituye definitivamente la regla antigua de "solo NEX sin texto".)*
  * En la **portada/banner del juego dentro del juego** (el que compra el protagonista): **`NEX — UN MUNDO SOSTENIDO POR EL NÚCLEO`** (pie de póster: *`ARTE DE CONCEPTO • UN VIDEOJUEGO DE AVENTURA Y MAGIA`*).
* **Género:** **RPG / JRPG 2D (prólogo en Móstoles) + 2.5D HD-2D (mundo de fantasía `Isla A1`) *pixel art* de aventura e *isekai***.
* **Inspiraciones visuales y de juego:**
  * Claridad, expresividad y carisma de **Pokémon** (estética refinada tipo DS / HD-2D).
  * Atmósfera, iluminación y contraste cromático de **Radiant Historia**.
* **Motor actual:** **Godot 4 estándar** (verificado recientemente en **Godot 4.7**, renderer **Vulkan Forward+**).
* **Contexto de repositorio:** GitHub privado/personal `Project-nex`, carpeta local de trabajo habitual `~/Projects/Code/Rpg` (con `.gitignore` excluyendo `.godot/`, cachés y `docs/lore`).
* **Exploración multiplataforma futura (solo referencia):** En conversaciones iniciales se exploró la posibilidad lejana de portar `NEX` a **Nintendo 3DS** (valorando *homebrew*, falta de trofeos globales en la consola y motores ligeros como Lua/LÖVE, C++/Raylib o TypeScript/Phaser 3). **El desarrollo activo es en Godot 4 a 1080p**; basta con mantener los datos y la lógica bien desacoplados del render (`JSON`/`Resource`).

---

## 2. HISTORIA, LORE Y MUNDO DE FANTASÍA (`NEX`)

### 2.1. Premisa y arranque (Mundo real → *Isekai*)
* El protagonista (**`Marcos`** o **`Héctor`**, estudiante residente en un barrio modelado a partir de **Móstoles, Madrid**) se despierta tarde el día de lanzamiento de su videojuego favorito: **`NEX`**.
* Pasa por su rutina matinal (vestirse, zapatillas, mochila, bajar en el ascensor `ORONA`, salir de la urbanización), camina por el barrio hasta el instituto, asiste a una clase aburrida, y al sonar el timbre se desvía por un callejón junto a `CaixaBank` hasta una **tienda retro de videojuegos** regentada por el **`Señor Misterioso`**, donde compra la copia de **`NEX`** con sus últimos **30 €**.
* Regresa a casa, inserta el juego en su **PC** *(en borradores iniciales se planteó usar una consola, pero se cambió a **PC** porque encaja con el *setup* de la habitación y permite mayor ambición visual)*.
* Justo cuando carga el banner de inicio de **`NEX`**, **un rayo cae sobre la antena/tejado del edificio**, provoca una sobrecarga eléctrica brutal en el ordenador y **absorbe físicamente al protagonista dentro del videojuego**, transportándolo a un mundo medieval mágico.

### 2.2. Geografía del mundo de fantasía (post-absorción)
* **Área habitable:** Un **cuadrado de 25 × 25 km**, estabilizado frente al caos exterior por un **Núcleo Radiomanático** flotante en el centro.
* **Isla central (`Isla A1`):** Con **forma de zorro blanco acurrucado**; alberga el **Núcleo Radiomanático** y funciona como zona inicial (**niveles 0–10**).
* **Islas de progresión (`A1 → A5`):**
  * Progresión geográfica de nivel **1 a 50** avanzando de **`A1` → `A2` → `A3` → `A4` → `A5`**.
  * **`Isla A5` (nivel 50):** Destino final, residencia del **mago arcano** causante del descontrol del maná.
* **Cuatro Torres / Anclas de maná:**
  * Estructuras estratégicas que sostienen el perímetro cuadrado habitable frente al **maná inestable exterior**.
  * Hay misiones para reparar o defender estas cuatro anclas.
  * *Nota sobre pequeña discrepancia entre notas antiguas:* Un primer resumen listó los sectores como **`S1, A2, S3, S4`**, mientras que el lore posterior los refiere como sectores secundarios **`S1, S2, S3, S4`**. **Verificar contra `docs/lore/`** antes de fijar sus nombres definitivos en el código.
* **Exterior del perímetro:** Zona de **maná inestable** plagada de **`Maníacos`** (criaturas/monstruos corruptos nacidos de ese maná).

### 2.3. Facciones y razas
* **Facciones enfrentadas:**
  * **`Nuclearis`:** Religión/facción protectora del Núcleo.
  * **`Nocleo`:** Culto antagonista que busca el caos / desestabilizar el Núcleo.
* **Razas confirmadas:**
  * **Humanos**
  * **Elfos**
  * **Enanos**
  * **Demonios** (**casi extintos**)
  * **Hombres Bestia**
  * **Arcanos**
  * **Maníacos** (surgidos del maná inestable)
  * **Monstruos** (fauna hostil del mundo de fantasía)

### 2.4. Objetivo principal del juego completo
* Subir del **nivel 1 al nivel 50** avanzando de **`Isla A1`** a **`Isla A5`**, mantener/reparar/defender las **cuatro anclas de maná**, navegar el conflicto **`Nuclearis` vs. `Nocleo`** y **derrotar al mago arcano en `Isla A5`** para restaurar el equilibrio del maná.

### 2.5. Alcance actual de desarrollo
* **Implementado y verificado:**
  1. **Nueva pantalla de título interactiva 1080p** con **`SaveManager`** (`user://save_slot_0.json` + `user://settings.cfg`), **`OptionsMenu`** (volúmenes, pantalla completa, profundidad de campo DoF, niebla volumétrica, velocidad de texto, FPS), **`CreditsPanel`** y **`FpsOverlay`**.
  2. **Prólogo completo en Móstoles (16 etapas)** con guion narrativo elevado, nuevo HUD **`ObjectiveCard`** (`ObjectiveManager` + `data/quests/objectives.json`), **mirador desde la ventana del dormitorio** (`window_lookout.tscn`), reparación integral de agujeros en Héctor/Marcos y *clipping* de góndolas en la tienda retro, y **cinemáticas ×100** (despertar, rayo prolongado en 3 actos ~3,3 s, sobrecarga/vórtice de 3 capas y absorción directa hacia Isla A1).
  3. **`Isla A1` completamente explorable en 2.5D a escala real 1:1 (`6,25 × 7,50 km` = `6250 × 7500 m`)**: llegada cinematográfica 3D (`IslaA1ArrivalCutscene`), **rework chibi 16-bit de 8 fotogramas fluidos** (`384×256`, `pixel_size = 0.03125` → **`16,0 texels/m`**, altura real `~1,75 m`, **pies calibrados a ras del suelo `IDLE_OFFSET_Y = 28,5` / `WALK_OFFSET_Y = 30,5`, *bob* no negativo y sombra a `y = +0,008 m`**) en `Player25D` con **cámara 3D libre 360° estilo *EthrA*** (`SpringArm3D`, rotación horizontal 360°, cabeceo `-8°..-72°`, zoom `4,5–18 m`, orientación de sprite reactiva al ángulo de cámara y velocidad realista `2,6 m/s` andar / `6,4 m/s` correr), **horizonte nítido sin *blur* exagerado** (`dof_mode = 0` por defecto + **niebla de profundidad estilo Minecraft mejorada** `FOG_MODE_DEPTH` `380–3600 m` en overworld y `260–2100 m` en ciudad), terreno en **120 *chunks* (`10×12`) con doble LOD** y **relieve montañoso suavizado (`VISUAL_HEIGHT_SCALE = 0,38` + compresión `0,90` por encima de `600 m`)**, cauces de ríos excavados sin cuadros blancos, texturas de montaña orgánicas (cero ladrillos), **`Ciudad Central` a escala real `Ø 1250 m` (`r = 625 m`)** con pavimento unificado en un único *mesh* (`city_ground_pixel_25d.gdshader`, **0 *Z-fighting***), 1 única posada emblemática, barrios exteriores `MultiMesh`, 16 `NPC25D` (a ras de suelo `offset = 28,5`, sombra `0,008 m`) y **4 puertas cardinales monumentales selladas (`N, S, E, O`)** con muralla de 144 segmentos, hojas abiertas, `[E]` + `Area3D` bidireccionales, **mapa 3D interactivo `[M]` estilo *Horizon Zero Dawn* con cartografía *pixel art* simplificada** (`unshaded` con sombreado direccional 4 bandas en espacio mundo `v_world_normal`, decodificación exacta `R=roca/G=hierba/B=arena/A=camino`, `glow_enabled = false`, cero quemado blanco, **4 puertas marcadas `N/S/E/O`** y **Fog of War negro persistente**), minimapa con las 4 puertas marcadas, **unificación visual total de UI** bajo **`NexPanel` / `nex_ui_theme.tres`**, y **Menú de Debug global `[O]` (`DebugMenu` autoload)** con saltos seguros (sin sobrescribir `user://save_slot_0.json`) a cualquier escena/hito, modo Vuelo + NoClip, multiplicador de velocidad `0,5×–15×` (2D y 3D) y herramientas de prueba.
* **Pendiente (NO diseñado todavía):** Islas exteriores **`A2–A5`** y sectores **`S1–S4`**, canon definitivo de las 3 zonas **`Civilización (Por determinar)`** y de la **`Casa del Ser Misterioso`**, sistema de combate completo (daño, enemigos, niveles 1–50), habilidades/magias, equipamiento, economía/tiendas funcionales, inventario general y banda sonora definitiva.

---

## 3. PERSONAJES, ESTADOS DE VESTIMENTA Y NPCs

### 3.1. Selección de protagonista (NO existe personalización)
El antiguo sistema de personalización (género, piel, pelo, ojos, ropa y zapatillas Nike Dunk tintables) fue **eliminado por completo**. Actualmente se elige entre **2 personajes predefinidos** configurados en **`data/characters/characters.json`**:

| Atributo | **`Marcos`** | **`Héctor`** |
| :--- | :--- | :--- |
| Rol en ficha | `MAIN CHARACTER / PROTAGONISTA` | `AMIGO / SECUNDARIO` |
| Curso (`{course}`) | **`2.º de Bachillerato`** | **`2.º de la ESO`** |
| Aspecto de calle | Pelo negro corto despuntado, ojos oscuros, chaqueta negra abierta sobre camiseta blanca, pantalón cargo negro, zapatillas negras/oscuras con *swoosh* y suela blanca (estilo Nike Dunk) | Pelo castaño claro rizado/ondulado, sonrisa, cadenita plateada fina, camiseta negra deportiva con 3 franjas azul claro en hombros y logo pequeño azul claro (estilo Adidas), pantalón negro recto, zapatillas negras con 3 rayas blancas |
| Aspecto en pijama | Pijama de rayas azules | Pijama propio (distinto a la ropa de calle) |
| Habitación inicial | `bedroom_marcos.tscn` | `bedroom_hector.tscn` |
| Puerta en `hallway.tscn` | Puerta izquierda **cercana** (manilla plateada): **ABIERTA** | Puerta izquierda **al fondo** (pasado el radiador): **ABIERTA** |
| Puerta del otro personaje | Puerta de Héctor: **CERRADA** (`"La puerta de Héctor está cerrada."`) | Puerta de Marcos: **CERRADA** (dispara **Easter Egg** de 3 llamadas) |

* **Paridad narrativa total:** Quitando nombre/sprite, la variable **`{course}`**, habitación inicial, estado abierto/cerrado de las puertas del pasillo, leve ajuste en el monólogo de clase y el *easter egg* de Marcos, **el resto de la historia es exactamente idéntico** elijas a Marcos o a Héctor.
* **Regla crítica de `{course}`:** Cuando el jugador es **`Héctor`**, **todos** los textos (diálogos, pistas, monólogo, NPCs, `objectives.json`) deben decir **`2.º de la ESO`** — jamás `"2.º de Bachillerato"`.
* **Separación visual estricta (Móstoles vs. Isla A1):**
  * **Mundo real (Móstoles, `scenes/prologue/`):** Sprites realistas `128×160` (`assets/sprites/characters/{marcos,hector}/`, `Player` 2D, 0 agujeros interiores reparados vía `tools/fix_hector_holes.gd`). **NO sustituir por chibi.**
  * **Mundo de fantasía (`Isla A1`, `scenes/world_a1/`):** Sprites **chibi 16-bit** (`assets/sprites/characters_a1/{marcos,hector}/`, celda `48×64` = `24×32` texels × 2, **`walk_sheet.png` 8×4 = `384×256` con zancada fluida verificada por diff de píxeles** + `idle_*` + `ready.png` + `attack.png`) en `Player25D` (`CharacterBody3D` + `AnimatedSprite3D`, **`pixel_size = 0.03125` → `16,0 texels/m`**, altura física `~1,75 m`). **Marcos** lleva detalle cian en el pecho y **espada**; **Héctor** lleva su camiseta deportiva negra con franjas azul claro y **bate de madera**. Accionable con **`[J]` / `[F]`** como *showcase* de ataque.

### 3.2. Estados de vestimenta (mutuamente excluyentes)
```gdscript
enum OutfitState { PAJAMAS, DRESSED_NO_SHOES, DRESSED_WITH_SHOES }
```
* `has_backpack: bool = false` (mochila equipada, integrada dentro del `YSort` del personaje en las 4 direcciones).
* **Reglas estrictas:**
  1. En `PAJAMAS`, **solo** se dibuja el pijama (cero capas de chaqueta/camiseta/pantalón de calle superpuestas o clipeando).
  2. En `PAJAMAS` y `DRESSED_NO_SHOES`, los pies deben mostrarse con un modelo de **calcetines *pixel art* sombreados y con volumen** (blanco roto `#D8D8D8`, sombras `#A0A0A0` / `#808080`, talón/empeine/ribete definidos) — **nunca** bloques blancos planos.
  3. En `DRESSED_WITH_SHOES`, lleva su calzado exacto según su lámina.
  4. Misma rejilla de píxeles, altura y punto de apoyo de los pies (`pivot` en centro inferior) entre todos los estados.

### 3.3. Easter Egg de la puerta de Marcos (jugando como `Héctor`)
Gestionado con `GameState.marcos_door_knocks: int = 0` (se resetea al reiniciar partida) al interactuar con la puerta cerrada de Marcos en `hallway.tscn`:
1. **Llamada 1:** Golpe + vibración de puerta + bocadillo de grito (`shout` — marco en picos urgente, hablante `Marcos`):
   > `"¡Sal, no me molestes que estoy en llamada en el Discord!"`
2. **Llamada 2:** Golpes más fuertes + vibración + micro-*screen shake* + `shout` tenso:
   > `"¡¿Otra vez?! ¡Te he dicho que estoy en llamada en el Discord! ¡Último aviso!"`
3. **Llamada 3+ (Mini-cutscene → Game Over):**
   * Bloqueo de input, Héctor orientándose hacia la puerta, pausa tensa + golpes/pasos al otro lado.
   * Bocadillo de grito furioso (picos rojos/oscuros, vibración fuerte):
     > `"¡¡QUE TE HE DICHO QUE ESTOY EN LLAMADA EN EL DISCORD, PESADO!!"`
   * **Disparo a través de la puerta:** sonido procedural contundente + destello (`PointLight2D`) + agujero de bala/astillas/humo + *hitstop* (~0,08 s) + *screen shake* + flash rojo breve.
   * Héctor cae abatido al suelo, zoom dramático y viñeta oscura → pantalla **`FIN DEL JUEGO`** (*`"No molestes a Marcos cuando está en llamada en el Discord."`*) con botón **`Reiniciar`** (reinicio limpio de todo `GameState`).

### 3.4. Otros personajes y NPCs del prólogo
* **`Ente Espectral`:** Ser flotante luminoso (`spectral_entity.gdshader`) que aparece tras el título **`NEX`** para presentar la selección entre `Marcos` y `Héctor` y despedir al elegido antes de sonar el despertador.
* **NPCs estáticos de la ruta (`static_npc.gd/.tscn`, `data/dialogue/route_npcs.json`):** 6–10 NPCs distribuidos sin bloquear caminos (vecinos, estudiantes, señora mayor, transeúnte, profesor, etc.) con líneas cotidianas variadas en español de España, `{course}` dinámico y selección aleatoria **sin repetir dos veces seguidas** la misma frase en el mismo NPC.
* **`Profesor` (en `classroom.tscn`):** Profesor barbudo con chaqueta de cuero negra señalando con rotulador azul la pizarra de **`INTEGRACIÓN POR PARTES`**.
* **NPCs del callejón (`data/dialogue/alley_npcs.json`):** 3–4 personajes urbanos **fumando porros** en `alley_corridor.tscn`, con humo en `GPUParticles2D`, brasa naranja pulsante (`PointLight2D`) y diálogos cortos/naturales de barrio (sin tono moralizante).
* **`Señor Misterioso` (`game_store_interior.tscn`):** Encapuchado de túnica oscura, barba gris y ojos blancos brillantes situado **estrictamente detrás del mostrador**. Vende `NEX` por **30 €**.

---

## 4. RECORRIDO COMPLETO DEL PRÓLOGO (17 ETAPAS / ESCENAS)

> **Nota de privacidad:** El mapa del prólogo está inspirado en calles y locales reales de **Móstoles (Madrid)** (`C. Granada`, `Av. Olímpica`, `Burger King`, `VIPS`, `Mercadona`, `CaixaBank`, puerta `5F`, ascensor `ORONA`). Si el proyecto se publica o comparte en abierto, valorar sustituir nombres reales de calle/puerta según prefiera el equipo.

### Etapa 1 — Pantalla de Título (`scenes/title/title_screen.tscn`)
* Fondo panorámico **1920×1080** (`assets/environments/title_screen_a1_bg.png`, limpiado con Nano Banana 3): Marcos sobre el acantilado contemplando Ciudad Central circular y el haz cian del Núcleo bajo el logotipo dorado **`NEX`** con gema azul central.
* Efectos vivos en tiempo real: *parallax* suave con el ratón (`±18 px X`, `±10 px Y`, fondo escalado `1.03`), `PointLight2D` pulsante en el haz del Núcleo y la gema de `NEX`, `GPUParticles2D` ascendentes y estrellas fugaces periódicas.
* Menú interactivo 1080p en español (`es-ES`): banner pulsante **`PULSA ENTER PARA COMENZAR`**, **`NUEVA PARTIDA`**, **`CONTINUAR`** (deshabilitado en gris sin guardado; activo con `SaveManager` para reanudar escenas 2D o 3D), **`OPCIONES`** (`OptionsMenu`), **`CRÉDITOS`** (`CreditsPanel`), **`SALIR`**, y pie `VER. 1.0.0 (ALPHA BUILD)` / `© 2026 NEX DEV TEAM • TODOS LOS DERECHOS RESERVADOS`.
* **`NUEVA PARTIDA`** → `arcane_transition.gdshader` → selección de personaje.

### Etapa 2 — Selección de Personaje (`character_select.tscn` / `spectral_creation.tscn`)
* `Ente Espectral` + 2 tarjetas grandes y nítidas a 1080p: **`Marcos`** y **`Héctor`** (retrato *pixel art* de busto recortado de sus láminas + vista previa animada *idle*/*walk*).
* Confirmar (`clic` / `Enter` / `Space`) → despedida usando `{player_name}` → sonido de despertador → **`eyelid_wakeup.gdshader`** + micro-*screen shake* → habitación inicial.

### Etapa 3A — Habitación de Marcos (`bedroom_marcos.tscn`)
* Suelo de lamas horizontales de madera, paredes crema.
* **Izquierda:** ventana doble de marco oscuro con haces matinales (`sunbeams.gdshader`) + póster anime colorido abajo izquierda.
* **Arriba:** escritorio blanco con **doble monitor** (editor de código + ventana lateral), alfombrilla granate, teclado mecánico compacto, ratón, micro en brazo, deck/controladora, **Nintendo Switch (Joy-Con azul/rojo)**, **torre PC negra con 3 ventiladores RGB**, subwoofer bajo escritorio y silla *gaming* negra/azul; a la derecha, cómoda alta de madera con receptor plateado Hi-Fi, subwoofer negro y 3 altavoces negros (2 satélite + 1 central).
* **Derecha:** **puerta abierta** al pasillo (arriba) y **armario corredero blanco** (abajo).
* **Suelo:** dos mancuernas oscuras **`5kg`**.
* **Abajo:** cama de madera horizontal, almohada oscura izquierda y edredón azul estampado con kanjis **`悟`** y emblemas rojo/amarillo.
* **Prop añadido:** despertador digital animado (`alarm_clock.png`, `alarm_pulse.gdshader`, pitido en bucle) sobre el escritorio + interacción **`[E] Mirar por la ventana`** (`WindowProp`) que abre **`scenes/prologue/window_lookout.tscn`** (vista panorámica de Móstoles con grúas torre y pista de fútbol, *parallax* `±10 px`, nubes/pájaros, brisa procedural y reacción de Marcos/Héctor).
* **Mañana:** despierta en `PAJAMAS`, salta de la cama, silencia alarma (opcional), interactúa con armario corredero → `DRESSED_NO_SHOES`, sale por arriba derecha (bloqueado en pijama).
* **Retorno con `NEX`:** NO dispara despertar ni alarma; habilita **`[E] Insertar NEX en el PC`**.

### Etapa 3B — Habitación de Héctor (`bedroom_hector.tscn`)
* Suelo de madera, paredes crema.
* **Izquierda:** **puerta con póster anime** (tipo Jujutsu Kaisen) en cara interior y manilla plateada (arriba) + **armario corredero blanco** (abajo). *(Nota sobre la mochila negra en el suelo de la referencia: borrarla con Nano Banana 3 o tratarla como decorativa `"Esa es otra mochila vieja, la del instituto la dejé en la entrada."` para no confundir con la mochila real de `entryway.tscn`).*
* **Arriba:** mapamundi, escritorio de madera con estantería superior blanca (libros, cajas Funko, figuritas, Poké Balls), monitor, teclado, ratón, torre PC negra y silla *gaming* roja/negra.
* **Derecha:** estantería alta blanca (libros, coche rojo, juguetes), cuadro pequeño, ventana (`[E] Mirar por la ventana` → `window_lookout.tscn`) y radiador blanco debajo.
* **Suelo / abajo derecha:** peluche grande de **pingüino**, cama con edredón azul de rombos y almohada azul oscura.
* **Prop añadido:** despertador digital en el escritorio. Mismo flujo de mañana y retorno con `NEX` que Marcos.

### Etapa 4 — Pasillo de Casa (`hallway.tscn`)
* Perspectiva de punto de fuga hacia un fondo oscuro superior, lamas verticales, radiador blanco + interruptores izquierda, puerta blanca hacia `entryway.tscn` en primer plano inferior.
* **Puertas dinámicas:**
  * Jugando como **`Marcos`**: puerta izquierda cercana **abierta** (se ve el edredón azul `悟`) → `bedroom_marcos.tscn`; puerta izquierda lejana (pasado el radiador) **cerrada**.
  * Jugando como **`Héctor`**: puerta izquierda cercana **cerrada** (Easter Egg de Discord); puerta izquierda lejana **abierta** (se ve su edredón azul) → `bedroom_hector.tscn`.
* **Puerta derecha (frente a cuarto de Marcos, manilla dorada):** Se llama **`Baño`** en **todos** los archivos, prompts y diálogos (NUNCA "habitación").
* **Escala ESTÁTICA y realista:** Usar `@export var hallway_player_scale: float` fijo en todo el pasillo (**no** encoger hacia la puerta de entrada). Altura objetivo del personaje: **~78 %–86 % de la altura de la hoja de la puerta** (cabeza claramente muy por encima de la manilla).

### Etapa 5 — Entrada de Casa (`entryway.tscn`)
* Fondo: paredes crema, madera horizontal; fondo superior con puerta cerrada + gran armario corredero blanco; **izquierda:** puerta del **`Estudio`** + radiador + interruptor; **abajo izquierda:** rascador de gato gris + **3 pares de zapatillas** (grises/blancas, negras, azul marino/blancas); **abajo centro:** doble puerta blanca acristalada (regreso a `hallway.tscn`); **abajo derecha:** consola baja blanca (flores, llaves, bandeja con foto y figurita amarilla) + puerta de la **`Cocina`**; **derecha:** **puerta principal blindada (`5F`, mirilla digital oscura, tirador dorado)**, zapatillas oscuras de casa y paragüero blanco (paraguas rojo y azul).
* **Nombres obligatorios:** Izquierda = **`Estudio`**; Abajo derecha = **`Cocina`**.
* **Prop añadido:** mochila escolar **`backpack.png`** claramente visible para recoger (`has_backpack = true`).
* **Interacciones:** zapatillas (`DRESSED_WITH_SHOES`), mochila (`has_backpack = true`), puerta principal (requiere `is_dressed && has_shoes && has_backpack`).
* **Animación obligatoria de puerta principal (`FrontDoor`):** nodo separado con `StaticBody2D`. **Bisagras en el borde vertical lejano** (no arriba); **DEBE girar horizontalmente en perspectiva** (`Polygon2D` en escorzo o frames), **JAMÁS** con `scale.y` / efecto persiana. Tanto la hoja como la luz fría blanca del rellano `5F` deben quedar **recortadas dentro del marco** (cero *clipping* fuera del borde derecho de pantalla).
* **Retorno con `NEX` (`returning_home_with_nex == true`):** aparece dentro de `5F` mirando a la izquierda (`DRESSED_WITH_SHOES`, `has_backpack = true`, `alarm_silenced = true`), diálogo automático único: `"Por fin en casa. Tengo unas ganas increíbles de jugar a NEX."`; bloquea volver a salir a la calle (`"Ya estoy en casa, ¡no voy a volver a salir sin probar NEX!"`).

### Etapa 6 — Pasillo del Edificio (`building_corridor.tscn`)
* Vista frontal **2.5D**: suelo de terrazo gris moteado, paredes blancas, tiras LED cálidas indirectas en el techo, **ascensor `ORONA`** metálico en el centro con marcador **`▲ 5`**, extintor rojo en vitrina (izquierda), botonera y papelera metálica (derecha), puertas **`5A`, `5B`, `5C`** (izq.) y **`5D`, `5E`, `5F`** (der.) con felpudos marrones. **`5F`** comparte la **mirilla digital oscura** de `entryway.tscn`.
* **Renderizado blindado anti-*clipping* del ascensor (fuera de `Y-Sort`, `z_as_relative = false`):**
  * `z_index = 10`: `ElevatorInterior`
  * `z_index = 11`: `ElevatorClipMask` (`clip_children = CanvasItem.CLIP_CHILDREN_ONLY`) → reparentar jugador y `contact_shadow` al cruzar el umbral.
  * `z_index = 20`: `LeftDoor` y `RightDoor` (paneles 100 % opacos `alpha = 255`, 2–4 px de solape central).
  * `z_index = 25`: marco exterior, pared frontal y panel **`▲ 5 → 4 → 3 → 2 → 1 → 0`**.
  * Respaldo: `player.visible = false` (+ sombra oculta) durante el descenso tras cerrar. Restaurar `scale = Vector2.ONE` y reparenting normal antes de salir a `building_exterior.tscn`.

### Etapa 7 — Exterior de la Urbanización (`building_exterior.tscn`)
* **ESTA ES LA IMAGEN MODELO (`5.Edificio exterior.jpg`)** que define el estándar de **calidad, contorno, paleta, perspectiva 3/4 top-down y cuadrícula de píxeles** de todos los mapas exteriores.
* Elementos: edificio blanco con terrazas acristaladas y placas solares + portal cubierto (izquierda), plaza con escaleras/setos/farolas, rampa de garaje subterráneo vallada, garita de vigilancia blanca, dos piscinas azules valladas, zona de calistenia (barras naranjas), parque infantil, pista de fútbol verde vallada con 4 focos, mesa de picnic, valla perimetral con **puerta peatonal** (acceso rojo pavimentado + señal de paso de peatones) y portón de vehículos, acera arbolada, paso de cebra y calle con coches (negro, blanco, rojo).
* **Puerta peatonal (`PedestrianGate`):** separada del fondo, `StaticBody2D` bloqueando cerrada; **`[E]`** suena portero/pestillo + chirrido metálico, gira las hojas visualmente sobre sus bisagras laterales y **desactiva la colisión solo al terminar de abrirse**.
* **Colisiones exhaustivas (verificables con `F3`):** todos los setos/arbustos, edificio, muros, hueco/petos de la rampa del garaje, garita, farolas, maceteros, picnic, parque, calistenia, vallados de piscina y pista, focos, árboles, coches y límites de mapa.
* **Modo *cutscene* del rayo (`cutscene_lightning = true`):** encuadra la azotea/placas solares sin jugador ni HUD para la secuencia final (ver Etapa 16).

### Etapa 8 — Parque / Descampado hasta `C. Granada`
* Cruza el parque/descampado por el camino de ladrillo rojo hacia el paso de cebra de **`C. Granada`** junto al edificio residencial/piscina.
* Debe igualar exactamente la nitidez, textura de hierba/árboles, escala y cuadrícula de **`5.Edificio exterior.jpg`** (**coches ~2–2,5× el ancho de hombros del personaje; aceras ~2–2,5× el ancho del personaje**).
* Contiene NPCs aleatorios y props (`farolas`, `papeleras`, `árboles`, `coches`) en `YSortRoot` con colisión en sus bases.

### Etapa 9 — Plaza entre `Burger King` y `VIPS` (`plaza_bk_vips.tscn`)
* **Geografía real verificada con imagen satelital:**
  1. Vienes desde el descampado y cruzas el **paso de cebra de `C. Granada`**.
  2. Entras en la plaza/calle que pasa **entre `Burger King`** (izquierda en vista de calle; sur en vista aérea, edificio con logo y bloque residencial `"LAS CAMELIAS"` detrás) **y `VIPS`** (derecha en vista de calle; su **puerta principal, terraza y rótulo rojo miran directamente hacia Burger King**).
  3. **NO** hay un `Mercadona` pegado a la derecha del `VIPS`.
* **Perspectiva cónica y escala dinámica:**
  * `@export var scale_at_bottom: float = 1.0`
  * `@export var scale_at_top: float = 0.4`
  * `@export var top_y_limit` / `bottom_y_limit` con barrera `StaticBody2D` sólida para que **el personaje jamás suba hacia los tejados ni al cielo**.
* Al fondo (zona de transición entre puerta de VIPS y curva de Burger King) → `mercadona_street.tscn`.

### Etapa 10 — Acera del `Mercadona` (`mercadona_street.tscn`)
* Gira por **`Av. Olímpica`**: el jugador **aparece por la derecha** y camina hacia la **izquierda (oeste)** frente al **`MERCADONA`** (fachada a la derecha/norte del sentido de la marcha, rótulo verde, cristaleras con carteles amarillos y cierre metálico a la derecha).
* **Oclusión *foreground* real:** Los **3 coches aparcados en primer plano** (gris izquierda, rojo centro, blanco derecha) están más cerca de la cámara; son nodos independientes (`YSort`/capa superior + colisión sólida en plazas) para que el jugador **camine estrictamente DETRÁS de ellos** sin flotar por encima.
* Salida izquierda: tras pasar el `Mercadona`, gira hacia la izquierda/abajo (en mapa aéreo) en dirección a **`CaixaBank`** y al instituto.

### Etapa 11 — Calle de `CaixaBank` (Desvío al Callejón)
* Esquina de **`CaixaBank`** (izquierda), **escalera y rampa de cemento** subiendo entre `CaixaBank` y el **muro de ladrillo cubierto de hiedra verde** (derecha, con caja eléctrica gris y señal de tráfico).
* **Control por `class_finished`:**
  * Si `class_finished == false`: bloquea las escaleras con bocadillo (`"Antes tengo que entrar al instituto, si no me quedo fuera de clase. Luego me paso por el callejón."`).
  * Si `class_finished == true`: transición a `alley_corridor.tscn`.

### Etapa 12 — Instituto y Clase (`school_exterior.tscn` → `classroom.tscn`)
* Entrar al instituto (`class_finished == false`) → *fade* + **`eyelid_wakeup.gdshader`** → **`classroom.tscn`** (POV sentado en pupitre trasero/central con cuaderno abierto, boli y estuche; ventanas luminosas a la izquierda con `sunbeams.gdshader` y motas; pizarra **`INTEGRACIÓN POR PARTES`**: $\int u\,dv = u\cdot v - \int v\,du$, $\int x\cdot e^x\,dx = x\cdot e^x - e^x + C$; profesor barbudo en chaqueta de cuero; pizarra digital derecha; compañeros).
* Monólogo interno corto (3–4 bocadillos, adaptado si es **`Marcos`** o **`Héctor`**) sobre aburrimiento y ganas de pillar hoy su juego favorito → **sonido procedural de timbre (~1,5 s)** → `GameState.class_finished = true` → salida automática al exterior del instituto.
* **Post-clase:** `school_exterior.tscn` cambia automáticamente a **`school_exterior_closed_bg.png`** (editado con Nano Banana 3: **puerta completamente cerrada** + `StaticBody2D` sólido). Comentario al interactuar: `"La puerta del instituto ya está cerrada. ¡Ahora directo a por el juego!"`.

### Etapa 13 — Pasillo del Callejón (`alley_corridor.tscn`)
* Edificios de ladrillo con soportales a ambos lados, puerta verde acristalada, cierre metálico blanco, grafiti en ladrillo, **contenedor verde** y **moto/scooter gris** (ambos en `YSortRoot` con colisión en base).
* Entrada por **oeste (izq.)** desde escaleras de `CaixaBank`; avance hacia **este (der.)** → `alley_game_store_plaza.tscn`.
* **3–4 NPCs fumando porros** (Nano Banana 3, cuadrícula unificada, humo `GPUParticles2D`, brasa naranja `PointLight2D`, `data/dialogue/alley_npcs.json`).

### Etapa 14 — Plaza del Callejón — Tienda Retro (`alley_game_store_plaza.tscn`)
* **Versión actualizada:** Patio en U de ladrillo y tierra batida, máquina arcade izquierda, rótulo neón **`VIDEOJUEGOS`** + rayo sobre **fachada retro de madera** (puerta con rombo, felpudo `ENTRADA`, escaparate iluminado y cartel de esfera/estrella azul a la derecha; sustituye a la versión anterior con puerta morada abierta).
* **Misma lógica que `plaza_bk_vips.tscn`:** `depth_scale` (`scale_at_bottom` / `scale_at_top`), **`top_y_limit` estricto** impidiendo subir a la fachada o al cielo, colisión en paredes en U y máquina arcade.
* Entrar por la puerta (sonido de puerta de madera + campanilla) → `game_store_interior.tscn`.

### Etapa 15 — Interior de la Tienda Retro (`game_store_interior.tscn`)
* Techo de vigas de madera, 3 lámparas verdes colgantes + telarañas; **pared izquierda:** 3 pósters retro, **3 arcades** (azul, amarilla, morada), mesita con TV CRT + consolas; **fondo:** baldas con consolas/cajas/máscaras/reliquias, 2 estanterías anchas, **expositor vertical amarillo/naranja `NUEVO HOY / LANZAMIENTO`** con cajas azules brillantes de `NEX`, caja eléctrica y **póster grande de `NEX`** sobre el mostrador; **centro:** **3 góndolas/estanterías alargadas (*aisles*)**; **derecha:** mostrador curvo con vitrina, caja registradora antigua, bloc, PC CRT beige + ratón y **`Señor Misterioso`** detrás del mostrador; **extremo derecho:** puerta de madera con campanilla + felpudo `ENTRADA / BIENVENIDO`.
* **`YSortRoot` estricto:** Las 3 estanterías, el mostrador (dejando al `Señor Misterioso` detrás del cristal), el expositor amarillo, las 3 arcades y la TV CRT llevan su `y_sort_origin` en la base del suelo + `StaticBody2D` compacto.
* **Flujo exacto:**
  1. Bienvenida automática: **`Señor Misterioso`**: `"Buenos días, bienvenido a la tienda retro."` → Protagonista: `"Buenos días."` → pensamiento: `"Tengo que encontrar NEX... Es mi juego favorito y por fin sale hoy."`
  2. Wallet en UI: **`30 €`** (los únicos euros que lleva el protagonista).
  3. Recoger **`NEX`** en el expositor amarillo **`NUEVO HOY / LANZAMIENTO`** (`has_nex_game = true`).
  4. Pagar en caja al `Señor Misterioso` → **`money_eur = 0`**, **`nex_paid = true`**, sonido de caja registradora (*cha-ching!*), advertencia críptica.
  5. Salir por la puerta (bloqueada sin cogerlo y sin pagarlo) → `returning_home_with_nex = true` → transición directa a **`entryway.tscn`** dentro de `5F`.

### Etapa 16 — Clímax del Prólogo ×100: Banner `NEX` → Rayo (3 Actos) → Chispas → Absorción → Isla A1
1. Caminar desde `entryway.tscn` → `hallway.tscn` → habitación propia (`bedroom_marcos.tscn` o `bedroom_hector.tscn`).
2. Interactuar con el PC → oculta HUD, bloquea input, orienta al personaje mirando al monitor (`up`), sonido de lector/arranque PC.
3. Muestra el **banner de `NEX`** en la(s) pantalla(s) del PC con luz cian y zoom progresivo + diálogo de emoción.
4. Corte cinematográfico a **`building_exterior.tscn`** (`cutscene_lightning = true`): **secuencia prolongada en 3 actos (~3,3 s)** con *letterbox*, nubes tormentosas oscureciéndose, presagio eléctrico con chisporroteo en la azotea, **3 impactos reales de rayo en cascada** (`play_thunder_epic()`), destellos en balcones/placas solares, *hitstop* + *screen shake* y estela de humo/ozono.
5. Regreso a la habitación: apagón y parpadeo eléctrico, salto/recoil del personaje + icono **`¡!`** + grito de reacción.
6. **Sobrecarga del PC ×100:** chispas/arcos eléctricos, **vórtice de 3 capas** (`pc_vortex.gdshader` + anillos + partículas) y *screen shake* creciente.
7. **Absorción completa** (mediante clon visual para no corromper el `Player` al reiniciar) hacia el centro del monitor → flash cian-blanco expansivo (`arcane_transition.gdshader`) → **transición directa a `scenes/world_a1/isla_a1_overworld.tscn`** (guardado automático al aterrizar; ya no termina en pantalla "Continuará").

### Etapa 17 — `Isla A1` Overworld 2.5D a Escala Real 1:1 (`scenes/world_a1/isla_a1_overworld.tscn`)
* **Llegada cinematográfica (`IslaA1ArrivalCutscene`):** apertura de párpados en el claro mirador al sur de Ciudad Central (`(0, 720)`), órbita de cámara 3D revelando la muralla circular (`Ø 1250 m`) y el haz cian de la Torre del Núcleo, diálogo de asombro, presentación del `ObjectiveCard` y auto-guardado en `SaveManager`.
* **Escala real 1:1 y topografía (`6,25 × 7,50 km` = `6250 × 7500 m`):** `WORLD_SCALE_FACTOR = 1.0`, **120 *chunks* (`10×12`) con doble LOD** (`subdiv = 18` hasta `1850 m`, `7` hasta `7400 m`), ríos excavados en cauce real (`-3,4 m` lecho / `-0,90 m` lámina continua con `water_pixel_25d.gdshader` sin bloques blancos), texturas de montaña orgánicas (`cliff_rock.png`, `high_mountain_rock.png`, `riverbed_pebbles.png`, **cero ladrillos**), niebla atmosférica de profundidad estilo *EthrA* (`115–2650 m`), árboles 3D cruzados en X por *buckets* regionales y anillo dinámico de hierba junto al jugador.
* **Cámara libre 2.5D estilo *EthrA* (`Player25D`):** `SpringArm3D` 360° yaw, cabeceo `-8°..-72°` (defecto `-22°`), zoom rueda `4,5–18 m` (defecto `8,5 m`), `FOV = 44°`, `near = 0,25`, `far = 6500`, `WASD` relativo al plano de cámara, cambio dinámico de dirección de sprite (`up`/`down`/`left`/`right`) según el ángulo entre cámara y rumbo del personaje, y opciones de sensibilidad / invertir Y / clic derecho en `OptionsMenu` + `SaveManager`. Velocidad realista: **`2,6 m/s` andando / `6,4 m/s` corriendo**.
* **Hitos construidos (`A1LandmarksBuilder`):** muralla circular exterior de Ciudad Central (`Ø = 1250 m`, 4 puertas cardinales bidireccionales), **3 Puertos** (`Puerto Noroeste`, `Puerto Este`, `Puerto Sur`), **3 zonas fronterizas neutras `Civilización (Por determinar)`**, **3 Obeliscos exteriores** (`tp_noroeste`, `tp_este`, `tp_sur`, cada uno despeja un radio de `1,65 km` del Fog of War al estilo *Cuellilargo*) y **`Casa del Ser Misterioso`** en el cabo noreste.
* **Mapa 3D `[M]` estilo *Horizon Zero Dawn* (`IslaA1Map`) y HUD unificado (`NexPanel`):** `SubViewport` 3D aislado (`own_world_3d = true`), relieve 3D iluminado con `map_3d_hzd.gdshader`, **Fog of War negro persistente** (`a1_fog_rle` en `GameState` + `SaveManager`), desplazar/zoom/inclinar/orbitar, pestañas HZD (`MAPA` activa + otras *"Próximamente"*), filtros `[F]`, centrar `[C]`, marcador propio `◆` `[X]` enlazado a la brújula superior 3D, y viaje rápido `[Enter]`. Minimapa HD-2D a escala real activable desde `OptionsMenu` (`show_minimap`).

### Etapa 18 — `Ciudad Central` 2.5D a Escala Real (`scenes/world_a1/ciudad_central_a1.tscn`)
* Plan urbano documentado en **`docs/ciudad_central_plan.md`** (**`Ø = 1250 m`**, `r = 625 m`): **1 única posada emblemática** (`Posada & Taberna "El Descanso del Viajero"`), pavimento completo renderizado en un **único *mesh* (`CityCobblestoneBase` + `city_ground_pixel_25d.gdshader`) sin planos superpuestos ni *Z-fighting***, núcleo central con 10 servicios/comercios + 4 plazas ajardinadas + `Torre del Núcleo` + `Teletransporte Central (tp_central)`, barrios exteriores procedurales `MultiMesh` (casas Tudor, tejados y patios arbolados 3D), **16 `NPC25D`** y **4 puertas cardinales** (`±598 m`) hacia `isla_a1_overworld.tscn`.

---

## 5. `GameState`, `SaveManager`, `ObjectiveManager`, `ObjectiveCard` Y `DebugMenu` (`[O]`)

**7 Autoloads registrados en `project.godot`:** `GameState`, `AudioManager`, `DialogueManager`, `SceneManager`, `SaveManager`, `ObjectiveManager`, `DebugMenu` (`res://src/ui/debug_menu.tscn`, tecla `[O]`, `layer = 110`, estilizado 100 % con `NexPanel`, protección `SceneManager.suppress_autosave_once` para no pisar `user://save_slot_0.json`).

Variables persistentes principales en `GameState` (guardadas/restauradas vía `SaveManager` en `user://save_slot_0.json` y reseteadas en `reset_new_game()`):
* `selected_character`: `"marcos"` | `"hector"`, `player_name`, `course` (`"2.º de Bachillerato"` | `"2.º de la ESO"`), `outfit_state` (`OutfitState`), `has_backpack`, `alarm_silenced`, `window_lookout_seen`, `marcos_door_knocks`, `class_finished`, `visited_alley`, `money_eur` (`30 → 0`), `has_nex_game`, `nex_paid`, `returning_home_with_nex`, `entered_home_with_nex_dialogue_done`, `absorption_cutscene_done`, `is_in_isla_a1`, `a1_arrival_played`, `unlocked_teleports` (`Array[String]`), `current_position_3d` (`Vector3`), `play_time_seconds`, `text_speed`.

**Nuevo cartel de objetivo (`ObjectiveCard` + `ObjectiveManager` + `data/quests/objectives.json`):**
* Marco *pixel art* azul pizarra con esquinas cobrizas, gema cian, cabecera **`✦ OBJETIVO ✦`**, título dorado en mayúsculas (`RUTINA DE LA MAÑANA`, `CAMINO AL INSTITUTO`, `EL LANZAMIENTO DE NEX`, `RUMBO AL NÚCLEO (ISLA A1)`), casilla `□/☑`, subtarea blanca adaptable a cualquier longitud y contador cian `[X/Y]`. Sincronizado automáticamente con `GameState.state_changed` y serializado en `SaveManager`.

---

## 6. ARQUITECTURA TÉCNICA EN GODOT 4

### 6.1. Configuración de `project.godot`
* **Renderer:** `Forward+` (`WorldEnvironment` con Glow/Bloom calibrado para no quemar píxeles).
* **Viewport:** **`1920 × 1080`** nativo (verificar `window/size/window_width_override` y `height_override` para que la ventana de depuración no se quede atrapada en `1280×720` ni `640×360`).
* **Stretch:** `mode = "canvas_items"`, `aspect = "keep"`.
* **Nítidez dual (2D y 2.5D HD-2D):**
  * Sprites, fondos, texturas 3D y props *pixel art*: **`Nearest` / `filter_nearest`**, importación **`compress/mode = 0` (`Lossless`)**, **`mipmaps/generate = false`** y **`detect_3d/compress_to = 0`** (obligatorio en Godot 4 para que las texturas 3D no sufran compresión VRAM con pérdida).
  * **Densidad de *texel* 3D unificada (`ISLA_A1_ARCHITECTURE.md`):** **`TEXELS_PER_METER = 16.0`** → sprites chibi/NPC/props `2×2` con **`pixel_size = 0.03125`** (altura hero `~1,75 m`), 20 texturas 3D `64×64` con **`WORLD_UV_SCALE = 0.25`** (cero *mixels*).
  * **Regla permanente de UI (`NexPanel` + `nex_ui_theme.tres`):** **TODOS** los menús, pop-ups, carteles de zona, prompts `[E]`, contador de FPS, brújula, diálogo, opciones, créditos y mapa 3D DEBEN heredar obligatoriamente el estilo *pixel art* de `ObjectiveCard` y el minimapa (fondo azul pizarra oscuro `#131c28–#1b2736`, bordes **rectos sin redondear** `corner_radius = 0`, doble bisel metálico, esquinas cobrizas/bronce remachadas y gema cian pulsante en paneles completos). **PROHIBIDO** usar cajas redondeadas translúcidas con borde cian fino o solapar HUDs (`>= 48 px` libres en `1920×1080`).
  * Textos y UI vectorial: renderizado nítido a **1080p** (fuente/tamaño nativo alto, nunca `Label` pequeño ampliado con `scale`).

### 6.2. Árbol de carpetas (`res://`)
```text
res://
├── project.godot
├── verify_project.gd
├── docs/
│   ├── lore/                     # NO TOCAR (puede venir de Obsidian)
│   └── nano_banana_prompts.md    # Prompts pendientes si no hay acceso directo a Nano Banana 3
├── assets/
│   ├── environments/             # Fondos + capas foreground/oclusores de todas las escenas
│   ├── sprites/
│   │   ├── characters/marcos/    # pajamas, dressed_no_shoes, dressed_with_shoes, backpack, retrato
│   │   ├── characters/hector/    # pajamas, dressed_no_shoes, dressed_with_shoes, backpack, retrato
│   │   ├── npcs/                 # Ruta + callejón (fumando) + Señor Misterioso
│   │   ├── entities/             # Ente Espectral
│   │   ├── props/                # alarm_clock, backpack, puertas, coches, farolas, papeleras, estantes
│   │   ├── vfx/                  # Rayo, chispas, vórtice, caja/banner NEX
│   │   └── ui/                   # Marcos, [E], flecha diálogo, iconos
│   ├── lights/                   # Texturas radiales / conos de luz
│   └── audio/                    # Opcional (SFX principales procedurales)
├── data/
│   ├── characters/characters.json
│   └── dialogue/                 # classroom.json, route_npcs.json, alley_npcs.json, game_store.json, etc.
├── shaders/                      # Ver lista abajo
├── src/
│   ├── autoload/
│   │   ├── game_state.gd
│   │   ├── scene_manager.gd      # Cambios animados + SpawnPoint (Marker2D) + init síncrono
│   │   ├── dialogue_manager.gd   # Cola global, typewriter, {player_name}, {course}, modo shout
│   │   └── audio_manager.gd      # AudioStreamWAV procedural
│   ├── core/                     # Carga de estados/sprites (sin personalización antigua)
│   ├── player/                   # player.gd + player.tscn (CharacterBody2D, contact_shadow, Y-Sort)
│   ├── interactables/            # interactable.gd, door_transition.gd, story_prop.gd, static_npc.gd
│   ├── cutscenes/                # nex_absorption_cutscene.gd (+ lógica rayo/disparo Marcos)
│   └── ui/                       # dialogue_box (centrado + shout), interact_prompt [E], objective_hint, wallet, game_over
├── scenes/
│   ├── title/
│   ├── character_creation/
│   └── prologue/                 # Todas las escenas del prólogo
└── tools/
    └── normalize_pixel_grid.py   # Normalización de cuadrícula, nearest-neighbor y alfa limpio
```

### 6.3. Shaders, Controles, Cámara y Audio
* **Shaders (`res://shaders/` y `res://shaders/world_3d/`):** 2D (`title_core`, `arcane_transition`, `spectral_entity`, `eyelid_wakeup`, `room_transition`, `sunbeams`, `alarm_pulse`, `atmosphere_vignette`, `pc_vortex`) + 5 shaders espaciales HD-2D (`terrain_pixel_triplanar`, `water_pixel_hd2d`, `waterfall_pixel_hd2d`, `core_beam_hd2d`, `foliage_billboard_hd2d`) y gestor `HD2DEnvironment` (`OVERWORLD_SUNLIT`, `CIUDAD_CENTRAL`, `MOUNTAIN_HIGHLAND`, sincronizado con `SaveManager` para DoF y niebla volumétrica).
* **Controles:** `WASD` + **Flechas** (`Shift` trote/carrera), interacción **`E` / `Space` / `Enter`**, avance de diálogo centrado **`Space` / `Enter` / `E` / clic**, ataque *showcase* en Isla A1 **`J` / `F` / clic**, mapa interactivo de Isla A1 **`M` / `Tab`**, cámara 3D **`Q` / `R` / rueda ratón**, opciones **`Esc`**, debug de colisiones 2D **`F3`**.
* **Cámara:** `Camera2D` con `position_smoothing`, límites exactos al mapa (cero franjas negras) y **`reset_smoothing()`** tras cada cambio de escena o teletransporte.
* **Audio procedural (`AudioStreamWAV`):** alarma, voces/blips (Ente vs. protagonista), clics UI, ropa, calzado, cremallera, pasos por superficie (madera, terrazo, losa/asfalto, tierra), puertas, portero automático/chirrido metálico de valla, `ORONA` (botón, *ding*, motor), golpes violentos y disparo, timbre de instituto (~1,5 s), campanilla de tienda retro, caja registradora (*cha-ching!*), lector/ventilador PC, trueno/rayo, cortocircuito/chispas, implosión etérea.

---

## 7. ESTÁNDAR *PIXEL ART* Y CÓMO CONSTRUIR ESCENARIOS Y ANIMACIONES

1. **Referencia maestra de estilo:** **`building_exterior.tscn` (`5.Edificio exterior.jpg`)** marca el grosor de contorno oscuro suave, iluminación matinal diagonal, paleta limpia, perspectiva **3/4 top-down** y densidad de píxel (*texel*) de todo el exterior.
2. **Cuadrícula única (cero *mixels*):**
   * Todos los fondos, NPCs, props (`alarm_clock`, `backpack`, coches, farolas, papeleras) y sprites deben pasar por **`tools/normalize_pixel_grid.py`** para compartir el mismo `pixel_block_size` con escalado *nearest-neighbor* y bordes alfa duros (`0` o `255`).
3. **Recorte de fondos sin agujeros:**
   * **SIEMPRE** usar ***flood fill* conectado desde los 4 bordes exteriores** para retirar fondos de sprites y props. **PROHIBIDO** borrar por *chroma key* o umbral de color global (eso perfora el blanco/gris/azul claro de zapatillas, calcetines y pijamas).
   * Incluir comprobación automática en Python / `verify_project.gd` que detecte píxeles interiores `alpha < 255` rodeados de píxeles opacos.
4. **Regla de `YSortRoot` (profundidad real):**
   * Todos los objetos verticales que puedan tapar al personaje (farolas, papeleras, árboles, bancos, coches en primer plano, contenedor verde, moto, las 3 góndolas y mostrador de la tienda) se separan en nodos independientes hijos del **mismo contenedor `y_sort_enabled = true`** que el `Player` y los NPCs.
   * Su `position.y` / `y_sort_origin` va **en la línea exacta donde tocan el suelo**.
   * **`Player`, su `Sprite2D`, `contact_shadow` y la `backpack` deben usar `z_index = 0` y `z_as_relative = true`** (salvo durante la secuencia blindada del ascensor `ORONA` o capas especiales).
5. **Perspectiva de escenarios (3 reglas distintas según la escena):**
   * **Top-down / 3/4 normal** (`bedroom_*`, `entryway`, `building_exterior`, parque, `alley_corridor`, `CaixaBank`): escala fija proporcional a coches/puertas/aceras.
   * **Interior pasillo de casa** (`hallway.tscn`): **escala ESTÁTICA** (~78 %–86 % de altura de puerta).
   * **Perspectiva cónica frontal con fuga** (`plaza_bk_vips.tscn`, `alley_game_store_plaza.tscn`): **`depth_scale` interpolada (`scale_at_bottom → scale_at_top`)** + **`top_y_limit` sólido** impidiendo subir hacia tejados o cielo.
6. **Animaciones *pixel art* (aprendizajes de la comunidad indie/*vibecoding*):**
   * **Nano Banana 3** funciona muy bien para **fondos, retratos de busto, ediciones estáticas de puertas y *props***, pero suele fallar al generar hojas de animación consistentes (parpadeo, *wobble*, cambio de ropa entre frames).
   * Si en el futuro se necesitan nuevas animaciones desde cero, las alternativas más fiables son: **PixelLab** (esqueleto + 4/8 direcciones), **Retro Diffusion** (`1X` nativo + bloqueo de paleta), **SpriteCook / SpriteLab / Ludo.ai / Sprixen**, flujo **3D→2D (Tripo AI → Mixamo *In-Place* → render Python ortográfico en Blender)**, o editar 4 frames de brazos/piernas a mano en **Aseprite** (también vía MCP).
   * Parámetros de Godot 4: **4 frames @ 6–8 FPS** para sprites `16–32 px`; **8 frames @ 10–12 FPS** para `48–64 px`; *bob* vertical de torso **`1–3 px`** con retraso de 1 frame en cabeza/pelo/mochila; sincronizar velocidad del `CharacterBody2D` con la zancada real en píxeles para evitar *foot sliding*. **Nunca** aplicar `scale.x` ni `skew` a las piernas.

---

## 8. LISTA NEGRA DE ERRORES YA SUFRIDOS (NO REPETIR JAMÁS)

1. **Baja resolución o `1280×720` por *override*:** Mantener `1920×1080` real y UI nítida.
2. **Botones/textos *baked-in* en el fondo de la pantalla de título o `CONTINUAR` habilitado sin guardado:** Usar el fondo limpio `title_screen_a1_bg.png` y controlar `CONTINUAR` exclusivamente vía `SaveManager.has_save()`.
3. **Residuos del personalizador eliminado:** Cero referencias a `data/customization/`, *swatches*, *tinting* de Nike Dunk, etc.
4. **Mezclar sprites chibi con Móstoles o realistas con Isla A1:** Móstoles usa estrictamente `assets/sprites/characters/`, e Isla A1 usa estrictamente `assets/sprites/characters_a1/`.
5. **Compresión VRAM o *mixels* en 2.5D:** Exigir siempre `TEXELS_PER_METER = 16.0`, `pixel_size = 0.03125`, `WORLD_UV_SCALE = 0.25`, `filter_nearest`, `compress/mode=0`, `mipmaps/generate=false` y `detect_3d/compress_to=0`.
6. **Tres posadas redundantes en Ciudad Central o inventar canon para `Civilización (Por determinar)` / `Casa del Ser Misterioso`:** Mantener **1 única posada** (`Posada & Taberna "El Descanso del Viajero"`) y plazas fronterizas estrictamente neutras.
7. **Cuadros blancos opacos en ríos / agua 3D:** Excavar el lecho fluvial en la malla de terreno (`RIVER_CARVE_DEPTH_M = 3.4`), bajar la lámina continua de río (`-0.90 m`) y acotar la espuma en `water_pixel_25d.gdshader` solo a la orilla real (usando `abs(view_pos.w)` y vértices de profundidad de ribera).
8. **Texturas de ladrillo en montañas:** `cliff_rock.png` y `high_mountain_rock.png` deben ser estratos rocosos orgánicos diagonales/irregulares — jamás hiladas rectangulares ni mortero.
9. **Z-fighting en el suelo de Ciudad Central:** Prohibido apilar planos/discos/avenidas coplanares a milímetros de distancia; todo el pavimento va en un único disco con `city_ground_pixel_25d.gdshader` + `Camera3D.near = 0.25`.
10. **Cajas redondeadas translúcidas cian, `ObjectiveCard` cortado a la izquierda o pop-ups solapados:** Usar exclusivamente `NexPanel` / `nex_ui_theme.tres` (`corner_radius = 0`), anclar `ObjectiveCard` a `x >= 28` y mantener `>= 48 px` libres respecto a `ZoneBanner` (centrado) y `FpsOverlay` (arriba derecha).
4. **Habitaciones mal nombradas:** Izquierda de entrada = **`Estudio`**; abajo derecha de entrada = **`Cocina`**; derecha del pasillo frente a Marcos = **`Baño`**.
5. **Héctor mostrado como `2.º de Bachillerato`:** Siempre **`2.º de la ESO`** usando `{course}`.
6. **Personaje diminuto en habitaciones o pasillo / encogimiento dinámico en `hallway.tscn`:** Mantener escala estática realista en `hallway.tscn` y proporcional en ambos cuartos.
7. **Personaje gigante durante ~1 segundo tras salir del ascensor `ORONA`:** Inicializar `scale`, `position`, `camera.zoom`, `reset_smoothing()` y `objective_hint` **síncronamente antes** del fundido de entrada (y resetear escala tras `reparent()`).
8. **Personaje o sombra clipeando por delante de las puertas del ascensor `ORONA`:** Usar `z_as_relative = false`, `ElevatorClipMask` (`CLIP_CHILDREN_ONLY`), puertas 100 % opacas con solape y `player.visible = false` al cerrar.
9. **Puerta principal de `entryway.tscn` abriéndose verticalmente (`scale.y`) o filtrando luz azul fuera del borde derecho:** Girar horizontalmente sobre bisagras verticales dentro del recorte exacto del marco.
10. **Valla peatonal exterior atravesable sin animación:** `StaticBody2D` sólido hasta terminar el giro visible sobre bisagras.
11. **Setos, farolas, papeleras, rampa de garaje o coches atravesables:** Revisar cada base con `F3`.
12. **Agujeros transparentes dentro de piernas/tobillos/calcetines/pijama:** Prohibir borrado global por color; usar solo *flood fill* exterior + test automático de píxeles interiores.
13. **Ropa de calle clipeando sobre el pijama:** Usar exclusivamente `enum OutfitState`.
14. **Pies como bloques blancos planos sin zapatillas:** Dibujar calcetines sombreados con volumen.
15. **Piernas yendo hacia atrás (*moonwalk*) o pies estrechándose al caminar:** Prohibir deformación horizontal/`skew`/UV en piernas; verificar orden cíclico de frames (`left`/`right` acorde al signo de `velocity.x`).
16. **Mochila dibujándose encima de farolas o papeleras:** Mismo `z_index = 0` (`z_as_relative = true`) que el cuerpo dentro de `YSortRoot`.
17. **Parque con baja resolución, *mixels* y personajes más grandes que coches o tan anchos como la acera:** Seguir estrictamente `5.Edificio exterior.jpg`.
18. **`Mercadona` mal colocado a la derecha del `VIPS`:** El recorrido real es: descampado → paso de cebra `C. Granada` → recto entre `Burger King` y `VIPS` → girar por `Av. Olímpica` → `Mercadona` en pared derecha → seguir y girar a la izquierda hacia `CaixaBank`/instituto.
19. **Jugador caminando hacia el cielo o tejados en escenas con perspectiva cónica:** Usar `top_y_limit` y barrera `StaticBody2D` en `plaza_bk_vips` y `alley_game_store_plaza`.
20. **`objective_hint` desactualizado:** Ej. mostrar `"Llama al ascensor ORONA"` estando ya en la calle.
21. **Modificar animaciones de caminar que ya funcionan correctamente.**

---

## 9. DECISIONES DESCARTADAS (PARA NO REVERTIR)

* **Personalizador de personaje** (género, piel, peinado, ojos, camiseta, sudadera, pantalones, tintado por zonas de Nike Dunk) → **Descartado.** Sustituido por `Marcos` / `Héctor`.
* **Consola como dispositivo que absorbe al protagonista** → **Descartado.** Es el **PC** de su habitación.
* **Pantalla de título mínima sin menú ("solo NEX")** → **Sustituida** por la nueva pantalla panorámica interactiva de Isla A1 (`NUEVA PARTIDA` / `CONTINUAR` / `OPCIONES` / `CRÉDITOS` / `SALIR`).
* **Cierre de demo en `"Fin de esta parte — Continuará"` tras la absorción en el PC** → **Sustituido** por transición directa y llegada cinematográfica a **`Isla A1` en 2.5D HD-2D** (`isla_a1_overworld.tscn` + `ciudad_central_a1.tscn`).
* **3 posadas repetidas en Ciudad Central** → **Descartadas.** Unificadas en **1 única posada emblemática** (`Posada & Taberna "El Descanso del Viajero"`).

---

## 10. SISTEMAS PENDIENTES DE DISEÑO (NO ASUMIR COMO DECIDIDOS)

* Diseño detallado de las islas **`A2–A5`** y sectores **`S1–S4`** (aclarar también `S1/A2/S3/S4` vs. `S1/S2/S3/S4`).
* Canon definitivo de las 3 zonas **`Civilización (Por determinar)`** de Isla A1 y papel/identidad secreta del **`Señor Misterioso`** (`Casa del Ser Misterioso`).
* Sistema de combate completo (daño, enemigos/Maníacos, progresión niveles 1–50), habilidades, magias, equipamiento, tiendas funcionales e inventario general.
* Banda sonora / música definitiva (actualmente se usa audio procedural `AudioStreamWAV`).

---

## 11. PROTOCOLO DE VERIFICACIÓN OBLIGATORIO EN CADA PASE

1. Ejecutar la suite completa de 5 comprobaciones y exigir **0 errores**:
   - `python3 tools/audit_sprite_holes.py` (0 agujeros interiores y 0 píxeles semitransparentes).
   - `python3 tools/audit_chibi_walk_diff.py` (8 fotogramas fluidos en Marcos y Héctor con movimiento real de pies en las 4 direcciones).
   - `python3 tools/audit_texel_density.py` (`TEXELS_PER_METER = 16.0`, `Lossless`, sin *mipmaps*, `detect_3d/compress_to=0`, `1920×1080`, 6 autoloads).
   - `HOME=/tmp godot --headless --path . --script res://tools/verify_project.gd` (prólogo + título + `SaveManager` + Fog of War + `ObjectiveCard` sin recorte + `WindowLookout` + cinemáticas + `Player25D` cámara libre 360° + `Isla A1` 1:1 + `Ciudad Central` sin Z-fighting + mapa 3D HZD + minimapa + `NexPanel` sin solapamientos).
   - `HOME=/tmp godot --headless --path . --quit`.
2. Verificar siempre ausencia de regresiones en `Marcos` (`2.º de Bachillerato`) vs. `Héctor` (`2.º de la ESO`), `Estudio`/`Cocina`/`Baño`, ascensor `ORONA`, puerta principal, valla exterior, tienda retro sin *clipping*, separación estricta de sprites Móstoles vs. Isla A1, y `docs/lore/` intacto.
3. Al finalizar cualquier cambio, informar con claridad de causas raíz, archivos tocados, métricas verificadas y mantener actualizados `docs/nano_banana_prompts.md` y **`docs/MASTER CONTEXT.md`**.