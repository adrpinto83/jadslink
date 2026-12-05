#!/bin/bash
# =============================================================================
# JADSlink - Despliegue a producción en Hostinger (dashboard + API)
# Uso (desde la raíz del repo, en tu PC):  bash deploy_produccion_hostinger.sh
#   - Compila el dashboard y lo sube
#   - Sube los archivos cambiados de la API (respaldo previo en el servidor)
#   - Reinicia uvicorn y verifica que responda
# =============================================================================
set -e

HOST="217.65.147.159"
PORT="65002"
USER_H="u938946830"
DASH_PATH="/home/u938946830/domains/wheat-pigeon-347024.hostingersite.com/public_html/dashboard"
API_DIR="/home/u938946830/jadslink-deploy/api"
LOG_FILE="/tmp/uvicorn.log"

# Archivos de la API que cambian en este despliegue (logo oficial)
API_FILES=(
  "portal/index.html"
  "services/ticket_service.py"
  "static/brand/jadslink-icon.png"
)

ROOT="$(cd "$(dirname "$0")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"

# Reutiliza una sola conexión SSH (pide la contraseña una sola vez)
SOCK="/tmp/jadslink-ssh-$$"
SSH="ssh -o ControlMaster=auto -o ControlPath=$SOCK -o ControlPersist=120 -p $PORT $USER_H@$HOST"
SCP="scp -o ControlPath=$SOCK -P $PORT"
trap 'ssh -o ControlPath=$SOCK -O exit -p $PORT $USER_H@$HOST 2>/dev/null || true' EXIT

echo "🔐 [0/4] Conectando a Hostinger..."
$SSH "test -d $API_DIR" || { echo "❌ No existe $API_DIR en el servidor"; exit 1; }

echo "📦 [1/4] Compilando dashboard..."
(cd "$ROOT/dashboard" && npm install --silent && npm run build)

echo "⬆️  [2/4] Subiendo dashboard..."
$SCP -r "$ROOT/dashboard/dist/"* "$USER_H@$HOST:$DASH_PATH/"

echo "⬆️  [3/4] Subiendo API (respaldo en $API_DIR/.backup-$STAMP)..."
for f in "${API_FILES[@]}"; do
  $SSH "mkdir -p '$API_DIR/$(dirname "$f")' '$API_DIR/.backup-$STAMP/$(dirname "$f")'; \
        [ -f '$API_DIR/$f' ] && cp '$API_DIR/$f' '$API_DIR/.backup-$STAMP/$f' || true"
  $SCP "$ROOT/api/$f" "$USER_H@$HOST:$API_DIR/$f"
  echo "   ✅ $f"
done

echo "🔄 [4/4] Reiniciando API..."
$SSH "pkill -f 'uvicorn main:app' || true; sleep 2; \
      cd $API_DIR && nohup python3 -m uvicorn main:app --host 127.0.0.1 --port 8000 --workers 1 > $LOG_FILE 2>&1 & \
      sleep 6; curl -s -o /dev/null -w '   API HTTP %{http_code}\n' http://127.0.0.1:8000/docs || echo '   ⚠️ API no responde, ver $LOG_FILE'; \
      python3 -c 'import qrcode, PIL' 2>/dev/null && echo '   ✅ qrcode + Pillow OK' || echo '   ⚠️ Falta qrcode[pil]: pip3 install --user \"qrcode[pil]==7.4.*\"'"

echo ""
echo "✅ Producción actualizada."
echo "   Revertir API: $SSH \"cp -r $API_DIR/.backup-$STAMP/* $API_DIR/\" y reiniciar."
