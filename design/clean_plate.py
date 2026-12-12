"""Genera 'placas limpias' de los mockups de menú: borra el texto pintado y deja el arte.

Uso: python clean_plate.py <menu1|menu2b> <salida.png> [debug.png]
Las zonas se dan en coordenadas de la imagen mostrada (ancho 2575/2576) y se escalan.
"""
import sys
import cv2
import numpy as np

SPECS = {}

# ---------- Menú principal (design/menu 1.webp, mostrado a 2575 px de ancho) ----------
SPECS["menu1"] = {
    "src": "E:/Repositorios/aca-no-entran/design/menu 1.webp",
    "disp_w": 2575.0,
    "rects": [
        # hoja izquierda
        (420, 452, 618, 518),     # ¡El equipo!
        (805, 245, 1112, 380),    # ¡PROHIBIDO ENTRAR!
        (228, 598, 1132, 664),    # MAPA DE LA CASA
        (268, 668, 1008, 728),    # Acto 1 (texto, deja estrella y resaltador)
        (1000, 660, 1168, 740),   # sello ¡LISTO!
        (268, 732, 880, 790),     # Acto 2
        (880, 725, 960, 800, "full"),  # candadito
        (268, 798, 868, 858),     # Acto 3
        (268, 866, 868, 928),     # Acto 4
        (268, 934, 868, 996),     # Acto 5
        (268, 1002, 892, 1062),   # Acto 6
        (232, 1120, 585, 1168),   # RED LOCAL (LAN ENet)
        (248, 1192, 436, 1244),   # IP
        (478, 1186, 730, 1240),   # CREAR SALA LAN
        (770, 1182, 982, 1234),   # UNIRSE A LAN
        (236, 1258, 455, 1298),   # LAN: Sin conexión
        # hoja derecha
        (1402, 140, 2300, 284, "rows", (1396, 1470)),   # título (con subrayado)
        (1478, 282, 2218, 328),   # EL PLAN DEFENSIVO...
        (1482, 328, 2242, 370),   # Defendé la casa...
        ("px", 1608, 452, 2228, 574, "texture", (1800, 424, 2060, 454)),   # ¡JUGAR ACTO 1! (px originales)
        (1558, 612, 2052, 678),   # Cuaderno de Máximo [N]
        (1495, 736, 2128, 800),   # Dificultad
        (1518, 812, 2095, 862),   # Chorros | Prep | EXP
        (1508, 886, 1802, 948),   # Modo
        (1922, 892, 2108, 948),   # Idioma
        (1655, 1002, 2008, 1060), # Tutorial
        (2008, 1004, 2112, 1058, "full"),  # tilde
        # pestañas
        (2355, 330, 2505, 385),   # JUGAR
        (2322, 460, 2538, 515),   # CUADERNO
        (2318, 594, 2538, 652),   # DIFICULTAD
        (2365, 724, 2500, 780),   # MODO
        (2355, 860, 2505, 915),   # IDIOMA
    ],
}

# ---------- Cuaderno de progresión (design/menu2b.jpeg, mostrado a 2576 px) ----------
ICONS_2B = {
    # nombre: rect en coords mostradas (2576 px)
    "maximo_attr_1": (782, 438, 935, 528),
    "maximo_attr_2": (1418, 438, 1572, 528),
    "maximo_attr_3": (2102, 428, 2218, 528),
    "maximo_a1": (1062, 786, 1198, 872),
    "maximo_a2": (1078, 982, 1194, 1074),
    "maximo_a3": (1082, 1182, 1194, 1272),
    "maximo_b1": (2082, 782, 2204, 872),
    "maximo_b2": (2088, 978, 2208, 1074),
    "maximo_b3": (2092, 1182, 2208, 1272),
}

SPECS["menu2b"] = {
    "src": "E:/Repositorios/aca-no-entran/design/menu2b.jpeg",
    "disp_w": 2576.0,
    "rects": [
        (326, 128, 1690, 202),     # título
        (1688, 118, 1790, 205, "full"),  # carita del título
        (1890, 136, 2232, 190),    # Cerrar Cuaderno [N]
        (500, 222, 720, 288),      # pestaña Máximo (carita + texto)
        (1115, 222, 1392, 288),    # pestaña Constantino
        (1798, 222, 1982, 288),    # pestaña Tiimo
        (898, 306, 1668, 358),     # Disponibles | Gastados | EXP
        (326, 370, 860, 420),      # Atributos Base
        (346, 440, 795, 488), (346, 488, 795, 530),        # atributo 1
        (985, 440, 1415, 488), (985, 488, 1415, 530),      # atributo 2
        (1622, 440, 2108, 488), (1622, 488, 2108, 530),    # atributo 3
        (575, 546, 705, 594), (770, 550, 920, 590),        # botón/pips 1
        (1215, 546, 1345, 594), (1410, 550, 1560, 590),    # botón/pips 2
        (1853, 546, 1980, 594), (2046, 550, 2200, 590),    # botón/pips 3
        (326, 642, 1070, 692),     # Ramas Especializadas
        (342, 712, 770, 764),      # Rama A
        (1376, 712, 1795, 764),    # Rama B
        # Rama A
        (366, 786, 1060, 832), (366, 832, 1076, 870), (655, 886, 905, 934), (1128, 886, 1178, 934),
        (366, 986, 1076, 1032), (366, 1032, 1076, 1070), (655, 1084, 905, 1134), (1128, 1086, 1178, 1134),
        (366, 1186, 1080, 1232), (366, 1232, 1080, 1270), (655, 1284, 905, 1328), (1128, 1286, 1178, 1328),
        # Rama B
        (1381, 786, 2080, 832), (1381, 832, 2082, 870), (1670, 886, 1920, 934), (2143, 886, 2193, 934),
        (1381, 986, 2085, 1032), (1381, 1032, 2085, 1070), (1670, 1084, 1920, 1134), (2143, 1086, 2193, 1134),
        (1381, 1186, 2088, 1232), (1381, 1232, 2090, 1270), (1670, 1284, 1920, 1328), (2143, 1286, 2193, 1328),
    ] + [tuple(list(r) + ["full"]) for r in ICONS_2B.values()],
}


def ink_mask(img: np.ndarray, rect, thr: float) -> np.ndarray:
    x0, y0, x1, y1 = rect
    pad = 40
    h, w = img.shape[:2]
    px0, py0, px1, py1 = max(0, x0 - pad), max(0, y0 - pad), min(w, x1 + pad), min(h, y1 + pad)
    region = img[py0:py1, px0:px1]
    lab = cv2.cvtColor(region, cv2.COLOR_BGR2LAB).astype(np.float32)
    # Fondo local: mediana grande (el texto es fino, el papel/cartulina domina).
    bg = np.stack([cv2.medianBlur(region[:, :, c], 45) for c in range(3)], axis=2)
    bg_lab = cv2.cvtColor(bg, cv2.COLOR_BGR2LAB).astype(np.float32)
    dist = np.linalg.norm(lab - bg_lab, axis=2)
    m = (dist > thr).astype(np.uint8) * 255
    full = np.zeros((h, w), np.uint8)
    sub = np.zeros_like(m)
    sub[y0 - py0:y1 - py0, x0 - px0:x1 - px0] = m[y0 - py0:y1 - py0, x0 - px0:x1 - px0]
    full[py0:py1, px0:px1] = sub
    return full


def main() -> None:
    key, out = sys.argv[1], sys.argv[2]
    dbg = sys.argv[3] if len(sys.argv) > 3 else ""
    spec = SPECS[key]
    img = cv2.imread(spec["src"], cv2.IMREAD_COLOR)
    if img is None:
        from PIL import Image
        img = cv2.cvtColor(np.array(Image.open(spec["src"]).convert("RGB")), cv2.COLOR_RGB2BGR)
    s = img.shape[1] / spec["disp_w"]
    mask = np.zeros(img.shape[:2], np.uint8)
    rects = []
    full_mask = np.zeros(img.shape[:2], np.uint8)
    row_fills = []
    tex_fills = []
    for r in spec["rects"]:
        if r[0] == "px":
            tex_fills.append((tuple(r[1:5]), r[6]))
            rects.append(tuple(r[1:5]))
            continue
        rr = tuple(int(round(v * s)) for v in r[:4])
        rects.append(rr)
        mode = r[4] if len(r) > 4 and isinstance(r[4], str) else "ink"
        if mode == "ink":
            thr = r[4] if len(r) > 4 else 34.0
            mask |= ink_mask(img, rr, thr)
        elif mode == "full":
            x0, y0, x1, y1 = rr
            full_mask[y0:y1, x0:x1] = 255
        elif mode == "rows":
            dx0, dx1 = (int(round(v * s)) for v in r[5])
            row_fills.append((rr, dx0, dx1))
    work = img.copy()
    # Renglones: copia papel limpio de las mismas filas (las líneas son horizontales).
    for (x0, y0, x1, y1), dx0, dx1 in row_fills:
        donor = img[y0:y1, dx0:dx1]
        reps = (x1 - x0) // donor.shape[1] + 2
        tiled = np.concatenate([donor if i % 2 == 0 else donor[:, ::-1] for i in range(reps)], axis=1)
        work[y0:y1, x0:x1] = tiled[:, :x1 - x0]
    seam = np.zeros(img.shape[:2], np.uint8)
    for (x0, y0, x1, y1), (dx0, dy0, dx1, dy1) in tex_fills:
        donor = img[dy0:dy1, dx0:dx1]
        rows = []
        i = 0
        while sum(r.shape[0] for r in rows) < (y1 - y0):
            rows.append(donor if i % 2 == 0 else donor[::-1])
            i += 1
        col = np.concatenate(rows, axis=0)[: y1 - y0]
        cols = []
        i = 0
        while sum(c.shape[1] for c in cols) < (x1 - x0):
            cols.append(col if i % 2 == 0 else col[:, ::-1])
            i += 1
        work[y0:y1, x0:x1] = np.concatenate(cols, axis=1)[:, : x1 - x0]
        cv2.rectangle(seam, (x0, y0), (x1, y1), 255, 6)
    mask = cv2.dilate(mask, np.ones((5, 5), np.uint8), iterations=2)
    clean = cv2.inpaint(work, mask | seam, 7, cv2.INPAINT_TELEA)
    if full_mask.any():
        clean = cv2.inpaint(clean, full_mask, 9, cv2.INPAINT_TELEA)
    cv2.imwrite(out, clean)
    if key == "menu2b" and len(sys.argv) > 4:
        icon_dir = sys.argv[4]
        for name, r in ICONS_2B.items():
            x0, y0, x1, y1 = (int(round(v * s)) for v in r)
            cv2.imwrite(f"{icon_dir}/{name}.png", img[y0:y1, x0:x1])
    if dbg:
        d = clean.copy()
        for (x0, y0, x1, y1) in rects:
            cv2.rectangle(d, (x0, y0), (x1, y1), (0, 0, 255), 2)
        cv2.imwrite(dbg, d)


if __name__ == "__main__":
    main()
