#!/usr/bin/env python3
"""Aplica a scripts/main.gd los cambios para usar la interfaz nueva (hud.gd).

Uso (desde la carpeta del proyecto, donde está project.godot):
    python3 aplicar_cambios_main.py

Hace una copia en scripts/main.gd.bak y no toca nada si algún texto esperado no aparece.
Es opcional: los mismos cambios se pueden hacer a mano (están en LEEME.txt).
"""
import re
import shutil
import sys

PATH = "scripts/main.gd"
src = open(PATH, encoding="utf-8").read().replace("\r\n", "\n")

def once(text, label):
    n = src.count(text)
    if n != 1:
        sys.exit(f"No se aplicó nada: '{label}' aparece {n} veces (se esperaba 1). Hacé los cambios a mano (LEEME.txt).")

# 1) preload del HUD
pre_old = 'const WaterBuilderScript := preload("res://scripts/water_builder.gd")\n'
once(pre_old, "preload de water_builder")
src = src.replace(pre_old, pre_old + 'const HudScript := preload("res://scripts/hud.gd")\n')

# 2) en _ready, crear el HUD nuevo en lugar del viejo
call_old = "\t_build_hud()\n"
once(call_old, "llamada a _build_hud()")
src = src.replace(call_old, '\tvar hud = HudScript.new()\n\thud.name = "Hud"\n\tadd_child(hud)\n\thud.setup(_player, _day_night)\n')

# 3) _process: el reloj ahora lo actualiza el HUD
proc_old = ('func _process(_delta: float) -> void:\n'
            '\t_clock_label.text = "Día %d  ·  %s" % [_day_night.day, _day_night.get_clock_text()]\n\n\n')
once(proc_old, "función _process")
src = src.replace(proc_old, "")

# 4) borrar el HUD viejo (de _build_hud hasta el final), solo si lo que sigue son las funciones conocidas
marker = "func _build_hud() -> void:"
once(marker, "func _build_hud")
head, tail = src.split(marker)
funcs = set(re.findall(r"^func (\w+)", marker + tail, flags=re.M))
known = {"_build_hud", "_refresh_hotbar", "_on_target_changed", "_on_collected",
         "_show_message", "_refresh_inventory", "_make_label"}
if not funcs <= known:
    sys.exit("No se aplicó nada: después de _build_hud hay funciones que no reconozco: "
             + ", ".join(sorted(funcs - known)))
src = head.rstrip() + "\n"

# 5) variables del HUD viejo que ya no se usan
for name in ["_clock_label", "_inv_label", "_target_label", "_build_label", "_msg_box", "_slot_styles"]:
    src = re.sub(r"^var %s\b.*\n" % name, "", src, flags=re.M)

shutil.copyfile(PATH, PATH + ".bak")
open(PATH, "w", encoding="utf-8", newline="\n").write(src)
print("Listo. Copia de seguridad en scripts/main.gd.bak")
