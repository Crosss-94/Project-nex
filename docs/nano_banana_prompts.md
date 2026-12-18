# NEX — Pipeline y Prompts de Nano Banana 3

Este documento recoge los *assets* ya generados directamente con **Nano Banana** en este proyecto y los prompts/especificaciones exactas de rejilla para sustituir o ampliar cualquiera de las capas de personaje y ropa sin tocar código.

---

## 1. Assets ya generados con Nano Banana e integrados

| Asset | Ruta destino | Resolución | Notas de postproceso |
| :--- | :--- | :--- | :--- |
| Fondo del Núcleo de Energía (Pantalla de título) | `res://assets/environments/title_core_bg.png` | `1920 × 1080` | Generado con Nano Banana (sin texto) + shader `title_core.gdshader` + partículas + parallax |
| Ente Espectral (Creación de personaje) | `res://assets/sprites/entities/spectral_entity.png` | `340 × 360` | Generado con Nano Banana sobre negro puro + extracción alfa limpia + shader `spectral_entity.gdshader` |

---

## 2. Especificación técnica de rejilla para capas de personaje (`64 × 96` px)

Todas las hojas de sprites en `res://assets/sprites/character_layers/` comparten exactamente el mismo formato para que `SpriteComposer` y `clothing_tint.gdshader` los carguen y tinten automáticamente:

* **Tamaño de celda:** `64 × 96` px (perspectiva **3/4 top-down** estilo Pokémon HD-2D / Radiant Historia).
* **Tamaño total de spritesheet:** `256 × 384` px (**4 columnas × 4 filas**).
* **Pivot / pies:** `(32, 90)` dentro de cada celda (`offset = Vector2(0, -44)` en `SpriteComposer`).
* **Filas (direcciones):**
  * Fila `0`: `down` (frente)
  * Fila `1`: `up` (espalda)
  * Fila `2`: `left` (izquierda)
  * Fila `3`: `right` (derecha)
* **Columnas (animación):**
  * Col `0`: `idle_0` (reposo)
  * Col `1`: `walk_left` (paso pie izquierdo, brazo derecho adelante, bob vertical -2px)
  * Col `2`: `idle_breathe` (respiración sutil / transición neutra)
  * Col `3`: `walk_right` (paso pie derecho, brazo izquierdo adelante, bob vertical -2px)
* **Sistema dual Shade + ID-Mask (`clothing_tint.gdshader`):**
  * Archivo principal `<capa>_<id>.png`: sombreado neutro en escala de grises de alto valor (luces `0.98–1.00`, medios `0.86`, sombras `0.66`, contorno oscuro `0.12`) para que el blanco salga puro y ningún color se ensucie.
  * Máscara opcional `<capa>_<id>_mask.png` (misma rejilla `256 × 384`):
    * Rojo puro `#FF0000` → Zona Primaria (`color_primary` / Base piel en Nike Dunk)
    * Verde puro `#00FF00` → Zona Secundaria (`color_secondary` / Paneles overlay en Nike Dunk)
    * Azul puro `#0000FF` → Zona Acento (`color_accent` / Swoosh y cordones en Nike Dunk)
    * Amarillo puro `#FFFF00` → Zona Suela (`color_sole` en Nike Dunk)
    * Negro `#000000` → Contorno / sombra fija no tintable

---

## 3. Prompts listos para Nano Banana 3 (Modelos de personaje y ropa)

### Base corporal (`body_male.png` / `body_female.png` / `body_neutral.png`)
> Crisp 2D JRPG pixel art spritesheet, 4 columns by 4 rows grid, 64x96 pixels per cell (256x384 total), 3/4 top-down RPG perspective inspired by Pokémon HD-2D and Radiant Historia. Teenage protagonist base mannequin in neutral light grayscale shading (white highlights, soft gray shadows, dark 1px outline) for dynamic skin tinting. Row 1 front-facing, Row 2 back-facing, Row 3 facing left, Row 4 facing right. Columns: idle, left-foot walk stride with opposite arm swing, neutral standing, right-foot walk stride with opposite arm swing. Pure solid transparent/magenta background, zero text, exact aligned feet at bottom center of each cell.

### Prendas superiores (`top_tshirt.png`, `top_hoodie.png`, `top_bomber.png`, `top_urban_polo.png`, `top_nex_tee.png`, `top_pajama.png`)
> Crisp 2D JRPG pixel art clothing overlay spritesheet aligned to a 64x96px 4x4 character grid (256x384 total), 3/4 top-down RPG perspective, grayscale neutral shading (pure white highlights so tinting stays vibrant). Distinct silhouette for **[t-shirt with short sleeves / oversized hoodie with draped hood, drawstrings and kangaroo pocket / open varsity bomber jacket over white inner tee / collared urban polo / graphic NEX streetwear tee / striped pajama shirt]**. Transparent background, aligned to torso and arm swing of all 16 frames, no head or legs.

### Pantalones (`bottom_jeans.png`, `bottom_joggers.png`, `bottom_cargo.png`, `bottom_shorts.png`, `bottom_pajama.png`)
> Crisp 2D JRPG pixel art pants overlay spritesheet aligned to a 64x96px 4x4 character grid (256x384 total), 3/4 top-down RPG perspective, grayscale neutral shading. Distinct silhouette for **[classic cuffed denim jeans with belt / tapered athletic joggers with side stripes / baggy cargo pants with 3D side thigh pockets / sporty above-knee shorts / cozy striped pajama pants]**. Transparent background, aligned to walking leg frames, no torso or feet.

### Zapatillas Nike Dunk Low (`shoes_nike_dunk.png` + `nike_dunk_preview.png`)
> Crisp 2D JRPG pixel art sneaker spritesheet on 64x96px 4x4 grid (plus 192x108 side-profile showcase), iconic Nike Dunk Low silhouette with clear toe box, mudguard overlay, heel counter, midsole, outsole and curved side Swoosh. High-value neutral grayscale shading plus matching RGBY zone mask (Red=base leather, Green=overlay panels, Blue=Swoosh & laces, Yellow=outsole). Transparent background, zero text.
