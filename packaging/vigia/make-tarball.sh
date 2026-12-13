#!/usr/bin/env bash
# Empaqueta un binario `vigia` ya compilado en el tarball de release:
#
#   vigia-x86_64-linux.tar.gz          (contrato con el actualizador: no cambies el nombre)
#   vigia-x86_64-linux.tar.gz.sha256   (formato de `sha256sum`: "<hex>  vigia-x86_64-linux.tar.gz")
#
# Contenido, bajo un único directorio raíz `vigia-x86_64-linux/`:
#
#   vigia            binario (0755)
#   vigia.desktop    lanzador (Exec=vigia, Icon=vigia)
#   vigia.png        icono 128x128
#   LICENSE          GPL-3.0-only
#   README.md        README de Vigía
#
# Uso: packaging/vigia/make-tarball.sh RUTA_AL_BINARIO DIRECTORIO_DE_SALIDA
set -euo pipefail
umask 022

if [ "$#" -ne 2 ]; then
  echo "Uso: $0 RUTA_AL_BINARIO DIRECTORIO_DE_SALIDA" >&2
  exit 2
fi

bin_src=$1
out_dir=$2
repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
name=vigia-x86_64-linux
asset="${name}.tar.gz"

[ -x "$bin_src" ] || { echo "No es un ejecutable: ${bin_src}" >&2; exit 1; }
for path in \
  "${repo_root}/experiments/gpui-overlay/vigia.desktop" \
  "${repo_root}/app/src-tauri/icons/128x128.png" \
  "${repo_root}/LICENSE" \
  "${repo_root}/experiments/gpui-overlay/README.md"; do
  [ -f "$path" ] || { echo "Falta ${path}" >&2; exit 1; }
done

mkdir -p "$out_dir"
out_dir="$(cd -- "$out_dir" && pwd)"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT

# -s quita la tabla de símbolos (unos 8 MiB menos en el binario de release).
install -Dm755 -s "$bin_src" "${stage}/${name}/vigia"
install -Dm644 "${repo_root}/experiments/gpui-overlay/vigia.desktop" "${stage}/${name}/vigia.desktop"
install -Dm644 "${repo_root}/app/src-tauri/icons/128x128.png" "${stage}/${name}/vigia.png"
install -Dm644 "${repo_root}/LICENSE" "${stage}/${name}/LICENSE"
install -Dm644 "${repo_root}/experiments/gpui-overlay/README.md" "${stage}/${name}/README.md"

# Archivo reproducible: orden, dueño y fechas fijos. SOURCE_DATE_EPOCH lo fija CI con la fecha
# del commit; en local cae a la del último commit o, sin git, a 0.
epoch="${SOURCE_DATE_EPOCH:-$(git -C "$repo_root" log -1 --format=%ct 2>/dev/null || echo 0)}"
tar --sort=name --owner=0 --group=0 --numeric-owner --mtime="@${epoch}" \
  --format=gnu -C "$stage" -cf - "$name" | gzip -n -9 >"${out_dir}/${asset}"

(cd "$out_dir" && sha256sum "$asset" >"${asset}.sha256")

echo "${out_dir}/${asset}"
echo "${out_dir}/${asset}.sha256"
