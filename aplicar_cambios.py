#!/usr/bin/env python3
"""Aplica los cambios para que las rocas del mundo y los trozos sueltos muestren las vetas de mineral.

Uso (desde la carpeta del proyecto, donde está project.godot):
    python3 aplicar_cambios.py

Toca scripts/main.gd y scripts/pickup.gd. Guarda copias .bak y no cambia nada si algún texto esperado
no aparece exactamente una vez. Es opcional: los mismos cambios están a mano en LEEME.txt.
"""
import shutil
import sys


def leer(path):
    return open(path, encoding="utf-8").read().replace("\r\n", "\n")


def una_vez(src, texto, etiqueta, path):
    n = src.count(texto)
    if n != 1:
        sys.exit(f"No se aplicó nada: en {path}, '{etiqueta}' aparece {n} veces (se esperaba 1). Hacé los cambios a mano (LEEME.txt).")


# ------------------------------------------------------------------ main.gd
MAIN = "scripts/main.gd"
main = leer(MAIN)

pre = 'const HudScript := preload("res://scripts/hud.gd")\n'
una_vez(main, pre, "preload del HUD", MAIN)
main = main.replace(pre, pre + 'const RockMaterialScript := preload("res://scripts/rock_material.gd")\n')

col_old = "\t\trock_color.append(KingdomsScript.ore_color(ore) * g if ore != \"\" else Color(0.48 * g, 0.47 * g, 0.46 * g))\n"
una_vez(main, col_old, "color de cada roca", MAIN)
main = main.replace(col_old, "\t\trock_color.append(RockMaterialScript.instance_color(ore, g))   # alfa 1 = roca con veta de ese mineral\n")

mat_old = ("\tvar rock_mat := StandardMaterial3D.new()\n"
           "\trock_mat.vertex_color_use_as_albedo = true\n"
           "\trock_mat.vertex_color_is_srgb = true\n"
           "\trock_mat.roughness = 1.0\n")
una_vez(main, mat_old, "material de las rocas", MAIN)
main = main.replace(mat_old, "\tvar rock_mat := RockMaterialScript.make()   # shader con vetas de mineral (ver rock_material.gd)\n")

# ---------------------------------------------------------------- pickup.gd
PICK = "scripts/pickup.gd"
pick = leer(PICK)

kpre = 'const KingdomsScript := preload("res://scripts/kingdoms.gd")\n'
una_vez(pick, kpre, "preload de kingdoms", PICK)
pick = pick.replace(kpre, kpre + 'const RockMaterialScript := preload("res://scripts/rock_material.gd")\n')

mo_old = "\tmi.material_override = mat\n"
una_vez(pick, mo_old, "material del objeto suelto", PICK)
pick = pick.replace(mo_old, mo_old +
                    "\tif RockMaterialScript.has_veins(item):\n"
                    "\t\tmi.material_override = RockMaterialScript.make_for_ore(item, 4.5)   # 4.5 = 1 / radio de la esfera (0.22)\n")

for path, texto in ((MAIN, main), (PICK, pick)):
    shutil.copyfile(path, path + ".bak")
    open(path, "w", encoding="utf-8", newline="\n").write(texto)
print("Listo. Copias de seguridad: scripts/main.gd.bak y scripts/pickup.gd.bak")
