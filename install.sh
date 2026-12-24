#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
PA_HOME="${POCKETAGENT_HOME:-$HOME/.local/share/pocketagent}"
if [ "$(uname -m)" != "aarch64" ] && [ "$(uname -m)" != "arm64" ]; then
  echo "ERROR: esta instalación está preparada para Android ARM64 (aarch64). Detectado: $(uname -m)" >&2
  exit 1
fi
if ! command -v pkg >/dev/null 2>&1; then
  echo "ERROR: ejecuta este script desde Termux, no desde una terminal Linux genérica." >&2
  exit 1
fi

pkg update -y
pkg upgrade -y
pkg install -y python clang cmake git make pkg-config sqlite libomp curl coreutils gettext
# llama.cpp documenta además libandroid-spawn para su entorno Termux.
pkg install -y libandroid-spawn || echo "Aviso: libandroid-spawn no está disponible en este mirror; continúa si cmake compila."

VENV="$HOME/.venvs/pocketagent"
python -m venv --system-site-packages "$VENV"
if ! "$VENV/bin/python" -c 'import setuptools.build_meta; from importlib.metadata import version; assert tuple(map(int, version("setuptools").split(".")[:2])) >= (68, 0)' >/dev/null 2>&1; then
  "$VENV/bin/pip" install setuptools wheel
fi
"$VENV/bin/pip" install --no-deps --no-build-isolation -e "$ROOT"

mkdir -p "$PA_HOME/bin"
cat > "$PREFIX/bin/pocketagent" <<'LAUNCHER'
#!/data/data/com.termux/files/usr/bin/bash
source "$HOME/.venvs/pocketagent/bin/activate"
exec python -m pocketagent.cli "$@"
LAUNCHER
chmod 755 "$PREFIX/bin/pocketagent"

if [ ! -f "$PA_HOME/config.toml" ]; then
  "$VENV/bin/python" -m pocketagent.cli init
fi

if [ "${SKIP_LLAMA_BUILD:-0}" != "1" ]; then
  bash "$ROOT/scripts/build-llama.sh"
fi

if [ "${BUILD_SQLITE_VEC:-1}" = "1" ]; then
  bash "$ROOT/scripts/build-sqlite-vec.sh" || echo "Aviso: sqlite-vec no pudo compilarse en este build. PocketAgent seguirá con fallback coseno SQLite/FTS5."
fi

echo
echo "Instalación base terminada. Modelos NO descargados automáticamente."
echo "Ejecuta: pocketagent doctor"
echo "Descarga por separado: pocketagent models fetch main|fast|embedding|vision"
echo "Para ahorrar almacenamiento puedes mover los modelos: export POCKETAGENT_MODELS_DIR=/ruta/con/espacio"
echo "No se ha creado swap: Android sin root no permite activar swapon de forma fiable."
