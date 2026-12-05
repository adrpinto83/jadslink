import hmac
import hashlib
import secrets
import base64
from pathlib import Path
from config import get_settings

settings = get_settings()

# Ícono oficial de JADSLink que va al centro del QR (fuente: docs/brand/)
QR_LOGO_PATH = Path(__file__).resolve().parent.parent / "static" / "brand" / "jadslink-icon.png"
# Fracción del ancho del QR que ocupa el logo. Con corrección de errores H
# (30%), un logo de ~22% sigue dejando el código legible.
QR_LOGO_RATIO = 0.22


def generate_ticket_code(secret: str) -> str:
    """Generate 8-character alphanumeric code using HMAC"""
    random_bytes = secrets.token_bytes(16)
    mac = hmac.new(secret.encode(), random_bytes, hashlib.sha256).digest()
    code = base64.b32encode(mac[:5]).decode().upper()
    return code[:8]


def _paste_logo(img):
    """Paste the JADSLink icon centered on the QR. Returns the QR unchanged
    if the logo file is missing or cannot be read."""
    from PIL import Image

    if not QR_LOGO_PATH.exists():
        return img

    qr_img = img.convert("RGBA")
    width = qr_img.size[0]
    logo_size = int(width * QR_LOGO_RATIO)
    pad = max(4, logo_size // 10)

    logo = Image.open(QR_LOGO_PATH).convert("RGBA")
    logo = logo.resize((logo_size, logo_size), Image.LANCZOS)

    # Fondo blanco alrededor del logo para separarlo de los módulos del QR
    box = logo_size + pad * 2
    backdrop = Image.new("RGBA", (box, box), (255, 255, 255, 255))
    backdrop.paste(logo, (pad, pad), logo)

    pos = ((width - box) // 2, (qr_img.size[1] - box) // 2)
    qr_img.paste(backdrop, pos)
    return qr_img.convert("RGB")


def generate_qr_base64(data: str) -> str | None:
    """Generate QR code (with the JADSLink logo) as PNG base64 string"""
    try:
        import qrcode
        from io import BytesIO

        qr = qrcode.QRCode(
            version=3,  # mínimo: deja espacio al logo en códigos cortos
            error_correction=qrcode.constants.ERROR_CORRECT_H,
            box_size=10,
            border=4,
        )
        qr.add_data(data)
        qr.make(fit=True)

        img = qr.make_image(fill_color="black", back_color="white")
        try:
            img = _paste_logo(img.get_image() if hasattr(img, "get_image") else img)
        except Exception as e:
            print(f"QR logo error (using plain QR): {e}")

        buffer = BytesIO()
        img.save(buffer, format="PNG")
        buffer.seek(0)

        qr_base64 = base64.b64encode(buffer.getvalue()).decode()
        return f"data:image/png;base64,{qr_base64}"
    except Exception as e:
        print(f"QR generation error: {e}")
        return None
