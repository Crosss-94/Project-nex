# Cambios

Este documento recoge las modificaciones y su explicación. Se actualizará antes de cada commit con los cambios incluidos en él.

## Versión web y GitHub Pages

- Se ha añadido `export_presets.cfg` con un preset de exportación Web sin hilos. Esto evita la necesidad de cabeceras de aislamiento especiales para alojar el juego en GitHub Pages; Godot utiliza el renderizador Compatibility en la web.
- Se ha añadido `.github/workflows/pages.yml` para descargar Godot 4.7 y sus plantillas web, importar los recursos, exportar el juego y publicarlo con GitHub Actions. El flujo se ejecuta al actualizar `main` y también se puede lanzar manualmente.
- Se ha añadido `docs/publicacion-web.md` con los pasos de activación de GitHub Pages y de prueba local.
- Se ha exportado y probado localmente la carga de la pantalla de inicio en Chromium. Quedan pendientes las pruebas del audio, los diálogos y el recorrido completo en navegador. La exportación generada no se incluye en el repositorio; el flujo la generará en cada publicación.
- Se crea este registro para documentar los cambios y sus motivos en futuros commits.

**Publicación:** requiere que una persona con permisos de administración seleccione GitHub Actions como origen en Settings → Pages. La dirección prevista es `https://crosss-94.github.io/Project-nex/`; la dirección definitiva se confirma en GitHub Pages.
