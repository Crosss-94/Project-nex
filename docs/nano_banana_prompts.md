# NEX — Assets Generados/Editados con Nano Banana y Especificación de Rejilla

Este documento recoge todos los *assets* generados o editados directamente con **Nano Banana** ya integrados en el proyecto, junto con la especificación exacta de la rejilla `6 × 4` (`768 × 640`) para futuras ampliaciones.

---

## 1. Assets generados/editados con Nano Banana integrados

| Asset | Ruta destino | Resolución | Notas |
| :--- | :--- | :--- | :--- |
| Fondo Núcleo de Energía (Título) | `res://assets/environments/title_core_bg.png` | `1920 × 1080` | Sin texto + shader `title_core.gdshader` + partículas + parallax |
| Ente Espectral | `res://assets/sprites/entities/spectral_entity.png` | `340 × 360` | Fondo alfa real + shader `spectral_entity.gdshader` |
| Habitación de Héctor limpia | `res://assets/environments/bedroom_hector_bg.png` | `1920 × 1440` | Mochila decorativa del suelo eliminada limpiamente con Nano Banana |
| Despertador digital `7:45` | `res://assets/sprites/props/alarm_clock.png` | `88 × 72` | Pixel art isométrico con `alarm_pulse.gdshader` |
| Mochila escolar (entrada) | `res://assets/sprites/props/backpack_prop.png` | `116 × 132` | Pixel art carbón oscuro con llave cian, alfa real |
| Pijama de Marcos & Héctor | `res://assets/sprites/characters/{marcos,hector}/pajamas.png` | `768 × 640` (`6×4`) | Editados 1:1 con Nano Banana sobre las fichas oficiales |
| Caminata (*in-betweens*) de Marcos & Héctor | `res://assets/sprites/characters/{marcos,hector}/dressed_with_shoes.png` | `768 × 640` (`6×4`) | Frames de paso con rodilla flexionada, suela visible y balanceo de brazos generados con Nano Banana |
| Mochila equipada ceñida (4 dir.) | `res://assets/sprites/characters/{marcos,hector}/backpack_overlay.png` | `768 × 640` (`6×4`) | Extraída directamente de las fichas editadas con Nano Banana (mochila carbón redondeada, sin bloques azules planos) |

---

## 2. Especificación de rejilla `6 × 4` (`768 × 640`)

* **Celda:** `128 × 160` px, pies apoyados en `y = 152`, centro horizontal `x = 64` (`offset = Vector2(0, -72)`).
* **Filas:** `0 = down`, `1 = up`, `2 = left`, `3 = right`.
* **Columnas:**
  * `0`: `idle_0` (reposo)
  * `1`: `idle_breathe` (respiración suave)
  * `2`: `walk_contact_L` (contacto izquierdo + balanceo brazo derecho)
  * `3`: `walk_passing_1` (paso intermedio)
  * `4`: `walk_contact_R` (contacto derecho + balanceo brazo izquierdo)
  * `5`: `walk_passing_2` (paso intermedio)
