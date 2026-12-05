#!/bin/bash
# =============================================================================
# Despliegue de jadslink-app a Hostinger (https://link.jadsstudio.com)
#
# Uso (en tu PC, desde la raíz del repo):
#   bash jadslink-app/deploy/hostinger/deploy.sh            # revisar y desplegar
#   bash jadslink-app/deploy/hostinger/deploy.sh --check    # solo comparar, no sube nada
#
# Pasos:
#   1. Descarga lo que hay en el servidor y lo compara con el repo
#      (para no pisar cambios hechos directo en Hostinger). Pide confirmación.
#   2. Respaldo completo en ~/jadslink-app-backups/<fecha>.tar.gz (sin data/ ni venv/)
#   3. Sube api/, frontend/, requirements.txt y passenger_wsgi.py
#   4. pip install -r requirements.txt en el venv del servidor
#   5. Reinicia uvicorn (el index.php lo relanza solo) y verifica
# La base de datos (data/) y el .env del servidor NO se tocan.
# =============================================================================
set -euo pipefail

HOST="217.65.147.159"
PORT="65002"
USER_H="u938946830"
APP_DIR="/home/u938946830/jadslink-app"
SITE="https://link.jadsstudio.com"

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"   # .../jadslink-app
STAMP="$(date +%Y%m%d-%H%M%S)"
CHECK_ONLY="${1:-}"

SOCK="/tmp/jadslink-ssh-$$"
SSH=(ssh -o ControlMaster=auto -o ControlPath="$SOCK" -o ControlPersist=300 -p "$PORT" "$USER_H@$HOST")
trap 'ssh -o ControlPath="$SOCK" -O exit -p "$PORT" "$USER_H@$HOST" 2>/dev/null || true; rm -rf "$TMP"' EXIT
TMP="$(mktemp -d)"

echo "🔐 Conectando a Hostinger (la contraseña se pide una sola vez)..."
"${SSH[@]}" "test -d $APP_DIR/api" || { echo "❌ No existe $APP_DIR/api en el servidor"; exit 1; }

# ── 1. Comparar servidor vs repo ────────────────────────────────────────────
echo "🔍 [1/5] Comparando el servidor con el repo..."
"${SSH[@]}" "cd $APP_DIR && tar czf - --exclude='__pycache__' --exclude='*.pyc' api frontend requirements.txt passenger_wsgi.py 2>/dev/null" \
  | tar xzf - -C "$TMP"
DIFF_FILE="$TMP/servidor-vs-repo.diff"
diff -ruN "$TMP" "$ROOT" --exclude='__pycache__' --exclude='*.pyc' --exclude=deploy --exclude=tests \
     --exclude=scripts --exclude=README.md --exclude=data --exclude=venv --exclude='servidor-vs-repo.diff' \
     > "$DIFF_FILE" || true
echo "   Archivos que cambiarían:"
grep -E '^diff -ruN' "$DIFF_FILE" | sed -E "s#^diff -ruN [^ ]+ $ROOT/#     • #" || echo "     (ninguno)"
cp "$DIFF_FILE" "./servidor-vs-repo-$STAMP.diff"
echo "   Detalle completo: ./servidor-vs-repo-$STAMP.diff"
echo "   ⚠️  Las líneas con '-' existen SOLO en el servidor y se perderían."
if [ "$CHECK_ONLY" = "--check" ]; then echo "✅ Solo revisión (--check). No se subió nada."; exit 0; fi
read -r -p "¿Desplegar? Escribe SI para continuar: " OK
[ "$OK" = "SI" ] || { echo "Cancelado."; exit 0; }

# ── 2. Respaldo ─────────────────────────────────────────────────────────────
echo "💾 [2/5] Respaldo en ~/jadslink-app-backups/$STAMP.tar.gz ..."
"${SSH[@]}" "mkdir -p ~/jadslink-app-backups && cd $APP_DIR && tar czf ~/jadslink-app-backups/$STAMP.tar.gz \
  --exclude=venv --exclude=data --exclude='__pycache__' api frontend requirements.txt passenger_wsgi.py"

# ── 3. Subir código ─────────────────────────────────────────────────────────
echo "⬆️  [3/5] Subiendo código..."
tar czf - -C "$ROOT" --exclude='__pycache__' --exclude='*.pyc' api frontend requirements.txt passenger_wsgi.py \
  | "${SSH[@]}" "cd $APP_DIR && tar xzf -"

# Si LiteSpeed sirve archivos estáticos desde la carpeta pública (antes del proxy),
# actualizarlos también para que no queden versiones viejas.
PUB=$("${SSH[@]}" "grep -l 'UVICORN_PORT' ~/domains/*/public_html/*/index.php ~/domains/*/public_html/index.php 2>/dev/null | head -1 | xargs -r dirname" || true)
if [ -n "$PUB" ]; then
  echo "   Carpeta pública: $PUB"
  "${SSH[@]}" "cd $PUB && for f in site.webmanifest; do [ -f \$f ] && cp \$f \$f.bak-$STAMP && cp $APP_DIR/frontend/\$f \$f && echo '   ✅ '\$f; done; \
     if [ -d static ]; then cp -r static static.bak-$STAMP && cp -r $APP_DIR/frontend/static/. static/ && echo '   ✅ static/'; fi; true"
fi

# ── 4. Dependencias ─────────────────────────────────────────────────────────
echo "📦 [4/5] Instalando dependencias (requests, qrcode, pillow)..."
"${SSH[@]}" "cd $APP_DIR && venv/bin/python3.11 -m pip install -q -r requirements.txt 2>&1 | tail -3"

# ── 5. Reinicio y verificación ──────────────────────────────────────────────
echo "🔄 [5/5] Reiniciando uvicorn..."
"${SSH[@]}" "pkill -f 'uvicorn api.main:app' || true"
sleep 2
for i in 1 2 3 4 5; do
  code=$(curl -s -o /dev/null -w '%{http_code}' "$SITE/health" || true)
  [ "$code" = "200" ] && break; sleep 3
done
echo ""
printf "   %-32s %s\n" "/health"               "$(curl -s -o /dev/null -w '%{http_code}' "$SITE/health")"
printf "   %-32s %s\n" "/api/exchange/current" "$(curl -s -o /dev/null -w '%{http_code}' "$SITE/api/exchange/current")"
printf "   %-32s %s\n" "/api/qr"               "$(curl -s -o /dev/null -w '%{http_code} %{content_type}' "$SITE/api/qr?data=test")"
printf "   %-32s %s\n" "/static/images/logo.png" "$(curl -s -o /dev/null -w '%{http_code}' "$SITE/static/images/logo.png")"
printf "   %-32s %s\n" "/site.webmanifest"     "$(curl -s -o /dev/null -w '%{http_code}' "$SITE/site.webmanifest")"
echo ""
echo "✅ Listo. Si algo falla, revisa: ssh -p $PORT $USER_H@$HOST 'tail -50 $APP_DIR/uvicorn.log'"
echo "   Revertir: ssh -p $PORT $USER_H@$HOST 'cd $APP_DIR && tar xzf ~/jadslink-app-backups/$STAMP.tar.gz && pkill -f \"uvicorn api.main:app\"'"
echo "   Recuerda purgar la caché de Cloudflare si ves el logo viejo."
