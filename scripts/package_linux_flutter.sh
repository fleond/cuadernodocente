#!/usr/bin/env bash
set -euo pipefail

BUNDLE_DIR="${1:?Ruta del bundle Linux}"
ICON_PNG="${2:?Ruta del icono PNG}"
OUT_TAR="${3:?Ruta de salida .tar.gz}"
APP_NAME="${4:-Cuaderno del docente}"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

APP_DIR="$STAGE/cuaderno-del-docente"
mkdir -p "$APP_DIR"
cp -a "$BUNDLE_DIR/." "$APP_DIR/"
cp "$ICON_PNG" "$APP_DIR/cuaderno-docente.png"

cat > "$APP_DIR/cuaderno-docente.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=$APP_NAME
Comment=Notas, asistencia, plano del aula y observador de convivencia sin conexión
Exec=cuaderno_docente_flutter
Icon=cuaderno-docente
Terminal=false
Categories=Education;Office;
StartupWMClass=cuaderno_docente_flutter
EOF

cat > "$APP_DIR/instalar-acceso-directo.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
APP_SHARE="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
ICON_SHARE="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/512x512/apps"
mkdir -p "$APP_SHARE" "$ICON_SHARE"
cp "$DIR/cuaderno-docente.png" "$ICON_SHARE/cuaderno-docente.png"
sed "s|^Exec=.*|Exec=\"$DIR/cuaderno_docente_flutter\"|" "$DIR/cuaderno-docente.desktop" > "$APP_SHARE/cuaderno-docente.desktop"
chmod +x "$APP_SHARE/cuaderno-docente.desktop"
echo "Acceso directo instalado en $APP_SHARE/cuaderno-docente.desktop"
EOF
chmod +x "$APP_DIR/instalar-acceso-directo.sh"

tar -czf "$OUT_TAR" -C "$STAGE" cuaderno-del-docente
ls -lh "$OUT_TAR"
