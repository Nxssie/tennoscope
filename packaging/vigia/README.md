# Empaquetado de Vigía

Vigía es la app nativa GPUI de `experiments/gpui-overlay` (binario `vigia`). Este directorio
contiene todo lo necesario para distribuirla. El empaquetado de TennoScope (Tauri) que está en
`packaging/` es la referencia heredada y no se usa aquí.

| Archivo | Para qué |
| --- | --- |
| [`make-tarball.sh`](make-tarball.sh) | Empaqueta un binario ya compilado en `vigia-x86_64-linux.tar.gz` y su `.sha256` |
| [`build-deb.sh`](build-deb.sh) | Construye `vigia_<versión>_amd64.deb` (con `dpkg-deb`, o con `ar` y `tar` donde no lo hay) |
| [`PKGBUILD`](PKGBUILD) | Paquete `vigia` para Arch y CachyOS: compila desde el tag `vigia-vX.Y.Z` |
| [`bin/PKGBUILD`](bin/PKGBUILD) | Paquete `vigia-bin`: reempaqueta el tarball de la release, sin toolchain |
| [`update-pkgbuild-sums.sh`](update-pkgbuild-sums.sh) | Fija `pkgver` y `sha256sums` de ambos PKGBUILD contra una release pública |

Los workflows son [`vigia-release.yml`](../../.github/workflows/vigia-release.yml) (tags
`vigia-v*`) y [`vigia-ci.yml`](../../.github/workflows/vigia-ci.yml) (PR y `main`). Cómo publicar
una versión: [RELEASING-VIGIA.md](../../RELEASING-VIGIA.md).

## Artefactos de una release

Cada tag `vigia-vX.Y.Z` deja un borrador de release con:

- `vigia-x86_64-linux.tar.gz`: un único directorio `vigia-x86_64-linux/` con `vigia`,
  `vigia.desktop`, `vigia.png`, `LICENSE` y `README.md`.
- `vigia-x86_64-linux.tar.gz.sha256`: salida de `sha256sum`, verificable con
  `sha256sum --check`.
- `vigia_X.Y.Z_amd64.deb`.

El nombre del tarball, el de su `.sha256` y el esquema de tags son un contrato con el
actualizador de Vigía: no los cambies sin cambiarlo también allí.

El binario se compila en Ubuntu 22.04, así que pide glibc 2.35 o posterior. Enlaza solo con
glibc, `libgcc_s`, `libxcb`, `libxkbcommon` y `libxkbcommon-x11`, y carga Vulkan
(`libvulkan.so.1`) en tiempo de ejecución. SQLite va compilado dentro.

## Dependencias en ejecución

| | Arch / CachyOS | Debian / Ubuntu |
| --- | --- | --- |
| Obligatorias | `libxcb libxkbcommon libxkbcommon-x11 vulkan-icd-loader tesseract tesseract-data-eng` | `libxcb1 libxkbcommon0 libxkbcommon-x11-0 libvulkan1 tesseract-ocr tesseract-ocr-eng` |
| Recomendadas | `tesseract-data-spa`, un `vulkan-driver` (mesa) | `tesseract-ocr-spa`, `mesa-vulkan-drivers` |

Tesseract no se enlaza: Vigía ejecuta `tesseract` desde `PATH` y respeta `TESSDATA_PREFIX`. Sin
él, la colección funciona pero el overlay no lee las recompensas. Por eso los paquetes lo declaran
como dependencia y no como opcional.

## Instalación

### Arch y CachyOS

Son recetas del repositorio, no paquetes de AUR:

```sh
cd packaging/vigia/bin && makepkg -si   # vigia-bin: binario de la release
cd packaging/vigia && makepkg -si       # vigia: compila desde el tag (cargo y clang)
```

Mientras `sha256sums` valga `SKIP` (versión aún sin publicar), `vigia-bin` sigue comprobando el
tarball contra el `.sha256` de la release en `prepare()`. Al publicar una versión,
`update-pkgbuild-sums.sh` fija los dos hashes.

`vigia` compila con `options=('!lto')`, igual que TennoScope: el `-flto=auto` de `makepkg.conf`
convierte el SQLite que compila `rusqlite` en IR de GCC que el enlazador de Rust no lee.

### Debian y Ubuntu

```sh
sudo apt install ./vigia_X.Y.Z_amd64.deb
```

Para construirlo en local: `packaging/vigia/build-deb.sh` (compila en release si no le pasas
`--binary`). En CI, `dpkg-shlibdeps` calcula las dependencias de bibliotecas; sin él, el script
usa una lista fija y toma el suelo de glibc del binario.

### Cualquier distribución (tarball)

```sh
sha256sum --check vigia-x86_64-linux.tar.gz.sha256
tar -xzf vigia-x86_64-linux.tar.gz
install -Dm755 vigia-x86_64-linux/vigia ~/.local/bin/vigia
install -Dm644 vigia-x86_64-linux/vigia.desktop ~/.local/share/applications/vigia.desktop
install -Dm644 vigia-x86_64-linux/vigia.png ~/.local/share/icons/hicolor/128x128/apps/vigia.png
```

El `.desktop` usa `Exec=vigia`, así que `~/.local/bin` tiene que estar en el `PATH` de la sesión
gráfica; si no, cambia `Exec=` por la ruta absoluta. Para instalar desde el código fuente sin
paquete, [`install-local.sh`](../../experiments/gpui-overlay/install-local.sh) hace lo mismo con
ruta absoluta.

### AppImage: no

No hay AppImage, a propósito:

- **No resuelve la dependencia difícil.** Lo único que el usuario tiene que instalar aparte es
  Tesseract con sus modelos, y una AppImage que lo deja como dependencia del sistema no ahorra ese
  paso. Meterlo dentro (binario, `libtesseract`, `libleptonica` y sus dependencias, más 15–25 MB
  de `traineddata` por idioma) es otro proyecto, y Vigía tendría que buscar ese `tesseract` en
  lugar del de `PATH`, lo que toca código de `src/`.
- **No aporta portabilidad.** El binario ya es casi autocontenido: solo pide glibc ≥ 2.35,
  `libxcb`, `libxkbcommon(-x11)` y el cargador de Vulkan, que están en cualquier escritorio X11.
  El tarball funciona igual en las mismas máquinas.
- **Añade fricción.** Necesita FUSE 2 (ausente por defecto en varias distribuciones recientes) o
  `--appimage-extract-and-run`, y su actualización (zsync o AppImageUpdate) no encaja con el
  actualizador de Vigía, que reemplaza el binario a partir del tarball.

Si algún día se empaqueta Tesseract con Vigía, la AppImage (o un Flatpak) volverían a tener
sentido.

## Plataformas

Vigía funciona **solo en Linux, sobre X11 o XWayland**. Si arranca con `WAYLAND_DISPLAY` y
`DISPLAY` definidas, se relanza sin `WAYLAND_DISPLAY` para que GPUI use XWayland.

### Por qué no hay Wayland nativo

GPUI soporta Wayland, pero el overlay de Vigía no puede hacer allí lo que necesita:

- **Posición global.** El overlay se coloca en las coordenadas absolutas de la ventana del juego.
  Un cliente Wayland no puede posicionar sus ventanas ni conocer dónde están las de otros.
- **Click-through y sin foco.** Las tarjetas usan la extensión X Shape (región de entrada vacía) y
  `override_redirect` para no robar foco ni clics. En Wayland eso exige `wlr-layer-shell`, que
  GNOME no implementa y que cada compositor apila a su manera.
- **Captura de la ventana del juego.** Vigía lee los píxeles de la ventana de Warframe con X11.
  En Wayland solo existe la captura por portal, con diálogo de permiso y sin una API estable para
  elegir una ventana concreta.

Warframe con Proton corre igualmente en XWayland, así que Vigía en XWayland lo ve sin problemas
en KWin, GNOME (Mutter) y los compositores wlroots. El apilado y el foco pueden variar según el
compositor; está probado con KWin.

### Por qué no hay Windows

Toda la integración con el sistema de Vigía es X11 (`x11rb`): localizar la ventana, capturarla,
el overlay click-through y el apilado. En Windows harían falta ventanas por capas con
`WS_EX_TRANSPARENT`, captura con Windows.Graphics.Capture, Tesseract empaquetado (Windows no tiene
gestor de paquetes que lo aporte) y otra búsqueda de `EE.log`. Es un port aparte, y no hay CI ni
máquina Windows para probarlo. TennoScope (Tauri) sigue siendo la opción para Windows.

### Steam Deck

Sin probar en hardware; lo siguiente es lo que se espera de cómo funciona SteamOS 3.

**Modo escritorio.** Es una sesión de Plasma (X11 en SteamOS 3; si tu versión arranca Plasma en
Wayland, Vigía se relanza en XWayland). El sistema de archivos raíz es de solo lectura y `pacman`
pierde lo instalado con cada actualización, así que no instales Tesseract en el sistema. Lo más
limpio es meter Vigía y Tesseract en un contenedor de distrobox (viene con SteamOS 3.5+), que
comparte `$HOME`, `DISPLAY` y por tanto la ventana del juego y `EE.log`:

```sh
distrobox create --name vigia --image archlinux:latest
distrobox enter vigia
# dentro del contenedor:
sudo pacman -S --needed base-devel git tesseract tesseract-data-eng tesseract-data-spa
git clone https://github.com/Nxssie/tennoscope && cd tennoscope/packaging/vigia/bin && makepkg -si
distrobox-export --app vigia   # crea el lanzador en el menú del escritorio
```

Alternativa sin contenedor: el tarball en `~/.local/bin` y Tesseract exportado desde un contenedor
con `distrobox-export --bin /usr/bin/tesseract --export-path ~/.local/bin`; en ese caso
`~/.local/bin` debe estar en el `PATH` con el que se lanza Vigía.

**Modo juego (gamescope).** No soportado. Gamescope ejecuta el juego en su propio servidor
XWayland y solo compone la ventana enfocada y las capas que se marcan como overlay
(`GAMESCOPE_EXTERNAL_OVERLAY`, que usan el overlay de Steam o MangoHud). Las ventanas de Vigía no
llevan esa marca, así que no se verían aunque Vigía se lanzara en el mismo `DISPLAY` que el juego,
y la captura X11 de un juego que presenta por Vulkan a gamescope puede salir en negro. Lo mismo
vale para gamescope anidado en el escritorio (`gamescope -- %command%`). Soportarlo exigiría
marcar las ventanas con ese átomo y capturar de otra forma; queda como trabajo futuro.

### Wine con escritorio virtual

Con *Emulate a virtual desktop* activado (winecfg, Lutris, Bottles), Wine crea una ventana de nivel
superior para el escritorio (clase `explorer.exe`) y anida dentro la ventana del juego. Vigía busca
el juego en `_NET_CLIENT_LIST` por `WM_CLASS` (`steam_app_230410` o `warframe.x64.exe`), y esa
lista solo contiene ventanas de nivel superior, así que **no encuentra el juego**: sin captura ni
overlay. Desactiva el escritorio virtual o usa Proton desde Steam, que no lo activa.

**Trabajo futuro (no implementado).** TennoScope lo resolvía con un recorrido de
`xwininfo -root -tree` como último recurso (`app/src-tauri/src/reward_capture/x11.rs`, la rama
Linux de la búsqueda de ventana y `warframe_window_from_xwininfo_tree`): tomaba las líneas con título
`"Warframe"`, descartaba las ventanas auxiliares de 1×1 de Wine y se quedaba con la mayor de al
menos 100×100, usando su posición absoluta. En Vigía es poco esfuerzo y no hace falta `xwininfo`:
cuando `locate` (`experiments/gpui-overlay/src/reward_capture.rs`) no encuentre nada en
`_NET_CLIENT_LIST`, recorrer con `QueryTree` los hijos de las ventanas de nivel superior, filtrar
por `WM_NAME`/`WM_CLASS` como hoy y pasar el mayor por el mismo `translate_coordinates` que ya da
la posición absoluta. Conviene limitar el recorrido a unos segundos entre intentos, como hacía
TennoScope, porque se repite en cada sondeo de captura. El overlay no necesita cambios: ya se
coloca en coordenadas raíz.
