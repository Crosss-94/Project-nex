# Plan Maestro Urbano — Ciudad Central (Isla A1, 2.5D HD-2D)

> **Documento de Arquitectura Urbana y Diseño Espacial — SA-08 (`NEX`)**
> *Capital amurallada circular de Isla A1, corazón del Núcleo Radiomanático.*

---

## 1. Visión y Rediseño frente al Concepto Inicial (Imagen 11)

El boceto conceptual inicial (`Imagen 11`) establecía una silueta icónica —una ciudad circular amurallada con la monumental **Torre del Núcleo** en el centro—, pero presentaba **cuatro problemas graves** para una experiencia RPG HD-2D jugable con cámara a `-35°`:

| Defecto en el Concepto Inicial (Img. 11) | Solución en el Rediseño Definitivo |
| :--- | :--- |
| **3 posadas redundantes** (`Posada "El Descanso"`, `Posada "El Viajero"`, `Posada del Núcleo`) ocupando sectores clave. | **Unificación en UNA sola posada insignia:** **`Posada & Taberna "El Descanso del Viajero"`** en el cuadrante suroeste de llegada. Los espacios liberados pasan a ser **`Biblioteca y Archivo Arcano`**, **`Puesto de la Guardia`** y **4 plazas ajardinadas con fuentes**. |
| **Mar monótono de tejados marrones idénticos** sin respiración verde ni identidad visual de barrio. | **Paleta cromática diferenciada por distritos** (terracota cálida, pizarra azul real, pizarra verde-azulada alquímica, carbón de forja, piedra sillar y entramado de madera) + **4 jardines verdes con fuentes, cerezos en flor, parterres y bancos**. |
| **Callejuelas estrechas y claustrofóbicas** donde los tejados taparían al protagonista bajo la cámara HD-2D inclinada a `-35°`. | **Bulevares amplios y respirables (`10–14 m`)**, una **Gran Ronda circular (`12 m`)**, una **`Plaza del Núcleo` monumental (`r = 34 m`)** y edificios del sector sur con menor altura / retranqueo para garantizar **líneas de visión 100 % despejadas**. |
| **Falta de remate visual al entrar desde el Sur.** | El jugador aparece en `(0, 0, 92)` mirando al Norte (`-Z`) por la **`Avenida Sur` (`14 m` de ancho)** flanqueada por jardines, faroles de cristal cian-ámbar y estandartes, con la **`Torre del Núcleo`** y su haz celeste cian-blanco alzándose imponentes en el eje exacto de la cámara. |

---

## 2. Escala, Coordenadas y Densidad de Téxeles (Cero *Mixels*)

Todos los parámetros cumplen el contrato de [`docs/ISLA_A1_ARCHITECTURE.md`](ISLA_A1_ARCHITECTURE.md):

* **Diámetro interior real (lore):** `Ø = 1,25 km` (`r = 0,625 km`).
* **Diámetro caminable 3D en escena interior:** **`Ø = 220,0 m`** (`r = 110,0 m` hasta el paramento exterior de la muralla; área peatonal libre hasta `r = 105,5 m`).
* **Sistema de ejes (Godot 3D):**
  * Centro absoluto `(0, 0, 0)`: **`Torre del Núcleo`**.
  * `-Z`: **Norte** (`Puerta Norte`) · `+Z`: **Sur** (`Puerta Sur`, entrada principal).
  * `+X`: **Este** (`Puerta Este`) · `-X`: **Oeste** (`Puerta Oeste`).
* **Densidad de píxel-art unificada:**
  * `TEXELS_PER_METER = 20.0` téxeles lógicos por metro 3D.
  * Texturas `64 × 64 px` de `res://assets/textures_a1/*.png` aplicadas con `TEXTURE_FILTER_NEAREST` y proyección **triplanar en espacio mundo** (`uv1_triplanar = true`, `uv1_world_triplanar = true`, `uv1_scale = Vector3(0.3125, 0.3125, 0.3125)` → `1 tile = 3,2 × 3,2 m = 20,0 texels/m` exactos, sin estiramientos ni *mixels* en ninguna fachada o tejado).
  * Sprites 2.5D de personajes, NPCs y vegetación: `pixel_size = 0.025` (sobre rejilla `2×2` px) o `0.05` (rejilla `1×1`), idéntica densidad `20,0 texels/m`.

---

## 3. Jerarquía Viaria y Anillos Concéntricos

```text
                        [ PUERTA NORTE (0, -108) ]
                                    ||
               Biblioteca Arcana    ||   Puesto de la Guardia
                    (NNW)           ||         (NNE)
                       \   Jardín   ||   Tienda de   /
        Gremio de       \ Cerezos   ||   Pociones   /    Barrio Artesano
       Aventureros       \    \     ||     /       /     & Jardín Amanecer
          (WNW)           \    \  +----+  /       /           (ENE)
                           \    / Plaza  \       /
[ PUERTA OESTE (-108, 0) ] ====|   del    |==== Forja & Creación === [ PUERTA ESTE (108, 0) ]
           Mercado Central      \ Núcleo /        de Armas
          (WNW + WSW)      /    / +----+ \       \           (ESE)
                          /    /   (TP)   \       \      Taller de Mejoras
       Barrio Residencial/   Jardín  ||   Armería  \     & Residencial Este
            Oeste       / Fuente Sur ||   Central   \
           (WSW)       /             ||     (SSE)    \
               Posada & Taberna      ||   Alameda del
            "El Descanso del Viajero"||     Viento
                    (SSW)            ||
                        [ PUERTA SUR (0, +108) ]
                          Spawn inicial (0, 92)
```

| Anillo / Vía | Radio / Anchura | Función y Detalle Arquitectónico |
| :--- | :---: | :--- |
| **Base de la Torre del Núcleo** | `r = 0,0 – 15,2 m` | Pedestal octogonal escalonado, 8 arbotantes radiales y torretas perimetrales con arco sur abierto hacia el teletransporte. |
| **`Plaza del Núcleo`** | `r = 15,2 – 34,0 m` | Gran plaza empedrada circular (`19 m` de paseo libre alrededor de la torre) con anillos rúnicos cian incrustados en la piedra. |
| **Anillo Interior de Distritos** | `r = 36,0 – 60,0 m` | 8 manzanas amplias separadas por bulevares y diagonales: jardines, mercado, talleres, pociones y armería. |
| **`Ronda del Núcleo`** (Gran Bulevar Circular) | `r = 62,0 – 74,0 m` (**`12,0 m` ancho**) | Avenida circular continua que conecta los 8 distritos con faroles alternos cian y ámbar y amplias curvas sin obstáculos. |
| **Anillo Exterior de Distritos** | `r = 76,0 – 95,0 m` | Posada insignia, Gremio, Biblioteca, Puesto de la Guardia, parques y barrios residenciales variados. |
| **`Ronda de la Muralla`** | `r = 96,0 – 105,5 m` (**`9,5 m` ancho**) | Paseo interior de ronda junto al adarve para patrullas, vistas a la muralla y acceso limpio a las 4 puertas y 4 torreones esquineros. |
| **Muralla Circular Almenada** | `r = 106,0 – 110,0 m` | Muro de sillería de `10,5 m` (`12,0 m` con almenas), 4 puertas cardinales de doble torre (`12,0 m` de luz) y 4 torreones octogonales en NE, NW, SE y SW (`17,5 m`). |
| **4 Bulevares Cardinales (`N / S / E / O`)** | **`14,0 m` ancho** | Vías rectilíneas desde las 4 puertas hasta `Plaza del Núcleo`, bordillos de piedra, faroles cada `16 m` y cero obstáculos cenitales. |
| **4 Paseos Diagonales (`NE / NO / SE / SO`)** | **`10,0 m` ancho** | Vías radiales secundarias que ventilan las manzanas y abren líneas visuales hacia la torre desde cualquier barrio. |

---

## 4. Zonificación Detallada por Octantes y Coordenadas 3D

> Convención angular: `0° = Este (+X)`, `+90° = Sur (+Z)`, `180° = Oeste (-X)`, `-90° = Norte (-Z)`.

### Centro — `Plaza del Núcleo` `(0, 0, 0)`
1. **`Torre del Núcleo` `(0, 0, 0)`**
   * Zócalo octogonal en 3 gradas (`r = 12,2 m`), tambor inferior fortificado (`y = 2,4–11,5 m`), 8 arbotantes con puentes de piedra hacia 8 torretas exteriores (`r = 15,2 m`), santuario superior gótico-arcano con ventanales ojivales cian (`y = 11,5–24,5 m`) y corona de 8 agujas (`y = 28 m`).
   * **Núcleo Radiomanático (`y = 28,5 m`):** Cristal octaédrico flotante y giratorio en blanco-cian incandescente, 2 anillos orbitales contrarrotantes, haz celeste ascendente hasta `y = 180 m` (`core_beam_3d.gdshader` con *fallback* propio animado), potente `OmniLight3D` cian y espiral de partículas `GPUParticles3D`.
   * **Placa de Inspección `(0, 0, 12.6)`:** Interactuable → dispara diálogo `a1_core_tower_inspect` y avanza subtarea `visited_core_tower` en `ObjectiveManager`.
2. **`Teletransporte Central (El Núcleo)` `(0, 0, 18.0)`**
   * Situado en la explanada sur de la torre, visible nada más cruzar `Puerta Sur`.
   * Se **autodescubre** (`GameState.unlock_teleport("tp_central")`) al acercarse (`< 6,5 m`).
   * Al interactuar abre el menú del Núcleo: **Viaje rápido** hacia obeliscos descubiertos de Isla A1 (`tp_noroeste`, `tp_este`, `tp_sur`) y **Guardar partida** directamente mediante `SaveManager.save_game()`.

### Los 8 Sectores Urbanos

| Octante | Anillo Interior (`r ≈ 48–50 m`) | Anillo Exterior (`r ≈ 82–86 m`) | Identidad Cromática y Material |
| :--- | :--- | :--- | :--- |
| **SSW** (`+112,5°`) | **`Jardín de la Fuente del Sur`** `(-18, 44)` — *Espacio recuperado de la redundante Posada del Núcleo.* Fuente escalonada de agua animada, bancos, cerezos, parterres y faroles. Mantiene despejado el enfoque sur de la cámara. | **`Posada & Taberna "El Descanso del Viajero"`** `(-32, 76)` — **ÚNICA posada insignia.** Fachada entramada en madera, tejado terracota a dos aguas, chimenea con humo cálido, porche con mesas y bancos exteriores, faroles ámbar y descanso/guardado (`SaveManager.save_game()`). | Terracota cálida, madera oscura, luz ámbar acogedora, césped florido. |
| **WSW** (`+157,5°`) | **`Mercado Central` (Ala Sur)** `(-45, 19)` — Puestos abiertos con toldos a rayas (carmesí/crema, turquesa/oro, ámbar/lino), cajas, barriles y farolillos. Perfil bajo (`3,3 m`) para máxima legibilidad. | **Barrio Residencial Oeste** `(-76, 32)` — 3 casas mercantiles de alturas escalonadas (`4,6–6,2 m`), tejados alternos terracota y pizarra azul, jardineras y un pequeño árbol de patio. | Lonas de colores vivos, madera, estuco crema, tejados alternos. |
| **WNW** (`-157,5°`) | **`Mercado Central` (Ala Norte)** `(-45, -19)` — Puestos de curiosidades, mapas y provisiones + árbol de sombra y zona peatonal amplia. | **`Gremio de Aventureros`** `(-76, -32)` — Gran casa gremial de piedra y entramado, tejado alto de pizarra azul real, estandartes carmesí y oro, pórtico columnado y **Tablón de Encargos** interactivo. | Piedra sillar, pizarra azul real, carmesí/dorado heráldico. |
| **NNW** (`-112,5°`) | **`Jardín de los Cerezos`** `(-18, -44)` — *Jardín verde tranquilo.* Árboles en flor, fuente menor, bancos curvos de piedra y faroles cian de lectura. | **`Biblioteca y Archivo Arcano`** `(-32, -76)` — *Espacio recuperado de la redundante Posada "El Descanso".* Gran sala académica de piedra clara, tejado a cuatro aguas de pizarra azul, ventanales ojivales con brillo cian, escalinata y atril interactivo de lore (Núcleo, Isla A1, 4 Anclas, Nuclearis/Nocleo). | Piedra caliza clara, pizarra azul académico, luz cian serena. |
| **NNE** (`-67,5°`) | **`Tienda de Pociones`** `(19, -45)` — Botica de piedra y entramado con tejado de pizarra verde-esmeralda, toldo morado/turquesa, estante con frascos luminosos esmeralda/violeta, caldero humeante (`GPUParticles3D`) y luz alquímica. | **`Puesto de la Guardia`** `(32, -76)` — *Espacio recuperado del norte.* Cuartel fortificado almenado junto a `Puerta Norte`, estandartes azul-plata, armero de lanzas, brasero cálido y mapa táctico interactivo de vigilancia. | Pizarra verde-azulada, tonos violeta/esmeralda; piedra gris y azul heráldico en el cuartel. |
| **ENE** (`-22,5°`) | **`Forja & Creación de Armas`** `(45, -19)` — Herrería robusta de piedra oscura y tejado carbón, cobertizo abierto de fragua, horno incandescente con `OmniLight3D` naranja parpadeante, yunque, cubo de templado y alta chimenea con humo (`GPUParticles3D`). | **Barrio Artesano y `Jardín del Amanecer`** `(76, -32)` — Dos casas de artesanos con tejados variados + jardín de bolsillo con estanque de piedra, arbustos floridos y bancos. | Piedra oscura, carbón metálico, brillo de brasa naranja, verde matinal. |
| **ESE** (`+22,5°`) | **`Taller de Mejoras`** `(45, 19)` — Taller arcano de piedra y pizarra violácea con mesa rúnica exterior coronada por cristales flotantes cian-violeta, luz `OmniLight3D` arcana y motas rúnicas ascendentes (`GPUParticles3D`). | **Barrio Residencial Este** `(76, 32)` — Tres viviendas de distinta altura y orientación con tejados alternos terracota/pizarra, chimeneas y cipreses. | Pizarra violeta-azul, cristal cian-magenta, ladrillo y madera. |
| **SSE** (`+67,5°`) | **`Armería Central`** `(19, 45)` — Armería de piedra tallada con remates de bronce, tejado gris-hierro, escudos colgados en fachada, estandartes granate/acero, expositor de armaduras y brasero. | **`Alameda del Viento` y Casas del Sur** `(34, 77)` — Parque arbolado con fuente gemela a la del suroeste + dos casas bajas retranqueadas para no bloquear la cámara del bulevar sur. | Hierro forjado, bronce, carmesí, piedra y verde arbolado. |

---

## 5. Puertas Cardinales, Puntos de Aparición y Transiciones

| Puerta / Enlace | Posición Puerta | Spawn al entrar desde Overworld (`ciudad_central_a1`) | Destino en Overworld (`isla_a1_overworld.tscn`) |
| :--- | :---: | :--- | :--- |
| **`Puerta Sur`** *(Principal)* | `(0, 0, +108)` | `from_overworld_south` / `default`: `(0, 0, 92)` mirando `"up"` (`-Z`, directo a la Torre) | `from_city_south` |
| **`Puerta Norte`** | `(0, 0, -108)` | `from_overworld_north`: `(0, 0, -92)` mirando `"down"` (`+Z`) | `from_city_north` |
| **`Puerta Este`** | `(+108, 0, 0)` | `from_overworld_east`: `(92, 0, 0)` mirando `"left"` (`-X`) | `from_city_east` |
| **`Puerta Oeste`** | `(-108, 0, 0)` | `from_overworld_west`: `(-92, 0, 0)` mirando `"right"` (`+X`) | `from_city_west` |
| **`Teletransporte Central`** | `(0, 0, +18)` | `tp_central`: `(0, 0, 24)` mirando `"up"` | `tp_noroeste`, `tp_este`, `tp_sur` (con transición `TELEPORT_CYAN`) |

---

## 6. Población de NPCs (16 Habitantes en `data/dialogue/isla_a1_npcs.json`)

Todos los NPCs se instancian mediante `NPC25D` (`res://src/world_a1/npc_25d.gd`, con *fallback* pixel-art 2.5D completo) y consumen sus líneas en español natural de España desde `res://data/dialogue/isla_a1_npcs.json` sin repetir frases consecutivas:

1. `guard_south` — `(5.2, 0, 95.5)` — Bienvenida en `Puerta Sur`.
2. `guard_north` — `(-5.2, 0, -95.5)` — Vigilancia de `Puerta Norte` y Cordillera Norte.
3. `guard_east` — `(95.5, 0, -5.2)` — Vigilancia de `Puerta Este` y Cordillera Oriental.
4. `guard_west` — `(-95.5, 0, 5.2)` — Vigilancia de `Puerta Oeste` y brumas occidentales.
5. `blacksmith` — `(38.0, 0, -15.5)` — Frente a la fragua de `Forja & Creación de Armas`.
6. `armorer` — `(16.5, 0, 38.5)` — Frente al expositor de `Armería Central`.
7. `upgrade_artisan` — `(38.5, 0, 16.5)` — Junto a la mesa de cristales del `Taller de Mejoras`.
8. `alchemist` — `(16.5, 0, -38.5)` — Bajo el toldo de la `Tienda de Pociones`.
9. `guild_receptionist` — `(-66.5, 0, -28.0)` — Escalinata del `Gremio de Aventureros`.
10. `innkeeper` — `(-26.5, 0, 67.5)` — Porche de `Posada & Taberna "El Descanso del Viajero"`.
11. `market_vendor_1` — `(-39.5, 0, 15.5)` — Puesto de víveres del `Mercado Central` (Sur).
12. `market_vendor_2` — `(-39.5, 0, -15.5)` — Puesto de curiosidades del `Mercado Central` (Norte).
13. `nuclearis_acolyte` — `(12.5, 0, 10.5)` — En la `Plaza del Núcleo`, custodiando el santuario.
14. `nuclearis_acolyte` *(Archivero)* — `(-26.5, 0, -67.5)` — Frente a la `Biblioteca y Archivo Arcano`.
15. `town_citizen_1` — `(-12.2, 0, 43.8)` — Paseando por el `Jardín de la Fuente del Sur`.
16. `town_citizen_2` — `(-12.4, 0, -43.5)` — Paseando por el `Jardín de los Cerezos`.

---

## 7. Integración con Progresión y Objetivos (`ObjectiveManager`)

* Al entrar por primera vez en `ciudad_central_a1.tscn`:
  * Marca `GameState.is_in_isla_a1 = true`.
  * Avanza subtarea `enter_ciudad_central` en `ObjectiveManager`.
  * Reproduce una única vez el diálogo de asombro `a1_enter_ciudad_central` (`data/dialogue/isla_a1_story.json`) al cruzar la `Puerta Sur`.
* Al acercarse a `Teletransporte Central` (`(0, 0, 18)`):
  * Desbloquea automáticamente `tp_central` en `GameState.unlock_teleport("tp_central")` con aviso visual cian.
* Al inspeccionar la placa de `Torre del Núcleo` (`(0, 0, 12.6)`):
  * Reproduce `a1_core_tower_inspect` y avanza la subtarea `visit_core_tower` en `ObjectiveManager`.
