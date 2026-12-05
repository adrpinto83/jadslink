"""QR propio con el logo oficial de JADSLink al centro.

GET /api/qr?data=...&size=130&fg=000000&bg=ffffff  → image/png

Reemplaza a api.qrserver.com (servicio externo). Si `qrcode`/Pillow no
están instalados en el servidor, redirige al servicio externo para no romper
los QR existentes.
"""
import os
import re
from functools import lru_cache
from io import BytesIO
from urllib.parse import urlencode

from fastapi import APIRouter, HTTPException, Query
from fastapi.responses import RedirectResponse, Response

router = APIRouter(prefix="/api/qr", tags=["qr"])

LOGO_PATH = os.path.join(
    os.path.dirname(__file__), "..", "..", "frontend", "static", "images", "icon-192.png"
)
LOGO_RATIO = 0.22  # fracción del ancho; con corrección H (30%) el QR sigue legible
HEX = re.compile(r"^[0-9a-fA-F]{6}$")


def _rgb(h: str) -> tuple:
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def qr_url(data: str, size: int = 130, fg: str = "000000", bg: str = "ffffff") -> str:
    """URL relativa del QR para usar en <img src>."""
    return "/api/qr?" + urlencode({"data": data, "size": size, "fg": fg, "bg": bg})


@lru_cache(maxsize=512)
def render_qr(data: str, size: int, fg: str, bg: str) -> bytes:
    import qrcode
    from PIL import Image

    qr = qrcode.QRCode(
        version=3,  # mínimo: deja espacio al logo en códigos cortos
        error_correction=qrcode.constants.ERROR_CORRECT_H,
        box_size=10,
        border=3,
    )
    qr.add_data(data)
    qr.make(fit=True)
    # Módulos enteros (sin reescalar) para que los bordes queden nítidos
    qr.box_size = max(2, round(size / (qr.modules_count + 2 * qr.border)))
    img = qr.make_image(fill_color=_rgb(fg), back_color=_rgb(bg))
    img = (img.get_image() if hasattr(img, "get_image") else img).convert("RGBA")

    if os.path.exists(LOGO_PATH):
        w = img.size[0]
        logo_size = int(w * LOGO_RATIO)
        pad = max(4, logo_size // 10)
        logo = Image.open(LOGO_PATH).convert("RGBA").resize((logo_size, logo_size), Image.LANCZOS)
        box = logo_size + pad * 2
        backdrop = Image.new("RGBA", (box, box), _rgb(bg) + (255,))
        backdrop.paste(logo, (pad, pad), logo)
        img.paste(backdrop, ((w - box) // 2, (img.size[1] - box) // 2))

    img = img.convert("RGB")
    buf = BytesIO()
    img.save(buf, format="PNG", optimize=True)
    return buf.getvalue()


@router.get("", include_in_schema=False)
def get_qr(
    data: str = Query(..., min_length=1, max_length=512),
    size: int = Query(130, ge=64, le=600),
    fg: str = Query("000000"),
    bg: str = Query("ffffff"),
):
    if not HEX.match(fg) or not HEX.match(bg):
        raise HTTPException(400, "Color inválido (use hex de 6 dígitos)")
    try:
        png = render_qr(data, size, fg.lower(), bg.lower())
    except ImportError:
        ext = "https://api.qrserver.com/v1/create-qr-code/?" + urlencode(
            {"size": f"{size}x{size}", "data": data, "color": fg, "bgcolor": bg, "margin": 4}
        )
        return RedirectResponse(ext, status_code=307)
    return Response(png, media_type="image/png", headers={"Cache-Control": "public, max-age=86400"})
