# Versión web de NEX

El preset `Web` exporta el juego sin soporte de hilos, para que funcione en GitHub Pages sin cabeceras especiales. Godot usa el renderizador Compatibility en la web: algunos efectos y el audio pueden diferir de la versión de escritorio y deben probarse en el navegador.

## Activación tras aprobar y subir los cambios

1. En el repositorio de GitHub, abre **Settings → Pages**.
2. En **Build and deployment → Source**, selecciona **GitHub Actions**.
3. El flujo «Exportar y publicar en GitHub Pages» se ejecutará al subir cambios a `main`; también puede iniciarse manualmente desde **Actions**.
4. Cuando termine correctamente, la dirección prevista es <https://crosss-94.github.io/Project-nex/>. La dirección definitiva aparece en la ejecución y en Settings → Pages.

La configuración de Pages requiere permisos de administración del repositorio. No se necesitan tokens personales dentro del código ni del flujo.

## Prueba local

Instala Godot 4.7 y sus plantillas de exportación, y ejecuta desde la raíz del proyecto:

```sh
mkdir -p build/web
godot --headless --editor --path . --import
godot --headless --path . --export-release Web build/web/index.html
cd build/web
python3 -m http.server 8000
```

Abre `http://localhost:8000/` en un navegador con WebGL 2. No abras el HTML directamente como archivo: necesita servirse por HTTP. Los controles actuales requieren teclado. Comprueba el audio, las transiciones, los diálogos y el recorrido completo antes de dar la versión web por validada.
