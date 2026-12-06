# -*- coding: utf-8 -*-
"""Arma el modelo completo del catálogo (objetos, recetas, estaciones) a partir de los datos_*.py y lo valida."""
import os, math
import datos_base as B
import datos_objetos as O
import datos_objetos2 as O2

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

# Lo que hoy se puede conseguir jugando (para saber qué recetas ya se pueden activar).
OBTENIBLE_AHORA = {"palo", "tronco", "piedra", "hierro", "plata", "cobre", "estano", "oro", "carbon", "azufre", "fibra"}
# Objetos que el juego ya sabe usar hoy.
IMPLEMENTADOS = {"palo", "tronco", "piedra", "hierro", "plata", "cobre", "estano", "oro", "carbon", "azufre", "moneda",
                 "ganzua", "barril_polvora", "hacha_piedra", "hacha_mano", "pico_piedra", "martillo_construccion", "fibra", "cuerda"}
# Ícono (assets/icons/<nombre>.png). Solo se usa si el archivo existe.
ICONOS = {"tronco": "log", "palo": "stick", "piedra": "stone", "hierro": "ore_iron", "plata": "ore_silver", "cobre": "ore_copper",
          "estano": "ore_tin", "oro": "ore_gold", "carbon": "ore_coal", "azufre": "ore_sulfur", "moneda": "coin", "ganzua": "lockpick",
          "hacha_piedra": "axe", "hacha_mano": "axe", "hacha_hierro": "axe", "hacha_acero": "axe", "pico_piedra": "pickaxe",
          "pico_hierro": "pickaxe", "pico_acero": "pickaxe", "martillo_construccion": "hammer", "llave_casa": "key"}
# Colores del círculo de respaldo cuando falta el ícono (los que ya existían conservan el suyo).
COLORES = {"palo": (0.62, 0.48, 0.24), "tronco": (0.44, 0.30, 0.17), "piedra": (0.52, 0.51, 0.50), "hierro": (0.40, 0.27, 0.24),
           "plata": (0.62, 0.66, 0.72), "cobre": (0.55, 0.36, 0.22), "estano": (0.50, 0.52, 0.50), "oro": (0.72, 0.58, 0.20),
           "carbon": (0.14, 0.14, 0.15), "moneda": (0.85, 0.72, 0.25), "ganzua": (0.55, 0.55, 0.58), "azufre": (0.72, 0.68, 0.22),
           "llave_casa": (0.80, 0.68, 0.30)}
COLOR_CATEGORIA = {"herramienta": (0.60, 0.62, 0.66), "arma_cc": (0.70, 0.72, 0.76), "arma_dist": (0.55, 0.40, 0.25), "municion": (0.60, 0.50, 0.35),
                   "armadura": (0.50, 0.52, 0.56), "escudo": (0.55, 0.42, 0.28), "ropa": (0.55, 0.45, 0.40), "maquina": (0.50, 0.38, 0.25),
                   "vehiculo": (0.50, 0.38, 0.25), "mobiliario": (0.55, 0.40, 0.28), "supervivencia": (0.60, 0.55, 0.40), "comida": (0.75, 0.55, 0.30),
                   "agricultura": (0.70, 0.65, 0.30), "moneda": (0.85, 0.72, 0.25), "pieza": (0.55, 0.57, 0.60), "procesado": (0.65, 0.55, 0.40),
                   "recolección": (0.50, 0.55, 0.35), "caza": (0.60, 0.40, 0.35), "ganadería": (0.85, 0.82, 0.75)}
# Descripciones que ya tenía el juego (se conservan tal cual).
DESCRIPCIONES = {
    "palo": "Se saca de arbustos y árboles finos. Sirve para las piezas de paja.",
    "tronco": "Madera de los árboles. Sirve para mejorar piezas a madera y para fogatas y cofres.",
    "piedra": "Sale de las rocas. Sirve para mejorar piezas a piedra y para fogatas.",
    "hierro": "Mineral de la Nieve y, en poca cantidad, de la Corona. Sirve para mejorar piezas a metal.",
    "plata": "Mineral de la Nieve. Un metal valioso.", "cobre": "Mineral del Pinar.", "estano": "Mineral del Pantano.",
    "oro": "Mineral de las Baldías. Muy valioso.", "carbon": "Mineral de las Baldías.", "azufre": "Mineral de las Baldías.",
}

# Etapas del documento (el orden de implementación) en las que se activa cada receta se decide en activa_receta()


def construir():
    items = {}
    # materiales
    for mid, (nombre, tipo, etapa, origen, peso, valor, stack, legacy) in B.MATERIALES.items():
        items[mid] = dict(id=mid, nombre=nombre, cat="material", subtipo=tipo, etapa=etapa, origen=origen, peso=peso, valor_fijo=valor,
                          stack=stack, dur=0, stats={}, desc=origen_desc(nombre, tipo, origen), plano="", tool="", slot="", legacy=legacy,
                          mats=None, est="", seg=0, prof="", cant=1)
    for mid, (cant, mats, est, seg, prof, plano) in B.RECETAS_MAT.items():
        it = items[mid]
        it.update(mats=mats, est=est, seg=seg, prof=prof, cant=cant, plano=plano)
    # objetos
    for oid, o in O.OBJ.items():
        items[oid] = dict(id=oid, nombre=o["nombre"], cat=o["cat"], subtipo=o["cat"], etapa=o["etapa"], origen="", peso=o["peso"], valor_fijo=None,
                          stack=o["stack"], dur=o["dur"], stats=o["stats"], desc=o["desc"], plano=o["plano"], tool=o["tool"], slot=o["slot"],
                          legacy=[], mats=o["mats"], est=o["est"], seg=o["seg"], prof=o["prof"], cant=o["cant"])
    # valores fijos para los que no se fabrican
    items["moneda"]["valor_fijo"] = 1
    for it in items.values():
        if it["mats"] is None or it["mats"] == {}:
            if it["valor_fijo"] is None:
                it["valor_fijo"] = 1
    for k, d in DESCRIPCIONES.items():
        items[k]["desc"] = d
    validar(items)
    calcular_valores(items)
    return items


def origen_desc(nombre, tipo, origen):
    return {"recolección": "Se recolecta: %s." % origen.lower(), "caza": "Se obtiene de la caza: %s." % origen.lower(),
            "agricultura": "Se cultiva: %s." % origen.lower(), "ganadería": "Se obtiene de la ganadería: %s." % origen.lower()}.get(tipo, "Se fabrica: %s." % origen.lower())


def validar(items):
    errores = []
    for it in items.values():
        for m in (it["mats"] or {}):
            if m not in items:
                errores.append("%s usa un material que no existe: %s" % (it["id"], m))
        if it["est"] not in B.ESTACIONES:
            errores.append("%s usa una estación que no existe: %s" % (it["id"], it["est"]))
        if it["prof"] not in B.PROFESIONES:
            errores.append("%s tiene una profesión que no existe: %s" % (it["id"], it["prof"]))
    for eid, (_, _, _, costo, cerca) in B.ESTACIONES.items():
        for m in costo:
            if m not in items:
                errores.append("la estación %s usa un material que no existe: %s" % (eid, m))
        for c in cerca:
            if c not in B.ESTACIONES:
                errores.append("la estación %s pide cerca una estación que no existe: %s" % (eid, c))
    # ciclos
    estado = {}
    def visita(i, ruta):
        if estado.get(i) == 2:
            return
        if estado.get(i) == 1:
            errores.append("ciclo de recetas: " + " > ".join(ruta + [i]))
            return
        estado[i] = 1
        for m in (items[i]["mats"] or {}):
            visita(m, ruta + [i])
        estado[i] = 2
    for i in items:
        visita(i, [])
    if errores:
        raise SystemExit("ERRORES EN EL CATÁLOGO:\n  " + "\n  ".join(errores))


def calcular_valores(items):
    """Valor base = (suma del valor de los materiales + tiempo de trabajo) * 1,2 / cantidad producida."""
    cache = {}
    def val(i):
        if i in cache:
            return cache[i]
        it = items[i]
        if not it["mats"]:
            v = float(it["valor_fijo"] if it["valor_fijo"] is not None else 1)
        else:
            base = sum(n * val(m) for m, n in it["mats"].items()) + it["seg"] * 0.05
            v = base * 1.2 / max(it["cant"], 1)
        cache[i] = v
        return v
    for i, it in items.items():
        it["valor"] = max(1, int(math.ceil(val(i))))


def recetas(items):
    """Una receta por cada objeto que se fabrica."""
    out = {}
    for i, it in items.items():
        if not it["mats"]:
            continue
        out[i] = dict(id="r_" + i, result=i, cant=it["cant"], mats=it["mats"], est=it["est"], seg=it["seg"], etapa=it["etapa"],
                      prof=it["prof"], plano=it["plano"], activa=activa_receta(items, it))
    return out


def activa_receta(items, it):
    """Por ahora se pueden fabricar a mano las recetas sin plano cuyos materiales ya se consiguen en el juego."""
    return it["est"] == "" and not it["plano"] and all(m in OBTENIBLE_AHORA or (m in items and receta_activa_recursiva(items, m)) for m in it["mats"])


def receta_activa_recursiva(items, m):
    it = items[m]
    return bool(it["mats"]) and it["est"] == "" and not it["plano"] and all(x in OBTENIBLE_AHORA or receta_activa_recursiva(items, x) for x in it["mats"])


def usado_en(items):
    d = {i: [] for i in items}
    for i, it in items.items():
        for m in (it["mats"] or {}):
            d[m].append(i)
    return d


def ruta_desde_cero(items, objetivo):
    """Todo lo que hace falta (materias primas y estaciones) para llegar a un objeto: devuelve (primas, estaciones, pasos)."""
    primas, ests, pasos = {}, set(), []
    visto = set()
    def rec(i, cantidad):
        it = items[i]
        if not it["mats"]:
            primas[i] = primas.get(i, 0) + cantidad
            return
        veces = math.ceil(cantidad / it["cant"])
        if it["est"]:
            ests.add(it["est"])
        for m, n in it["mats"].items():
            rec(m, n * veces)
        if i not in visto:
            visto.add(i)
            pasos.append(i)
    rec(objetivo, 1)
    return primas, ests, pasos
