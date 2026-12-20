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

# Extraer recortes de oclusión Y-Sort (farola+papelera, coches, copas de árboles, señales):
HOME=/tmp godot --headless --script res://tools/extract_route_foregrounds.gd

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
| `assets/environments/school_exterior_bg.png` | `2400×1344` | `2×2` px | Re-normalizado a HD `2×2` px: entrada principal del **I.E.S. Manuel de Falla** + farola/papelera/coche en `YSort`. |
| `assets/environments/fg/*.png` (21 recortes) | Pixel-exacto | `2×2` px | Recortes `Y-Sort`: 3 coches en primer plano de Mercadona, jardinera de plaza BK/VIPS, farola+papelera y coche escolar, señal+coches CaixaBank, 9 copas de árboles y 4 farolas del parque. |
| `assets/sprites/characters/marcos/*.png` | `1280×640` (`10×4`) | `2×2` px | 2 `idle` + **8 frames reales de caminata** intactos (`pajamas` sin clipping de chaqueta, `dressed_no_shoes` con calcetines pixel art sombreados, `dressed_with_shoes`, `dressed_with_shoes_backpack` precompuesto en `z_index=0`). |
| `assets/sprites/characters/hector/*.png` | `1280×640` (`10×4`) | `2×2` px | 2 `idle` + **8 frames reales de caminata** intactos (`pajamas` limpio, `dressed_no_shoes` con calcetines sombreados, `dressed_with_shoes`, `dressed_with_shoes_backpack` precompuesto en `z_index=0`). |
| `assets/sprites/npcs/npc_01.png` .. `npc_08.png` | `128×160` | `2×2` px | 8 NPCs cotidianos sin agujeros, escalados coherentemente en cada tramo. |
