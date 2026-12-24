# NEX — Nano Banana 3 Asset Pipeline & Canonical HD Pixel Grid Reference

> **Estado actual:** TODOS los *assets* solicitados (prólogo de Móstoles **y** Gran Actualización de **Isla A1 2.5D HD-2D**) han sido generados/rediseñados directamente con **Nano Banana 3**, normalizados a sus cuadrículas canónicas (`2×2` px en exteriores 2D y **`20,0 texels/m`** en 2.5D HD-2D) y verificados con **0 agujeros transparentes** en personajes/NPCs, `Lossless`, sin *mipmaps*, `detect_3d/compress_to=0` y **0 errores** en Godot 4.7.2. No queda ningún PNG pendiente de sustitución manual.

---

## 1. Estándar Canónico de Cuadrícula (`NEX` Texel Standard — Igualando `5.Edificio exterior.jpg`)

| Tipo de Asset | Constante (`tools/normalize_pixel_grid.py`) | Bloque de *Texel* | Resolución / Rejilla Lógica | Uso en Escena |
| :--- | :--- | :--- | :--- | :--- |
| **Escenarios Exteriores HD** | `CANONICAL_EXTERIOR_TEXEL = 2` | `2 × 2` px | `2400 × 1344` (`1200 × 672` texels lógicos — idéntica nitidez HD a `5.Edificio exterior.jpg`) | `school_route_01..03`, `school_exterior` + recortes `fg/*.png` |
| **Props Interiores** | `CANONICAL_PROP_TEXEL = 4` | `4 × 4` px | Múltiplo de 4 (`alarm_clock` `88×72`, `backpack_prop` `104×132`, `bullet_hole_door` `64×64`) | `scale = 1.0` dentro de habitaciones `1920×1440` |
| **Personajes y NPCs** | `CANONICAL_SPRITE_TEXEL = 2` | `2 × 2` px | `128 × 160` por celda (`1280×640` = `10×4` para Marcos y Héctor, pivote torso centrado + pies `y=152`, **0 agujeros**) | `4×4` px en interiores (`scale ≈ 2.0`), `2×2` px en exteriores (`scale ≈ 0.68–1.15`) |

### Comandos Reproducibles del Pipeline
```bash
# Normalizar mapa exterior HD de Nano Banana 3 (2400x1344, cuadrícula 2x2 px):
python3 tools/normalize_pixel_grid.py --input raw.jpg --output assets/environments/out.png --texel-size 2 --target-size 2400x1344

# Reconstruir hojas 10x4 sin agujeros (Marcos + Héctor 8 frames reales) y 8 NPCs:
HOME=/tmp godot --headless --script res://tools/build_character_sheets.gd

# Extraer los 4 NPCs fumando del callejón (128x160, texel=2px, 0 agujeros + coordenadas exactas de brasa):
HOME=/tmp godot --headless --script res://tools/extract_alley_npcs.gd

# Extraer recortes de oclusión Y-Sort (farola+papelera, coches, copas de árboles, señales, contenedor, scooter, soportales):
HOME=/tmp godot --headless --script res://tools/extract_route_foregrounds.gd

# Extraer VFX Nano Banana 3 (rayo, chispas PC, caja física NEX) y 19 recortes Y-Sort de la tienda retro:
HOME=/tmp godot --headless --script res://tools/extract_vfx_and_store.gd

# Forzar Lossless + sin mipmaps + detect_3d/compress_to=0 en todos los .import pixel art (2D y 3D):
python3 tools/normalize_pixel_grid.py --fix-imports

# Extraer sprites chibi 16-bit de Isla A1 (Marcos y Héctor, 4x4 walk 48x64 + idle/ready/attack, 0 agujeros):
HOME=/tmp godot --headless --script res://tools/extract_chibi_a1.gd

# Extraer los 8 NPCs de Ciudad Central (64x64) y los 8 props/vegetación HD-2D (128x128) de Nano Banana 3:
HOME=/tmp godot --headless --script res://tools/extract_a1_npcs_props.gd

# Generar las 13 texturas pixel-art 3D sin costuras (64x64, WORLD_UV_SCALE = 0.3125 -> 20.0 texels/m):
HOME=/tmp godot --headless --script res://tools/generate_a1_textures.gd

# Extraer mapas de elevación, splatmap de biomas y máscara de ríos de Isla A1 (6,25 x 7,50 km):
python3 tools/extract_a1_heightmap.py
```

---

## 2. Inventario Actualizado de Assets Nano Banana 3 Integrados

| Ruta en `res://` | Resolución | Cuadrícula | Descripción |
| :--- | :--- | :--- | :--- |
| `assets/environments/school_route_01_bg.png` | `2400×1344` | `2×2` px | **Rediseñado a escala HD `5.Edificio exterior.jpg`**: bloque vecino, acera ancha, 4 coches grandes realistas, parque soleado con bancos/farolas/árboles y paso de cebra de C. Granada. |
| `assets/environments/plaza_bk_vips_bg.png` | `1920×1080` | `2×2` px | **Escena 1 (`plaza_bk_vips.tscn`)**: Plaza entre Burger King y VIPS limpiada de peatones pintados con Nano Banana 3, escala dinámica por perspectiva (`1.50 → 0.56`), límite estricto de horizonte (`top_y_limit = 616`) y transición al fondo hacia Mercadona. |
| `assets/environments/mercadona_street_bg.png` | `1920×1080` | `2×2` px | **Escena 2 (`mercadona_street.tscn`)**: Acera del Mercadona limpiada de compradores pintados con Nano Banana 3, entrada por la derecha, avance hacia la izquierda y **oclusión real por `Y-Sort`** detrás de los 3 coches aparcados (`FG_CarGrey`, `FG_CarRed`, `FG_CarWhite`). |
| `assets/environments/school_route_03_bg.png` | `2400×1344` | `2×2` px | Re-normalizado a HD `2×2` px: CaixaBank, escaleras, muro de hiedra, señal, verja arbolada y coches. |
| `assets/environments/school_exterior_bg.png` | `2400×1344` | `2×2` px | Re-normalizado a HD `2×2` px: entrada principal del **I.E.S. Manuel de Falla** (verja derecha abierta antes de clase) + farola/papelera/coche en `YSort`. |
| `assets/environments/school_exterior_closed_bg.png` | `2400×1344` | `2×2` px | **Variante post-clase (Nano Banana 3)**: edición quirúrgica de `school_exterior_bg.png` con las dos hojas metálicas de la verja cerradas con cadena y candado, alineada al píxel exacto con las capas `YSort`. |
| `assets/environments/classroom_bg.png` | `1920×1080` | `2×2` px | **Aula POV (`classroom.tscn`)**: pizarra blanca con *Integración por partes*, profesor con chaqueta de cuero, pupitres y ventanales con haces de luz matinal. |
| `assets/environments/alley_corridor_bg.png` | `2520×1080` | `2×2` px | **Pasillo del callejón (`alley_corridor.tscn`)**: panorámica continua sin bandas negras, soportales izquierdo/derecho, cierre blanco, pared con grafiti, contenedor verde y scooter gris con oclusión `YSort`. |
| `assets/environments/alley_game_store_plaza_bg.png` | `1920×1080` | `2×2` px | **Plaza actualizada de la tienda de videojuegos (`alley_game_store_plaza.tscn`)**: fachada de madera bajo neón `VIDEOJUEGOS`, puerta con felpudo `ENTRADA`, escaparate dividido, escala dinámica (`1.38 → 0.72`), límite estricto `top_y_limit = 828` y entrada real al interior. |
| `assets/environments/game_store_interior_bg.png` | `1920×1080` | `2×2` px | **Interior de la tienda retro (`game_store_interior.tscn`)**: vigas de madera, 3 lámparas verdes, 3 arcades, TV CRT, estanterías traseras, expositor amarillo `NUEVO HOY / LANZAMIENTO`, 3 góndolas centrales, mostrador curvo con vitrina, `Señor Misterioso` y puerta derecha con felpudo `ENTRADA / BIENVENIDO`. |
| `assets/sprites/ui/nex_banner.png` | `750×1000` | `2×2` px | **Portada / Banner oficial de `NEX`**: marco plateado pixel art, título `NEX — UN MUNDO SOSTENIDO POR EL NÚCLEO`, 4 islas flotantes y núcleo cian-azul (mostrado al recoger el juego y en los monitores del PC). |
| `assets/sprites/props/nex_game_box.png` | `128×128` | `2×2` px | **Caja física de `NEX` (Nano Banana 3)**: estuche PC 3/4 con portada de `NEX` y núcleo brillante, **0 agujeros transparentes**. |
| `assets/sprites/vfx/lightning_strike_sheet.png` | `1024×576` (`4×1`) | `2×2` px | **Rayo eléctrico sobre tejado (Nano Banana 3)**: 4 frames rápidos de rayo cian-blanco cayendo sobre la antena/azotea del edificio en `building_exterior.tscn`. |
| `assets/sprites/vfx/electric_sparks_sheet.png` | `1024×256` (`4×1`) | `2×2` px | **Chispas y sobrecarga eléctrica PC (Nano Banana 3)**: 4 frames de arcos eléctricos cian-blanco y chispas doradas sobre el monitor y la torre PC. |
| `assets/environments/fg/*.png` (44 recortes) | Pixel-exacto | `2×2` px | Todos los recortes `Y-Sort` de ruta, callejón y **19 recortes de la tienda retro**: 3 góndolas centrales divididas en 6 bandas Z-depth cada una (`store_aisle_L/C/R_0..5.png`) + mostrador curvo frontal (`store_counter_fg.png`) para oclusión real 3D sin clipping. |
| `assets/sprites/characters/marcos/*.png` | `1280×640` (`10×4`) | `2×2` px | 2 `idle` + **8 frames reales de caminata** intactos (`pajamas` sin clipping de chaqueta, `dressed_no_shoes` con calcetines pixel art sombreados, `dressed_with_shoes`, `dressed_with_shoes_backpack` precompuesto en `z_index=0`). |
| `assets/sprites/characters/hector/*.png` | `1280×640` (`10×4`) | `2×2` px | 2 `idle` + **8 frames reales de caminata** intactos (`pajamas` limpio, `dressed_no_shoes` con calcetines sombreados, `dressed_with_shoes`, `dressed_with_shoes_backpack` precompuesto en `z_index=0`). |
| `assets/sprites/npcs/npc_01.png` .. `npc_08.png` | `128×160` | `2×2` px | 8 NPCs cotidianos sin agujeros, escalados coherentemente en cada tramo. |
| `assets/sprites/npcs/alley_smoker_01.png` .. `alley_smoker_04.png` | `128×160` | `2×2` px | **4 NPCs urbanos fumando porros (Nano Banana 3)**: gorra negra hacia atrás, cazadora vaquera, bomber verde oliva con moño y sudadera burdeos con gorro; **0 agujeros transparentes**, partículas pixel-art de humo y brasa naranja pulsante sincronizadas en cada punta. |

---

## 3. Inventario de la Gran Actualización (Título, Mirador, `ObjectiveCard` e Isla A1 2.5D HD-2D)

* **Estándar unificado 2.5D HD-2D:** `TEXELS_PER_METER = 20.0` (0 *mixels* entre terreno, edificios, props y personajes):
  * Sprites `2×2` en `Sprite3D`/`AnimatedSprite3D`: `pixel_size = 0.025`, `TEXTURE_FILTER_NEAREST`, `BILLBOARD_FIXED_Y`, `ALPHA_CUT_DISCARD`, `shaded = true`.
  * Texturas 3D sin costuras (`64×64`): `WORLD_UV_SCALE = 20.0 / 64.0 = 0.3125`, `filter_nearest`, `.import` con `compress/mode=0`, `mipmaps/generate=false`, `detect_3d/compress_to=0`.

| Ruta en `res://` | Resolución | Cuadrícula / Escala | Descripción |
| :--- | :--- | :--- | :--- |
| `assets/environments/title_screen_a1_bg.png` | `1920×1080` | `2×2` px | **Nueva pantalla de título (Nano Banana 3)**: limpieza del arte panorámico de Marcos sobre acantilado observando Ciudad Central y el haz del Núcleo bajo el logotipo dorado `NEX`, sin botones/textos *baked-in*. |
| `assets/environments/window_lookout_bg.png` | `1960×1470` | `2×2` px | **Mirador de ventana (`window_lookout.tscn`)**: vista de Móstoles desde el dormitorio (grúas torre, pista de fútbol, bloques y árboles) con margen extra para *parallax* `±10 px`. |
| `assets/world_a1/isla_a1_map_ui.png` | `1200×1600` | `2×2` px | Mapa ilustrado de Isla A1 para el modal interactivo `[M]` y el minimapa HD-2D. |
| `assets/world_a1/a1_{heightmap,biome_splatmap,rivers_mask}.png` | `512×614` | Lossless | Mapas de altura (`0–1650 m`), biomas (`process/fix_alpha_border=false` en `a1_biome_splatmap`) y cauces fluviales extraídos del mapa de elevación de Isla A1 (`6,25 × 7,50 km`). |
| `assets/sprites/ui/objective_*.png` (6 assets) | Pixel art | `2×2` px | Marco 9-patch azul pizarra con esquinas cobrizas, gema cian, destello y casillas `□/☑` del nuevo `ObjectiveCard`. |
| `assets/sprites/characters_a1/{marcos,hector}/*.png` (14 assets) | `192×256` (`4×4`×`48×64`), `48×64`, `64×64` | `2×2` px (`pixel_size=0.025`) | **Rework chibi 16-bit exclusivo de Isla A1**: ciclo de caminar 4 direcciones × 4 frames + `idle_*` + `ready` + `attack` (espada + arco cian para Marcos; bate de madera + arco cian para Héctor). **0 agujeros interiores.** |
| `assets/sprites/npcs_a1/npc_a1_01..08.png` | `64×64` | `2×2` px (`pixel_size=0.025`) | **8 NPCs 2.5D de Ciudad Central y puertos (Nano Banana 3)**: guardia, herrero, mercader, alquimista, recepcionista del gremio, posadero, pescador/aldeano y acólito de Nuclearis. **0 agujeros interiores.** |
| `assets/sprites/props_a1/prop_*.png` (8 assets) | `128×128` | `2×2` px (`pixel_size=0.025`) | **8 props y vegetación HD-2D (Nano Banana 3)**: pino, árbol rosa en flor, farola, obelisco de teletransporte, puesto de mercado, fuente de piedra, rocas/flores y velero costero. |
| `assets/textures_a1/*.png` (13 tiles) | `64×64` | `1×1` lógico (`WORLD_UV_SCALE=0.3125`) | 13 texturas *pixel art* sin costuras: hierba, pradera alta, camino de tierra, arena costera, roca de acantilado, roca montañosa, pico alpino, adoquines de Ciudad Central, muralla, fachadas cálidas, tejado terracota, tablones de muelle y piedra rúnica del Núcleo. |
