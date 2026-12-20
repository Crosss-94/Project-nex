# NEX — Nano Banana 3 Asset Pipeline & Canonical HD Pixel Grid Reference

> **Estado actual:** TODOS los *assets* solicitados han sido generados/rediseñados directamente con **Nano Banana 3**, normalizados a la **cuadrícula HD de `5.Edificio exterior.jpg` (`2×2` px por texel en exteriores)** y verificados con **0 agujeros transparentes** y **0 errores** en Godot 4.7.2. No queda ningún PNG pendiente de sustitución manual.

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

# Forzar Lossless + sin mipmaps en todos los .import pixel art:
python3 tools/normalize_pixel_grid.py --fix-imports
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
