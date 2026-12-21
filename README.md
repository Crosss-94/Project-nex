# NEX

![NEX: un mundo sostenido por el Núcleo](docs/social.png)

### Un mundo sostenido por el Núcleo.

[![Godot](https://img.shields.io/badge/Godot-4.7-478CBF?logo=godotengine&logoColor=white&style=for-the-badge)](https://godotengine.org/)
[![Lenguaje](https://img.shields.io/badge/motor-GDScript-355774?style=for-the-badge)](https://docs.godotengine.org/es/stable/tutorials/scripting/gdscript/index.html)
[![Prólogo jugable](https://img.shields.io/badge/estado-vertical%20slice-0F6B70?style=for-the-badge)](#c%C3%B3mo-se-juega-el-pr%C3%B3logo)
[![Pixel art](https://img.shields.io/badge/arte-pixel%20art%20HD-7257C8?style=for-the-badge)](docs/nano_banana_prompts.md)
[![Sin licencia aún](https://img.shields.io/badge/licencia-pendiente-263238?style=for-the-badge)](#licencia)

**NEX** es un RPG 2D pixel art *isekai* ambientado en Móstoles: la historia de un mundo real reducido a su límite y de otro mundo sostenido por un Núcleo. El prólogo jugable sigue un viernes cualquiera de Marcos o Héctor, dos hermanos que aguantan el instituto, cruzan la ciudad y compran el lanzamiento del juego que llevan meses esperando… sin saber que esa noche un rayo va a rasgar el cielo. Está hecho a mano en **Godot 4.7** con arte generado y normalizado al estándar HD de 2×2 píxeles por texel.

**[Historia](#historia)** · **[Cómo se juega](#cómo-se-juega-el-prólogo)** · **[Capturas](#capturas)** · **[Desarrollo local](#desarrollo-local)** · **[Estructura](#estructura-del-proyecto)**

## Historia

Muy por encima de las antenas de Móstoles, un pulso invisible recorre el cielo despejado. Un Ente Espectral advierte: cuatro anclas sostienen un horizonte de veinticinco kilómetros y, en el centro, el Núcleo duerme bajo la forma de un zorro blanco. Pronto una chispa rasgará el cielo… y antes de que el velo ceda, tú eliges quién despierta hoy: **Marcos**, el hermano mayor de 2.º de Bachillerato, o **Héctor**, el pequeño de 2.º de la ESO.

El viernes comienza como cualquier otro: despertador a las 7:45, vestirse, zapatillas, mochila, ascensor ORONA hasta la calle y una ruta real a pie entre la urbanización, el Burger King, el VIPS y el Mercadona hasta el I.E.S. Manuel de Falla. Tras aguantar clase, el camino continúa por el callejón de CaixaBank hasta la tienda retro donde un **Señor Misterioso** vende la última copia de NEX por exactamente 30 € — los únicos que llevas en el bolsillo — con una advertencia: *«En ese juego las cosas no siempre se quedan en la pantalla»*.

Esa noche, con la tormenta eléctrica anunciada, el rayo alcanza la antena del tejado y el PC echa chispas: un vórtice se abre en el monitor y absorbe al protagonista. Fin de esta parte — continúa.

## Qué puedes hacer

- **Elegir protagonista:** Marcos (2.º de Bachillerato) o Héctor (2.º de la ESO); la historia se adapta al curso, los diálogos y la habitación inicial de cada uno.
- **Explorar Móstoles a pie:** 15 salas conectadas de casa al instituto y de vuelta, con oclusión real por Y-Sort detrás de coches, farolas, árboles y soportales.
- **Interactuar con todo:** despertador, armario, mochila, recreativas, estanterías… cada objeto con su línea de diálogo y NPCs con frases aleatorias que nunca se repiten.
- **Seguir el objetivo:** un panel dinámico te guía en todo momento («Apaga el despertador», «Encuentra NEX en el expositor amarillo», «Paga NEX en caja (30 €)»).
- **Cuidar los detalles:** despertar con párpados que se abren, rayos de sol con partículas de polvo, escalado por perspectiva en profundidad y pasos sincronizados con la superficie (madera, azulejo, piedra).
- **Riesgo de Game Over:** si llamas tres veces a la puerta de Marcos mientras está en llamada en el Discord, la partida acaba. El humor tiene límites.
- **Cortes de cine:** transiciones con shaders propios (barridos, iris, arcano), cutscene final de absorción y pantalla de título con parallax del Núcleo.

## Capturas

| Despertador, escritorio y primer objetivo | Ruta real por la acera del Mercadona | La tienda retro y el expositor de NEX |
| :---: | :---: | :---: |
| [![Dormitorio de Marcos](docs/captura-dormitorio.png)](#historia) | [![Acera del Mercadona](docs/captura-mercadona.png)](#historia) | [![Tienda retro](docs/captura-tienda.png)](#historia) |
| *Prompt E para apagar la alarma* | *Oclusión Y-Sort tras los coches aparcados* | *30 € exactos: los únicos que llevas* |

## Cómo se juega el prólogo

1. **Clona y abre el proyecto en Godot 4.7** (Forward Plus).
2. Pulsa F5 (`scenes/title/title_screen.tscn` es la escena principal): el Núcleo late en la oscuridad y el Ente Espectral pregunta quién despierta hoy.
3. Elige Marcos o Héctor y vive el viernes: despertador → armario → recibidor → ascensor → calle → instituto → clase → callejón → tienda → casa → PC → el rayo.

**Controles** (definidos en `project.godot`):

| Acción | Tecla por defecto |
| :--- | :--- |
| Moverse | `WASD` / flechas |
| Interactuar | `E` / `Espacio` / `Enter` |
| Cancelar diálogo | `Esc` / `Backspace` |
| Correr (sprint) | `Shift` |
| Depurar colisiones | `F3` |

## Stack

**GDScript · Godot 4.7 · Shaders canvas_item · JSON de diálogos · Pipeline Nano Banana 3**

- **23 archivos `.tscn`**: prólogo completo en 15 salas + título, creación de personaje, Game Over y 5 componentes reutilizables (jugador, NPC estático, caja de diálogo, prompt de interacción, panel de objetivo).
- **10 shaders** propios: viñeta atmosférica, rayos de sol, pulso de alarma, vórtice del PC, absorción del jugador, transiciones de sala, arcano y entidad espectral.
- **~8.760 líneas de GDScript** repartidas en autoloads (`GameState`, `AudioManager`, `DialogueManager`, `SceneManager`), jugador, interactuables y UI.
- **85 entradas de diálogo** en 6 archivos JSON con placeholders dinámicos (`{player_name}`, `{course}`) que se adaptan al protagonista.
- **Audio 100 % procedural:** el `AudioManager` sintetiza todos los efectos (alarmas, pasos, ascensor, acordes) en tiempo real con `AudioStreamWAV` — cero archivos de sonido.

## Desarrollo local

Necesitas **Godot 4.7** (o 4.7.x). No hay dependencias externas: todo el arte y el audio ya viven en el repositorio.

```bash
git clone https://github.com/Crosss-94/Project-nex.git
cd Project-nex
godot --editor   # abre el proyecto (importa los .png la primera vez)
```

Comprobaciones habituales (QA headless, sin abrir el editor):

```bash
# Suite completa de regresión: display 1080p, import Lossless, JSON de diálogos,
# cursos dinámicos Marcos/Héctor, sprites sin agujeros, geografía de la ruta y Y-Sort
HOME=/tmp godot --headless --script res://tools/verify_project.gd
```

Regenerar arte con el pipeline (solo si tocas los PNG):

```bash
python3 tools/normalize_pixel_grid.py --fix-imports   # Lossless + sin mipmaps
```

Los comandos completos del pipeline de assets (Nano Banana 3, hojas de personajes, NPCs, recortes Y-Sort) están documentados en [`docs/nano_banana_prompts.md`](docs/nano_banana_prompts.md).

## Estructura del proyecto

```
Project-nex/
├── assets/        # PNG pixel art HD (2×2 px/texel): entornos, sprites, UI, VFX, luces
├── data/          # characters/characters.json + dialogue/ (6 JSON con placeholders)
├── docs/          # nano_banana_prompts.md (pipeline de arte canónico)
├── scenes/        # 18 .tscn: prólogo (15 salas), título, personaje, Game Over (23 en total con src/)
├── shaders/       # 10 .gdshader: viñeta, sunbeams, alarma, vórtice PC, transiciones
├── src/           # GDScript: autoloads, player, interactables, UI, cutscene, core
├── tools/         # verify_project.gd (QA) + pipeline de assets + normalize_pixel_grid.py
└── project.godot  # Godot 4.7, Forward Plus, 1920×1080, snap to pixel
```

## Roadmap

- [x] Vertical slice del prólogo completo (de la cama al vórtice del PC)
- [x] Dos protagonistas con historias paralelas (Marcos / Héctor)
- [x] Pipeline de assets Nano Banana 3 con 0 agujeros transparentes
- [ ] Capítulo 1: despertar al otro lado del velo (las cuatro anclas y el zorro blanco)
- [ ] Banda sonora (hoy todo el audio es sintetizado en runtime)

## Licencia

Por ahora el proyecto **no declara licencia**. Todo el código y el arte son obra del autor hasta que se publique una; si quieres reutilizar algo, abre una issue antes.
