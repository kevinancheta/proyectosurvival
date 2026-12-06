# -*- coding: utf-8 -*-
"""Arma el documento DISEÑO SISTEMA DE CRAFTEO (Markdown) con las tablas generadas desde el catálogo."""
import math
import datos_base as B
import datos_estado as S
import modelo as M
from datos_objetos2 import CONSTRUCCION

ESTRELLAS = {1: "1 · Primitiva", 2: "2 · Madera", 3: "3 · Hierro", 4: "4 · Acero", 5: "5 · Feudal"}


def nom(items, i):
    return items[i]["nombre"]


def mats_txt(items, mats):
    if not mats:
        return "—"
    return ", ".join("%d %s" % (n, nom(items, m)) for m, n in mats.items())


def est_txt(e):
    return B.ESTACIONES[e][0] if e in B.ESTACIONES else e


def tabla(cabeceras, filas):
    out = ["| " + " | ".join(cabeceras) + " |", "|" + "|".join("---" for _ in cabeceras) + "|"]
    for f in filas:
        out.append("| " + " | ".join(str(x) for x in f) + " |")
    return "\n".join(out) + "\n"


def num(x):
    if isinstance(x, float):
        return ("%g" % x)
    return str(x)


def st(it, k, d="—"):
    return num(it["stats"][k]) if k in it["stats"] else d


def fila_base(items, it):
    """Columnas comunes: nombre, etapa, materiales, estación, tiempo."""
    prod = "" if it["cant"] == 1 else " (×%d)" % it["cant"]
    plano = (" 📜" if it["plano"] else "")
    return [it["nombre"] + prod + plano, it["etapa"], mats_txt(items, it["mats"]), est_txt(it["est"]), "%d s" % it["seg"]]


def lista(items, cats, ids=None, excluir=()):
    out = []
    for i, it in items.items():
        if i in excluir:
            continue
        if ids is not None and i not in ids:
            continue
        if cats and it["cat"] not in cats:
            continue
        out.append(it)
    return sorted(out, key=lambda x: (x["etapa"], x["nombre"]))


def generar(items, rec):
    from doc2 import secciones_catalogo
    usado = M.usado_en(items)
    n_obj = sum(1 for i in items.values() if i["cat"] != "material" or i["subtipo"] in ("procesado", "pieza"))
    cifras = dict(items=len(items), recetas=len(rec), est=len(B.ESTACIONES) - 1, activas=sum(1 for r in rec.values() if r["activa"]),
                  planos=len({it["plano"] for it in items.values() if it["plano"]}), prof=len(B.PROFESIONES) - 1)
    p = []
    A = p.append

    A("# DISEÑO SISTEMA DE CRAFTEO\n")
    A("> **Survival medieval · mundo de reinos.** Documento de diseño del sistema de crafteo, fabricación, inventario y economía de objetos.\n"
      "> Se genera con `python tools/catalogo/generar.py` a partir de los datos de `tools/catalogo/datos_*.py`: **ese es el único lugar donde se cambian los números**. "
      "El mismo comando escribe los Resources de Godot (`data/`), así el documento y el juego nunca se contradicen.\n")
    A("**Cómo leer este documento:** la sección 1 resume el sistema; la 2 analiza lo que ya existe en el proyecto; la 3 y la 4 fijan la arquitectura y los datos; de la 5 a la 11 está el catálogo y las reglas; "
      "la 12 describe las acciones de la mochila (tirar, dividir, equipar) y la 13 el plan por etapas con su registro de avance.\n")
    A("## Índice\n")
    for n, t in enumerate(["Resumen y principios", "Análisis del proyecto actual", "Arquitectura técnica para Godot", "Modelo de datos",
                           "Progresión tecnológica", "Estaciones de trabajo", "Materiales y recursos", "Catálogo de objetos (categorías A a K)",
                           "Recetas por estación", "Dependencias entre objetos", "Calidad y personalización", "Economía y profesiones",
                           "Mochila: tirar, dividir, mover y equipar", "Plan de implementación por etapas y registro de avance",
                           "Decisiones abiertas y cambios"], 1):
        A("%d. %s" % (n, t))
    A("")

    # ------------------------------------------------------------------ 1
    A("## 1. Resumen y principios\n")
    A("El jugador empieza sin nada y progresa recolectando, fabricando, construyendo, comerciando y desarrollando tecnología, desde un hacha de piedra hasta castillos, ejércitos y máquinas de asedio. "
      "Este documento define **qué se puede fabricar, con qué, dónde, en cuánto tiempo y en qué orden se desbloquea**, y cómo se guarda cada objeto en la mochila.\n")
    A(tabla(["Cifras del catálogo", ""], [
        ["Objetos y materiales", cifras["items"]], ["Recetas", cifras["recetas"]], ["Estaciones de trabajo", cifras["est"]],
        ["Planos distintos", cifras["planos"]], ["Profesiones", cifras["prof"]], ["Etapas tecnológicas", 5],
        ["Recetas activas hoy en el juego", cifras["activas"]]]))
    A("### Principios de diseño\n")
    for t in [
        "**Profundidad con utilidad real.** Cada objeto existe porque resuelve algo: talar, minar, pelear, abrigar, transportar, construir o comerciar. No hay objetos de relleno.",
        "**Todo es dato.** Un objeto, una receta o una estación es un archivo `.tres` (Resource de Godot). Agregar uno nuevo no requiere tocar código.",
        "**Una sola fuente de verdad.** Los números viven en `tools/catalogo/datos_*.py`; el documento y los Resources se generan de ahí.",
        "**No se duplica lo que ya existe.** El sistema reutiliza la mochila, el HUD, el jugador, la construcción, las puertas y las recetas de mejora que ya están en el proyecto (sección 2).",
        "**Progresión por etapas y por conocimiento.** Las etapas no son un reloj: se avanzan con hitos (sección 5). Además hay planos, maestros artesanos y estaciones que se desbloquean aparte.",
        "**Preparado para servidor.** Toda acción (mover, dividir, tirar, equipar, fabricar) pasa por funciones únicas que luego pueden volverse pedidos al servidor, igual que el sistema de casas.",
        "**Equilibrio ajustable.** Los valores son orientativos: se cambian en un solo lugar y se regeneran.",
    ]:
        A("- " + t)
    A("")

    # ------------------------------------------------------------------ 2
    A("## 2. Análisis del proyecto actual\n")
    A("Revisión del repositorio antes de diseñar, como pide el requisito de no duplicar sistemas. Motor: **Godot 4.2+** con el renderizador de compatibilidad; las pruebas corren sin pantalla (`godot --headless -s res://tests/...`).\n")
    A(tabla(["Sistema actual", "Archivo(s)", "Qué hace hoy", "Qué se hace con él"], [
        ["Mochila", "`scripts/inventory.gd`", "Un diccionario nombre→cantidad (`add`, `remove`, `get_count`, señal `changed`). **No tiene casilleros reales**: no se puede dividir un stack, ni tirar uno, ni equipar un objeto concreto.", "Se reescribe con casilleros reales (objeto, cantidad, calidad, durabilidad) **conservando la API vieja**, así nada de lo existente se rompe."],
        ["Datos de objetos", "`scripts/item_db.gd`", "Tabla constante con ícono, tamaño de stack, color y descripción de unos 15 objetos, y la lista de herramientas.", "Pasa a ser una **fachada** que lee del nuevo registro de Resources. Las funciones `info()`, `icon()`, etc. siguen existiendo."],
        ["Interfaz de mochila", "`scripts/hud.gd`", "Dibuja casilleros derivados del diccionario, barra de 3 herramientas, mensajes y puntería. Sin acciones con el mouse.", "Se amplía: arrastrar, menú contextual, barra rápida de 6 casilleros y panel de crafteo."],
        ["Jugador y herramientas", "`scripts/player.gd`, `scripts/tool_factory.gd`", "Herramientas fijas (hacha, pico, martillo, barril de pólvora, ganzúa) elegidas con 1–5; el golpe llama a `take_hit(posición, herramienta)`.", "La herramienta activa pasa a salir del **objeto equipado** (`tool_id`). Se mantienen los modelos en mano y el protocolo `get_prompt/interact/take_hit`."],
        ["Recolección", "`scripts/harvestable.gd`, `scripts/pickup.gd`", "Árboles, rocas y vetas sueltan objetos (`Tronco`, `Palo`, `Piedra`, minerales). Los objetos sueltos del suelo son cuerpos físicos que se recogen con E.", "Se reutiliza `pickup.gd` para **tirar objetos** de la mochila. Se agrega Fibra vegetal a los arbustos."],
        ["Construcción", "`scripts/builder.gd`, `scripts/build_catalog.gd`, `scripts/piece.gd`", "Piezas (piso, pared, puerta, techo, empalizada, fogata, cofre) con niveles paja→madera→piedra→metal; costos en `Palo`, `Tronco`, `Piedra`, `Hierro`; mejora y reparación.", "Las **estaciones de trabajo** se construyen como piezas nuevas de este catálogo. Los costos y las mejoras actuales no cambian."],
        ["Casas y puertas", "`scripts/door.gd`, `scripts/property_manager.gd`, `scripts/rent_sign.gd`, `scripts/explosive.gd`", "Alquiler con llave, candado, ganzúa, hacha y barril de pólvora. Usan `Moneda`, `Ganzúa`, `Barril de pólvora` y `Llave de la casa N`.", "Esos objetos se registran en el catálogo (`moneda`, `ganzua`, `barril_polvora`) y `llave_casa` queda como objeto especial. Todo sigue funcionando."],
        ["Reinos y tributo", "`scripts/kingdoms.gd`", "Sistema de reinos con rey y tributo sobre lo recolectado.", "No se toca. La economía de este documento (sección 12) se apoya en él para los impuestos de mercado."],
        ["Íconos y modelos", "`assets/icons/*.png`, `assets/objects/*.glb`", "Íconos PNG de 128 px con contorno oscuro y modelos de objetos sueltos.", "Cada objeto del catálogo declara el nombre de su ícono; si falta el archivo, se dibuja un círculo de color (ya existe ese respaldo)."],
        ["Pruebas", "`tests/*.gd`", "Ocho pruebas sin pantalla (mundo, recolección, construcción, estructuras, puertas, explosivos, reinos, agua).", "Cada etapa nueva suma sus pruebas y **todas las viejas deben seguir pasando**."],
    ]))
    A("**Lo que falta y este diseño agrega:** casilleros reales con acciones, objetos como datos, recetas y estaciones, durabilidad, calidad, progresión por planos y economía de objetos.\n")
    A("**Reglas para no duplicar:**\n")
    for t in ["No se crea otra mochila ni otro sistema de interfaz: se amplía `inventory.gd` y `hud.gd`.",
              "No se crea otro sistema de construcción: las estaciones son piezas de `build_catalog.gd`.",
              "No se crea otro sistema de objetos sueltos: se usa `pickup.gd`.",
              "Los nombres viejos de objetos (`Tronco`, `Piedra`, `Hierro`...) siguen funcionando: el registro los traduce a identificadores nuevos (`tronco`, `piedra`, `hierro`).",
              "Las herramientas hoy infinitas (hacha, pico, martillo) pasan a ser objetos reales **sin cambiar cómo se juega**: el jugador arranca con las tres de piedra."]:
        A("- " + t)
    A("")

    # ------------------------------------------------------------------ 3
    A("## 3. Arquitectura técnica para Godot\n")
    A("Separación pedida por el requisito: datos, recetas, estaciones, inventario, interfaz, progresión, durabilidad, equipamiento, modelos e íconos. Sin `class_name` globales (el proyecto usa `preload`), para que funcione igual en cualquier versión de Godot 4.\n")
    A("```\nres://\n├─ data/\n│  ├─ items/       un .tres por objeto (ItemData)\n│  ├─ recipes/     un .tres por receta (RecipeData)\n│  ├─ stations/    un .tres por estación (StationData)\n│  └─ tech/        un .tres por etapa tecnológica (TechStage)\n"
      "├─ scripts/crafting/\n│  ├─ item_data.gd, recipe_data.gd, station_data.gd, tech_stage.gd   (los Resources)\n│  ├─ items.gd              registro: carga data/, busca por id o nombre viejo, valida\n│  ├─ crafting_service.gd   motor de fabricación (verifica, descuenta, entrega)\n│  └─ crafting_panel.gd     panel de crafteo de la interfaz\n"
      "├─ scripts/inventory.gd     mochila con casilleros reales (API vieja conservada)\n├─ scripts/item_db.gd       fachada sobre el registro (compatibilidad)\n├─ scripts/hud.gd           interfaz: mochila, barra rápida, panel de crafteo\n"
      "├─ assets/icons/            íconos PNG\n└─ tools/catalogo/          fuente única de datos y generador (Python)\n```\n")
    A("### Capas y responsabilidades\n")
    A(tabla(["Capa", "Responsabilidad", "No debe hacer"], [
        ["Datos (`data/*.tres`)", "Describir objetos, recetas, estaciones y etapas.", "Contener lógica."],
        ["Registro `Items`", "Cargar los datos una vez, buscar por id o por nombre viejo, resolver alias, validar referencias.", "Conocer la interfaz o el jugador."],
        ["Mochila `Inventory`", "Guardar casilleros y aplicar operaciones: agregar, quitar, mover, dividir, tirar, equipar. Emitir `changed`.", "Dibujar ni crear objetos en el mundo (avisa con una señal)."],
        ["Servicio de crafteo", "Dado un jugador, una receta y una estación: decir si se puede, descontar materiales, entregar el resultado con su calidad.", "Dibujar la interfaz."],
        ["Interfaz (`hud.gd`, panel)", "Mostrar y capturar entradas; llamar a la mochila y al servicio.", "Cambiar datos directamente."],
        ["Jugador", "Leer el objeto equipado para saber qué herramienta/arma está activa, y gastarle durabilidad.", "Saber de recetas."],
    ]))
    A("**Flujo de una fabricación:** `Interfaz` → `CraftingService.puede(receta)` → `CraftingService.empezar(receta)` (barra de progreso) → al terminar `Inventory.quitar(materiales)` + `Inventory.agregar(resultado, calidad)`. Si no hay lugar, el resultado se tira al suelo junto al jugador.\n")
    A("**Compatibilidad hacia atrás:** `Inventory.add(\"Tronco\", 3)` sigue funcionando; el registro traduce `\"Tronco\"` a `tronco`. Los objetos dinámicos como `Llave de la casa 3` (uno por casa) no están en el catálogo: se guardan con su nombre como identificador y `ItemDB` les da una ficha propia.\n")
    A("**Servidor:** las operaciones de mochila y de fabricación son funciones con parámetros simples (ids, índices, cantidades), pensadas para convertirse en RPC con autoridad del servidor. La interfaz nunca modifica la mochila por su cuenta.\n")
    A("**Herramienta de datos:** `python tools/catalogo/generar.py` valida el catálogo (todo material existe, toda estación existe, no hay ciclos de recetas) y reescribe los `.tres`. Los `.tres` también se pueden editar a mano en el editor de Godot; si se regeneran se pierden esas ediciones, por eso los números se cambian en los `datos_*.py`.\n")

    # ------------------------------------------------------------------ 4
    A("## 4. Modelo de datos\n")
    A("### ItemData (`data/items/<id>.tres`)\n")
    A(tabla(["Campo", "Tipo", "Para qué sirve"], [
        ["`id`", "StringName", "Identificador único, sin tildes (`hacha_piedra`)."], ["`display_name`", "String", "Nombre que ve el jugador."],
        ["`description`", "String", "Texto de ayuda."], ["`category`", "String", "herramienta, arma_cc, arma_dist, municion, armadura, escudo, ropa, material, comida, supervivencia, vehiculo, mobiliario, agricultura, maquina, pieza, moneda."],
        ["`tier`", "int", "Etapa tecnológica (1 a 5)."], ["`stack`", "int", "Cuántos caben en un casillero (1 = no se apila)."],
        ["`weight`", "float", "Kilos por unidad."], ["`value`", "int", "Valor base en monedas (se calcula de la receta)."],
        ["`durability`", "int", "Usos antes de romperse (0 = no se gasta)."], ["`repairable`", "bool", "Si se puede reparar."],
        ["`icon`", "String", "Nombre del PNG en `assets/icons`."], ["`model`", "String", "Modelo 3D (vacío = genérico)."],
        ["`tool_id`", "String", "Acción que habilita al equiparlo (`axe`, `pickaxe`, `hammer`, `powder`, `lockpick`, `melee`, `ranged`...)."],
        ["`slot`", "String", "Dónde se equipa: mano, cabeza, torso, piernas, pies, manos, hombros, espalda, cintura, escudo."],
        ["`stats`", "Dictionary", "Estadísticas propias del tipo (daño, alcance, protección, abrigo, capacidad...)."],
        ["`legacy_names`", "PackedStringArray", "Nombres que usaba el juego antes."], ["`blueprint`", "String", "Plano necesario para fabricarlo."],
        ["`implemented`", "bool", "Si el juego ya sabe usarlo."]]))
    A("### RecipeData (`data/recipes/r_<id>.tres`)\n")
    A(tabla(["Campo", "Tipo", "Para qué sirve"], [
        ["`id`, `result`, `result_count`", "StringName / int", "Qué se obtiene y cuántos."], ["`materials`", "Dictionary", "id de objeto → cantidad."],
        ["`station`", "StringName", "Estación requerida (vacío = a mano)."], ["`time`", "float", "Segundos de fabricación."],
        ["`tier`", "int", "Etapa tecnológica."], ["`profession`, `skill_min`", "String / int", "Profesión que gana experiencia y nivel mínimo."],
        ["`unlock`, `blueprint`", "String", "`auto` o `plano` y el nombre del plano."], ["`enabled`", "bool", "Si la receta ya está activa en el juego."]]))
    A("### StationData (`data/stations/<id>.tres`) y TechStage (`data/tech/etapa_N.tres`)\n")
    A("La estación guarda `display_name`, `description`, `tier`, `build_cost` (para construirla), `requires_near` (otras estaciones que deben estar cerca; el yunque pide la fragua) y `enabled`. La etapa guarda su número, nombre y descripción.\n")
    A("### Casillero de la mochila (en memoria y en el guardado futuro)\n")
    A("```\n{ \"id\": \"hacha_hierro\", \"count\": 1, \"quality\": 2, \"durability\": 187 }\n```\n"
      "`quality` va de 0 (rudimentaria) a 4 (excepcional); `durability` vale -1 si el objeto no se gasta. Dos casilleros solo se fusionan si tienen el mismo `id`, la misma calidad y el mismo desgaste.\n")

    # ------------------------------------------------------------------ 5
    A("## 5. Progresión tecnológica\n")
    A(tabla(["Etapa", "Nombre", "Qué se desbloquea", "Hito para entrar"], [
        [1, B.ETAPAS[1][0], B.ETAPAS[1][1], "Se empieza aquí."],
        [2, B.ETAPAS[2][0], B.ETAPAS[2][1], "Construir una mesa de trabajo y fabricar tablas."],
        [3, B.ETAPAS[3][0], B.ETAPAS[3][1], "Fundir el primer lingote de cobre en un horno de arcilla y construir un horno de fundición."],
        [4, B.ETAPAS[4][0], B.ETAPAS[4][1], "Producir el primer lingote de acero en un horno de acero (requiere el plano)."],
        [5, B.ETAPAS[5][0], B.ETAPAS[5][1], "Fundar o conquistar un castillo y tener un taller de máquinas."]]))
    A("**Cómo se desbloquea una receta.** Una receta se puede usar cuando se cumplen **todas** estas condiciones:\n")
    for t in ["El jugador alcanzó la etapa de la receta (por hitos) **o** la aprendió por otro medio.",
              "Si la receta tiene plano (📜 en las tablas), el jugador **aprendió ese plano**.",
              "Tiene cerca la estación requerida (y su acompañante, como la fragua para el yunque).",
              "Su nivel en la profesión alcanza el mínimo de la receta, si lo tiene.",
              "Tiene los materiales en la mochila."]:
        A("- " + t)
    A("\n**Planos y conocimiento.** Los planos son objetos especiales que se aprenden: se hallan en ruinas, fortalezas y campamentos de bandidos, los venden maestros artesanos NPC por monedas, o los enseña otro jugador de la profesión. Una vez aprendidos no se pierden. Planos del catálogo:\n")
    planos = {}
    for it in items.values():
        if it["plano"]:
            planos.setdefault(it["plano"], []).append(it["nombre"])
    A(tabla(["Plano", "Permite fabricar"], [[k, ", ".join(sorted(v))] for k, v in sorted(planos.items())]))

    # ------------------------------------------------------------------ 6
    A("## 6. Estaciones de trabajo\n")
    A("Las estaciones se construyen como piezas con el martillo, igual que la fogata y el cofre actuales. Algunas necesitan otra estación **cerca** (el yunque no funciona sin la fragua). La fabricación solo se ofrece estando a pocos metros de la estación.\n")
    filas = []
    for sid, (n, e, d, costo, cerca) in B.ESTACIONES.items():
        if sid == "":
            continue
        recs = sum(1 for r in rec.values() if r["est"] == sid)
        filas.append([n, e, d, mats_txt(items, costo), ", ".join(B.ESTACIONES[c][0] for c in cerca) or "—", recs])
    A(tabla(["Estación", "Etapa", "Para qué sirve", "Costo de construcción", "Requiere cerca", "Recetas"], filas))
    A("*Sin estación («a mano»):* %d recetas, fabricables desde la mochila.\n" % sum(1 for r in rec.values() if r["est"] == ""))
    # grafo de estaciones
    A("### Cadena de estaciones\n")
    A("Cada flecha significa «hace falta esa estación para fabricar un material que se necesita para construir la siguiente».\n")
    A("```mermaid\ngraph LR")
    aristas = set()
    for sid, (n, e, d, costo, cerca) in B.ESTACIONES.items():
        if sid == "":
            continue
        for m in costo:
            origen = items[m]["est"]
            if origen:
                aristas.add((origen, sid))
        for c in cerca:
            aristas.add((c, sid))
    for a, b in sorted(aristas):
        A("  %s[\"%s\"] --> %s[\"%s\"]" % (a, B.ESTACIONES[a][0], b, B.ESTACIONES[b][0]))
    A("```\n")

    # ------------------------------------------------------------------ 7
    A("## 7. Materiales y recursos\n")
    A("**Materias primas** (se recolectan, cazan o cultivan) y **materiales procesados** (se fabrican). Los marcados con ✅ ya existen en el juego.\n")
    filas = []
    for it in sorted([i for i in items.values() if i["cat"] == "material" and not i["mats"] and i["subtipo"] in ("recolección", "caza", "agricultura", "ganadería")], key=lambda x: (x["etapa"], x["nombre"])):
        filas.append([it["nombre"] + (" ✅" if it["id"] in M.IMPLEMENTADOS else ""), it["etapa"], it["subtipo"], it["origen"], num(it["peso"]), it["valor"], it["stack"]])
    A("### Materias primas\n")
    A(tabla(["Material", "Etapa", "Tipo", "De dónde sale", "Peso", "Valor", "Apila"], filas))
    A("### Materiales procesados y piezas\n")
    filas = []
    for it in sorted([i for i in items.values() if i["cat"] == "material" and i["mats"] and i["subtipo"] in ("procesado", "pieza")], key=lambda x: (x["etapa"], x["nombre"])):
        filas.append(fila_base(items, it) + [num(it["peso"]), it["valor"], ", ".join(items[u]["nombre"] for u in usado[it["id"]][:3]) + ("…" if len(usado[it["id"]]) > 3 else "")])
    A(tabla(["Material", "Etapa", "Materiales", "Estación", "Tiempo", "Peso", "Valor", "Se usa en"], filas))

    return "\n".join(p) + "\n" + secciones_catalogo(items, rec, usado)
