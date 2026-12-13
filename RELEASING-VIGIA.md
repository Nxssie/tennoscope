# Publicar una versión de Vigía

Un push a `main` o una PR que toque Vigía ejecuta [Vigía CI](.github/workflows/vigia-ci.yml).
Un tag `vigia-vX.Y.Z` ejecuta [Vigía release](.github/workflows/vigia-release.yml), que compila,
prueba y deja un **borrador** de release. Nada es público hasta que lo publicas a mano.

Los tags `v*` siguen siendo de TennoScope (Tauri); `release.yml` excluye `vigia-v*`.

## Versión

- Estable: `X.Y.Z` en `experiments/gpui-overlay/Cargo.toml`, tag `vigia-vX.Y.Z`.
- Candidata: misma versión base en `Cargo.toml` (o `X.Y.Z-rc1`), tag `vigia-vX.Y.Z-rc1`. El
  workflow la marca como prerelease. Las candidatas no van a los PKGBUILD.

El workflow rechaza un tag que no coincida con la versión del crate.

## Preparar

1. Parte de un `main` limpio y con Vigía CI en verde en ese commit.
2. Sube `version` en `experiments/gpui-overlay/Cargo.toml` y regenera su lock sin actualizar
   dependencias (GPUI y `libc` están fijados):

   ```sh
   cd experiments/gpui-overlay
   cargo update --workspace --offline
   git diff Cargo.lock   # solo debe cambiar la versión de vigia
   ```

3. Comprueba en local lo mismo que CI:

   ```sh
   cargo fmt --check
   cargo clippy --locked --all-targets -- -D warnings
   cargo test --locked
   cargo build --locked --release --bin vigia
   cd ../..
   packaging/vigia/make-tarball.sh experiments/gpui-overlay/target/release/vigia /tmp/vigia-dist
   packaging/vigia/build-deb.sh --out /tmp/vigia-dist
   ```

4. Revisa que el README de Vigía, los fixtures y las notas no lleven identificadores de jugador,
   secretos, correos personales ni rutas de tu equipo.
5. Commit (`chore(vigia): release X.Y.Z`), merge a `main` y espera a Vigía CI en ese commit.

## Etiquetar

```sh
git tag -a vigia-vX.Y.Z -m "Vigía X.Y.Z" <commit-de-main>
git push origin vigia-vX.Y.Z
```

No muevas un tag ya publicado: si algo sale mal, sube la versión.

## Verificar el borrador

Espera a que termine *Vigía release* en el tag. Una ejecución verde en otro commit no vale.

- Título `Vigía X.Y.Z`, tag y commit correctos; prerelease solo si el tag lleva sufijo.
- Assets: `vigia-x86_64-linux.tar.gz`, `vigia-x86_64-linux.tar.gz.sha256` y
  `vigia_X.Y.Z_amd64.deb`. Los dos primeros son el contrato con el actualizador: mismo nombre
  siempre.
- Descárgalos con acceso autenticado (un borrador no tiene URL pública) y comprueba:

  ```sh
  gh release download vigia-vX.Y.Z --dir /tmp/vigia-check
  cd /tmp/vigia-check
  sha256sum --check vigia-x86_64-linux.tar.gz.sha256
  tar -tzf vigia-x86_64-linux.tar.gz        # un directorio vigia-x86_64-linux/ con 5 archivos
  tar -xzf vigia-x86_64-linux.tar.gz && ./vigia-x86_64-linux/vigia --help
  objdump -T vigia-x86_64-linux/vigia | grep -o 'GLIBC_[0-9.]*' | sort -Vu | tail -1   # ≤ 2.35
  ```

- Arranca el binario descargado en una sesión X11 o XWayland: la colección abre y la demo del
  overlay muestra las tarjetas `PRUEBA`.
- Instala el `.deb` en un Ubuntu 22.04 o Debian 12 limpio (contenedor o VM): APT debe traer
  `tesseract-ocr` y `tesseract-ocr-eng`.
- Sustituye las notas generadas por un resumen para jugadores con enlace a
  [packaging/vigia/README.md](packaging/vigia/README.md#plataformas) (plataformas y límites).

Publica solo cuando todo lo anterior pase. Después comprueba que las URL públicas de los assets
responden:

```sh
curl -fsIL https://github.com/Nxssie/tennoscope/releases/download/vigia-vX.Y.Z/vigia-x86_64-linux.tar.gz
```

## Después de publicar (solo estables)

Actualiza los PKGBUILD de Arch y CachyOS contra los archivos ya públicos:

```sh
packaging/vigia/update-pkgbuild-sums.sh X.Y.Z
# pkgrel=1 en ambos si la versión cambió
(cd packaging/vigia && makepkg --printsrcinfo >/dev/null)
(cd packaging/vigia/bin && makepkg --verifysource)
```

El script comprueba el tarball contra su `.sha256` antes de fijar los hashes. Commit
(`chore(vigia): pin PKGBUILDs to X.Y.Z`) a `main`.

## Retirar una versión

Quita la release o márcala como prerelease para que el actualizador deje de ofrecerla, apunta qué
versión era y publica la corrección con una versión nueva. Borrar la release no retira los binarios
ya descargados. Conserva el tag como registro de lo que se publicó.
