# -*- coding: utf-8 -*-
"""Escribe los Resources de Godot (data/items, data/recipes, data/stations, data/tech) a partir del modelo."""
import os, shutil
import datos_base as B
import modelo as M


def lit(v):
    """Valor de Python -> literal del formato .tres de Godot."""
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, int):
        return str(v)
    if isinstance(v, float):
        return repr(round(v, 4))
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'
    if isinstance(v, dict):
        return "{" + ", ".join("%s: %s" % (lit(str(k)), lit(x)) for k, x in v.items()) + "}"
    if isinstance(v, (list, tuple)):
        return "[" + ", ".join(lit(x) for x in v) + "]"
    raise TypeError(v)


def color_lit(i, it):
    c = M.COLORES.get(i) or M.COLOR_CATEGORIA.get(it["subtipo"]) or M.COLOR_CATEGORIA.get(it["cat"]) or (0.65, 0.65, 0.65)
    return "Color(%s, %s, %s, 1)" % tuple(repr(round(x, 3)) for x in c)


def sn(s):
    return '&"%s"' % s


def psa(lst):
    return "PackedStringArray(%s)" % ", ".join(lit(x) for x in lst) if lst else "PackedStringArray()"


def escribir(path, script, props):
    cuerpo = ['[gd_resource type="Resource" load_steps=2 format=3]', "",
              '[ext_resource type="Script" path="res://scripts/crafting/%s" id="1_s"]' % script, "", "[resource]", 'script = ExtResource("1_s")']
    for k, v in props:
        cuerpo.append("%s = %s" % (k, v))
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(cuerpo) + "\n")


def limpiar(d):
    if os.path.isdir(d):
        for f in os.listdir(d):
            if f.endswith(".tres"):
                os.remove(os.path.join(d, f))
    os.makedirs(d, exist_ok=True)


def emitir(items, recetas):
    data = os.path.join(M.RAIZ, "data")
    iconos_dir = os.path.join(M.RAIZ, "assets", "icons")
    for sub in ("items", "recipes", "stations", "tech"):
        limpiar(os.path.join(data, sub))
    n_i = n_r = 0
    for i, it in items.items():
        icono = M.ICONOS.get(i, "")
        if icono and not os.path.exists(os.path.join(iconos_dir, icono + ".png")):
            icono = ""
        props = [("id", sn(i)), ("display_name", lit(it["nombre"])), ("description", lit(it["desc"])),
                 ("category", lit(it["cat"])), ("tier", lit(it["etapa"])), ("stack", lit(it["stack"])),
                 ("weight", lit(float(it["peso"]))), ("value", lit(it["valor"])), ("durability", lit(it["dur"])),
                 ("repairable", lit(it["dur"] > 0)), ("icon", lit(icono)), ("color", color_lit(i, it)), ("model", lit("")), ("tool_id", lit(it["tool"])),
                 ("slot", lit(it["slot"])), ("stats", lit(it["stats"])), ("legacy_names", psa(it["legacy"])),
                 ("blueprint", lit(it["plano"])), ("implemented", lit(i in M.IMPLEMENTADOS))]
        escribir(os.path.join(data, "items", i + ".tres"), "item_data.gd", props)
        n_i += 1
    for i, r in recetas.items():
        props = [("id", sn(r["id"])), ("result", sn(r["result"])), ("result_count", lit(r["cant"])), ("materials", lit(r["mats"])),
                 ("station", sn(r["est"])), ("time", lit(float(r["seg"]))), ("tier", lit(r["etapa"])), ("profession", lit(r["prof"])),
                 ("skill_min", lit(0)), ("unlock", lit("plano" if r["plano"] else "auto")), ("blueprint", lit(r["plano"])),
                 ("enabled", lit(r["activa"]))]
        escribir(os.path.join(data, "recipes", r["id"] + ".tres"), "recipe_data.gd", props)
        n_r += 1
    for sid, (nombre, etapa, desc, costo, cerca) in B.ESTACIONES.items():
        if sid == "":
            continue
        props = [("id", sn(sid)), ("display_name", lit(nombre)), ("description", lit(desc)), ("tier", lit(etapa)),
                 ("build_cost", lit(costo)), ("requires_near", psa(cerca)), ("enabled", lit(False))]
        escribir(os.path.join(data, "stations", sid + ".tres"), "station_data.gd", props)
    for n, (nombre, desc) in B.ETAPAS.items():
        escribir(os.path.join(data, "tech", "etapa_%d.tres" % n), "tech_stage.gd", [("stage", lit(n)), ("display_name", lit(nombre)), ("description", lit(desc))])
    return n_i, n_r
