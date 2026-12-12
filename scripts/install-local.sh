#!/usr/bin/env bash
# Build a release binary of this checkout and install it for the current user.
#
# Installs ~/.local/bin/tennoscope-es plus a desktop entry. A binary outside an AppImage is
# classified as an unknown install, so the self-updater never replaces it with upstream.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
bin_dir="${HOME}/.local/bin"
apps_dir="${HOME}/.local/share/applications"
icons_dir="${HOME}/.local/share/icons/hicolor/128x128/apps"
name="tennoscope-es"
# The window's class/app_id is the binary name (KWin reports `tennoscope-es`). The desktop shell
# finds a window's icon through the desktop file of that name, so the entry is named after it.
app_id="io.github.deftera186.tennoscope"

# Tauri's beforeBuildCommand calls `pnpm` itself, so without a system pnpm a shim goes on PATH.
if ! type -P pnpm >/dev/null 2>&1; then
  shim="$(mktemp -d)"
  trap 'rm -rf "${shim}"' EXIT
  printf '#!/bin/sh\nexec npx -y pnpm@10.33.2 "$@"\n' > "${shim}/pnpm"
  chmod +x "${shim}/pnpm"
  export PATH="${shim}:${PATH}"
fi

cd "${repo}/app"
pnpm install --frozen-lockfile
# --no-bundle: only the binary, with the frontend embedded. No AppImage, no updater artifacts.
pnpm tauri build --no-bundle

mkdir -p "${bin_dir}" "${apps_dir}" "${icons_dir}"
install -m 755 "${repo}/target/release/tennoscope" "${bin_dir}/${name}"
install -m 644 "${repo}/app/src-tauri/icons/128x128.png" "${icons_dir}/${app_id}.png"
install -Dm 644 "${repo}/app/src-tauri/icons/source/tennoscope.svg" "${HOME}/.local/share/icons/hicolor/scalable/apps/${app_id}.svg"
rm -f "${apps_dir}/${app_id}.desktop" "${icons_dir}/${name}.png"

cat > "${apps_dir}/${name}.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=TennoScope (ES)
Comment=Warframe relic reward advisor, Spanish client build
Exec=${bin_dir}/${name}
Icon=${app_id}
Terminal=false
Categories=Game;Utility;
StartupWMClass=${name}
EOF

command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "${apps_dir}" || true
# KDE keeps rendered icons in its own cache, keyed by name, across installs.
rm -f "${HOME}/.cache/icon-cache.kcache"
command -v kbuildsycoca6 >/dev/null 2>&1 && kbuildsycoca6 >/dev/null 2>&1 || true
echo "Installed ${bin_dir}/${name} ($(git -C "${repo}" rev-parse --short HEAD)$(git -C "${repo}" diff --quiet || echo '-dirty'))"
echo "Log: ~/.local/share/io.github.deftera186.tennoscope/logs/tennoscope.log"
