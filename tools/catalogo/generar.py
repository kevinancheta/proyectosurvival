# -*- coding: utf-8 -*-
"""Genera el catálogo de crafteo completo:
     python tools/catalogo/generar.py
Lee tools/catalogo/datos_*.py y escribe:
  - data/items, data/recipes, data/stations, data/tech  (Resources de Godot)
  - docs/DISEÑO_SISTEMA_DE_CRAFTEO.md                    (documento de diseño)
Si cambiás un número o una receta, cambialo en datos_*.py y volvé a correr este script."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import modelo as M
import emitir_tres as E
import doc


def main():
    items = M.construir()
    rec = M.recetas(items)
    n_i, n_r = E.emitir(items, rec)
    texto = doc.generar(items, rec)
    os.makedirs(os.path.join(M.RAIZ, "docs"), exist_ok=True)
    ruta = os.path.join(M.RAIZ, "docs", "DISEÑO_SISTEMA_DE_CRAFTEO.md")
    with open(ruta, "w", encoding="utf-8", newline="\n") as f:
        f.write(texto)
    print("objetos: %d  recetas: %d  (activas: %d)  documento: %d líneas" % (n_i, n_r, sum(1 for r in rec.values() if r["activa"]), texto.count("\n")))


if __name__ == "__main__":
    main()
