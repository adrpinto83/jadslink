# JADSlink — Routers homologados para nodos de campo

**Versión**: 1.0 | **Fecha**: Diciembre 2026
**Alcance**: Modelos de router aprobados para un nodo JADSlink administrado desde la plataforma central (heartbeat, sync de tickets, portal captive, firewall y QoS).

---

## 1. Qué exige el agente al hardware

Estos requisitos salen del código del agente (`agent/`, `openwrt-package/Makefile`):

| Requisito | Motivo en el código | Mínimo |
|-----------|---------------------|--------|
| **OpenWrt 23.05+ oficial** (o firmware GL.iNet 4.x basado en OpenWrt) | Paquete `.ipk`, UCI (`/etc/config/jadslink`), init.d, `logread` | Soporte upstream del modelo |
| **Python 3** + `python3-requests` + `python3-sqlite3` + `schedule` + `python-dotenv` | `agent.py`, `sync.py`, `cache.py` (SQLite offline) | ~35–45 MB de flash libre |
| **RAM** | Agente < 25 MB + Python + conntrack de decenas de clientes | **≥ 512 MB** |
| **Flash** | Python, paquetes, cache SQLite y logs | **≥ 128 MB** (ideal ≥ 256 MB) |
| **iptables** con match `mac` y `state` (sobre fw4: `iptables-nft` + `kmod-nft-compat`) | `firewall.py`: cadenas `JADSLINK_FORWARD` y `JADSLINK_PREROUTING` | — |
| **tc + kmod-ifb + kmod-sched-htb** | `TrafficControl`: límite de ancho de banda por MAC | — |
| **CPU** | Las colas HTB e IFB corren en software (no se aceleran por hardware) | ARM A53 dual-core ≥ 1.3 GHz |
| **WAN por WiFi cliente (Repeater/WISP)** o Ethernet | El Starlink Mini **no tiene puerto Ethernet**. El enlace normal es por su WiFi | Radio dual-band |

> ❌ **No compatibles con el agente Python**: routers con ≤ 128 MB de RAM o ≤ 16 MB de flash (TP-Link básicos, Teltonika RUT9xx, GL-MT300N). MikroTik solo funciona en modo externo con `mikrotik.py` y necesita un host Linux aparte. No forma parte de esta homologación.

---

## 2. Modelos recomendados

### 2.1 Nodo fijo 110 V — playas, eventos, zonas rurales

**GL.iNet GL-MT6000 (Flint 2)**

| Especificación | Valor |
|----------------|-------|
| SoC | MediaTek MT7986A, 4× Cortex-A53 @ 2.0 GHz |
| RAM / Flash | **1 GB DDR4 / 8 GB eMMC** |
| WiFi | WiFi 6 AX6000 (2.4 + 5 GHz), 4×4 MU-MIMO |
| Puertos | 2× 2.5 GbE + 4× 1 GbE, USB 3.0 |
| Alimentación | Adaptador **100–240 V AC → 12 V / 4 A DC** (funciona directo en 110 V/60 Hz) |
| OpenWrt | Soporte **oficial upstream** desde 23.05 |
| Capacidad estimada | 80–150 clientes concurrentes con QoS por MAC |

**Por qué**: tiene RAM y CPU de sobra para HTB/IFB con muchos clientes. Los 8 GB de eMMC alcanzan para meses de cache y logs offline. Además, como se alimenta con 12 V DC, también puede ir en un vehículo grande si se necesita.

**Alternativa económica 110 V**: GL-MT3000 (abajo) con su cargador USB-C de 110 V. Sirve para sitios con ≤ 40 clientes.

---

### 2.2 Nodo vehicular 12 V / 24 V — buses interurbanos

**GL.iNet GL-MT3000 (Beryl AX)**: es el modelo que ya usa el proyecto (CLAUDE.md §2.1).

| Especificación | Valor |
|----------------|-------|
| SoC | MediaTek MT7981B, 2× Cortex-A53 @ 1.3 GHz |
| RAM / Flash | **512 MB DDR4 / 256 MB NAND** |
| WiFi | WiFi 6 AX3000 |
| Puertos | 1× 2.5 GbE WAN, 1× 1 GbE LAN, USB 3.0 |
| Alimentación | **USB-C 5 V / 3 A** (~10 W máx.) |
| OpenWrt | Soporte **oficial upstream** desde 23.05 |
| Tamaño / peso | 129 × 77 × 37 mm, ~200 g. Sin ventilador interno ruidoso, apto para vehículo |
| Capacidad estimada | 30–50 clientes concurrentes |

**Alimentación en el vehículo** (no se conecta directo a 12 V, requiere conversor):

```
Batería 12 V (o 24 V en buses)
   │
   ├── Fusible 10 A en línea
   │
   ├── Conversor DC-DC entrada ancha 8–36 V → USB-C PD (≥ 65 W, dos salidas)
   │       ├── Salida 1: 5 V / 3 A  → GL-MT3000
   │       └── Salida 2: PD 100 W   → Starlink Mini (o directo por su entrada 12–48 V DC)
   │
   └── Encendido por señal de ignición (ACC), con retardo de apagado de 2–5 min
```

Puntos críticos para vehículos:
- **Los buses interurbanos suelen tener sistema de 24 V.** Use un conversor de **entrada 8–36 V** para cubrir 12 V y 24 V. No use un adaptador de encendedor de 12 V.
- El conversor debe tener **protección contra picos de arranque** (load dump), inversión de polaridad y cortocircuito. Se recomienda grado automotriz e IP65.
- El Starlink Mini acepta **12–48 V DC** directo, así que puede ir a la batería con su propio fusible.
- Ventilación: no instale el equipo detrás del parabrisas ni bajo sol directo. Ambos equipos se apagan por temperatura.

**Alternativa vehicular con 12 V nativo**: **GL.iNet GL-X3000 (Spitz AX)**. Usa el mismo SoC MT7981 con 512 MB de RAM, pero tiene entrada DC de barril de 12 V y **módem 5G/4G con GNSS**. Sirve como respaldo celular cuando Starlink pierde cielo (túneles, terminales) y como fuente GPS para la ubicación del bus. Es más caro. Su soporte en OpenWrt es por firmware GL.iNet 4.x, no upstream.

---

## 3. Resumen de la decisión

| Escenario | Modelo | Energía | Clientes |
|-----------|--------|---------|----------|
| Fijo 110 V, alta capacidad | **GL-MT6000 Flint 2** | 110 V → 12 V/4 A (adaptador incluido) | 80–150 |
| Fijo 110 V, económico | GL-MT3000 Beryl AX | 110 V → USB-C 5 V/3 A | ≤ 40 |
| **Vehículo 12/24 V** | **GL-MT3000 Beryl AX** + DC-DC 8–36 V → USB-C PD | Batería vía conversor | 30–50 |
| Vehículo con respaldo 5G + GPS | GL-X3000 Spitz AX | 12 V DC nativo (24 V con conversor) | 30–50 |

Los dos modelos principales usan **el mismo SoC familiar (MediaTek Filogic), la misma arquitectura `aarch64_cortex-a53` y el mismo `.ipk`**. Basta un solo build del paquete `jadslink-agent` para toda la flota.

---

## 4. Topología con Starlink Mini

```
[Starlink Mini] ──WiFi── (WAN: modo Repeater/WISP) [GL-MT3000 / MT6000] ──WiFi "JADSlink"── Clientes
                                                        │
                                                        ├─ jadslink-agent (Python)
                                                        ├─ Portal captive :8080
                                                        └─ HTTPS → API JADSlink (heartbeat/sync)
```

- La interfaz WAN será la interfaz cliente WiFi (p. ej. `phy0-sta0` o `apcli0`). `NetworkDetector.get_wan_interface()` la detecta por la ruta por defecto, así que no hace falta fijarla a mano.
- Use canales distintos para el uplink Starlink (p. ej. 5 GHz) y el SSID de clientes (2.4 GHz y 5 GHz en otro canal) para no perder rendimiento.
- Opcional: si en el futuro se agrega un adaptador Ethernet al Starlink, conéctelo al puerto WAN 2.5 GbE. El agente no necesita cambios.

---

## 5. Puntos del proyecto a ajustar antes de producción

Revisé el código y estos puntos afectan la compatibilidad "100%":

1. **Puerto del portal**: `openwrt-package/files/etc/config/jadslink` usa `portal_port '80'`, y `config.py` también usa 80 por defecto. En OpenWrt, **uhttpd (LuCI) ya ocupa el puerto 80**. Use `8080` (el valor por defecto de `FirewallClient`) o mueva LuCI a otro puerto.
2. **Dependencias faltantes**:
   - `agent/agent.py` importa `dotenv`, pero `agent/requirements.txt` no lo incluye.
   - El `DEPENDS` del Makefile no incluye `python3-sqlite3` (lo usa `cache.py`), `iptables-nft` ni `kmod-nft-compat` (necesarios en OpenWrt 22.03+ con fw4).
   - `python3-schedule` no existe en los feeds oficiales de OpenWrt. Debe instalarse con `pip` o empaquetarse junto al agente.
3. **iptables vs nftables**: `firewall.py` usa iptables, pero `openwrt-scripts/jadslink-firewall-v2.sh` usa nftables nativo. En 23.05+ conviene unificar en nftables (tabla `inet jadslink`), porque la capa de compatibilidad agrega RAM y CPU.
4. **Métricas Starlink**: el heartbeat envía `signal_quality: None`. El Starlink expone estado (SNR, obstrucción, latencia) por gRPC en `192.168.100.1:9200`. Esto permitiría llenar ese campo y, en buses, obtener la ubicación para `Node.latitude/longitude`.
5. **GPS en buses**: hoy el agente no reporta ubicación. Las opciones son la ubicación del Starlink (gRPC, requiere habilitar acceso local en la app) o el GNSS del GL-X3000.

---

## 6. Checklist de homologación de un equipo nuevo

```bash
# En el router, por SSH
cat /etc/openwrt_release                 # ≥ 23.05
free -m                                  # ≥ 512 MB total
df -h /overlay                           # ≥ 60 MB libres tras instalar
opkg update && opkg install python3-light python3-sqlite3 python3-requests \
  python3-pip tc-full kmod-ifb kmod-sched-htb iptables-nft kmod-nft-compat
pip3 install schedule python-dotenv
cd /path/agent && python3 validate-setup.py
/etc/init.d/jadslink start && logread -f | grep jadslink
```

El equipo queda homologado cuando:
- [ ] El nodo aparece **online** en el Dashboard en menos de 60 s.
- [ ] Un ticket se activa desde el portal y el cliente navega.
- [ ] El límite de ancho de banda del plan se aplica (prueba de velocidad).
- [ ] Al vencer el ticket, el cliente queda bloqueado.
- [ ] Al cortar la WAN, los tickets en cache siguen activándose y se sincronizan al volver.
- [ ] (Vehículo) Soporta 10 ciclos de arranque del motor sin corromper la flash.
