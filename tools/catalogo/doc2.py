# -*- coding: utf-8 -*-
"""Secciones 8 a 15 del documento de diseño."""
import math
import datos_base as B
import datos_estado as S
import modelo as M
from datos_objetos2 import CONSTRUCCION
from doc import tabla, fila_base, lista, mats_txt, est_txt, num, st, nom

MUNICION_FLECHAS = {"flecha_madera", "flecha_hierro", "flecha_incendiaria", "virote"}
MUNICION_ASEDIO = {"roca_pesada", "proyectil_incendiario", "barril_polvora", "virote_grande", "proyectil_cadena"}
PIEZAS_TRANSPORTE = {"asiento", "arnes", "riendas", "enganche", "cajon_carga", "rueda", "eje"}


def cat_tabla(items, objs, extra_cab, extra_fn):
    cab = ["Objeto", "Etapa", "Materiales", "Estación", "Tiempo"] + extra_cab + ["Valor"]
    filas = [fila_base(items, it) + extra_fn(it) + [it["valor"]] for it in objs]
    return tabla(cab, filas)


def secciones_catalogo(items, rec, usado):
    p = []
    A = p.append
    A("## 8. Catálogo de objetos (categorías A a K)\n")
    A("📜 = necesita plano. «(×n)» = cantidad que produce cada fabricación. Peso en kg, durabilidad en usos, tiempo en segundos. Los valores son orientativos y se ajustan en `tools/catalogo/datos_*.py`.\n")

    A("### A. Herramientas de recolección\n")
    A("Estadísticas: **Vel** = velocidad de trabajo (1,0 = base), **Daño** = daño contra seres vivos, **Efic** = eficiencia (más recurso por golpe). Cada herramienta se gasta con el uso (**Dur**).\n")
    A(cat_tabla(items, lista(items, ["herramienta"]), ["Dur", "Peso", "Vel", "Daño", "Efic"],
                lambda it: [it["dur"], num(it["peso"]), st(it, "vel"), st(it, "dano"), st(it, "efi")]))

    A("### B. Armas\n")
    A("**Cuerpo a cuerpo.** **Daño**, **Vel** (golpes por segundo), **Alc** (alcance en metros), **Manos**.\n")
    A(cat_tabla(items, lista(items, ["arma_cc"]), ["Dur", "Peso", "Daño", "Vel", "Alc", "Manos"],
                lambda it: [it["dur"], num(it["peso"]), st(it, "dano"), st(it, "vel"), st(it, "alc"), st(it, "manos")]))
    A("**A distancia y munición.**\n")
    A(cat_tabla(items, lista(items, ["arma_dist"]), ["Dur", "Peso", "Daño", "Alcance (m)", "Disp/s", "Munición"],
                lambda it: [it["dur"], num(it["peso"]), st(it, "dano"), st(it, "alc"), st(it, "vel"), st(it, "muni")]))
    A(cat_tabla(items, lista(items, None, ids=MUNICION_FLECHAS), ["Peso", "Daño"], lambda it: [num(it["peso"]), st(it, "dano")]))

    A("### C. Armaduras y escudos\n")
    A("Protección en porcentaje contra daño **cortante**, **contundente** y **perforante**; **Pen** = penalización de movimiento en %. Cada armadura ocupa un lugar del cuerpo (**Lugar**).\n")
    A(cat_tabla(items, lista(items, ["armadura"]), ["Lugar", "Dur", "Peso", "Cort", "Cont", "Perf", "Pen"],
                lambda it: [it["slot"], it["dur"], num(it["peso"]), st(it, "cort"), st(it, "cont"), st(it, "perf"), st(it, "pen")]))
    A("**Escudos.** **Bloq** = porcentaje de daño que detiene.\n")
    A(cat_tabla(items, lista(items, ["escudo"]), ["Dur", "Peso", "Bloq"], lambda it: [it["dur"], num(it["peso"]), st(it, "bloq")]))

    A("### D. Ropa y vestimenta civil\n")
    A("**Abrigo** = frío que soporta; **Estatus** = 1 campesino, 2 comerciante, 3 noble (los NPC y otros jugadores reaccionan a la vestimenta). El **color** se elige al fabricar gastando un tinte.\n")
    A(cat_tabla(items, lista(items, ["ropa"]), ["Lugar", "Peso", "Abrigo", "Estatus"], lambda it: [it["slot"], num(it["peso"]), st(it, "abrigo"), st(it, "estatus")]))
    tintes = [it for it in items.values() if it["id"].startswith("tinte_")]
    A("**Tintes** (cada fabricación rinde 3): " + "; ".join("%s (%s)" % (t["nombre"], mats_txt(items, t["mats"])) for t in sorted(tintes, key=lambda x: x["nombre"])) + ".\n")

    A("### E. Herrería y fabricación de materiales\n")
    A("Lingotes, clavos, bisagras, cadenas, puntas, herraduras, placas, remaches y piezas de armadura y maquinaria. Hornos, fraguas, yunques y mesas de trabajo están en la sección 6.\n")
    herr = [it for it in items.values() if it["cat"] == "material" and it["mats"] and (it["id"].startswith("lingote_") or it["subtipo"] == "pieza")]
    A(tabla(["Pieza", "Etapa", "Materiales", "Estación", "Tiempo", "Peso", "Valor"],
            [fila_base(items, it) + [num(it["peso"]), it["valor"]] for it in sorted(herr, key=lambda x: (x["etapa"], x["nombre"]))]))

    A("### F. Máquinas de guerra y asedio\n")
    A("**Tripul** = jugadores necesarios para montarla y manejarla; **Daño est.** = daño a estructuras por impacto; **Alc** = alcance en metros; **Cad** = segundos entre disparos; **HP** = vida. Todas se fabrican en el taller de máquinas y la mayoría pesan tanto que hacen falta varios jugadores (o carretas) para moverlas.\n")
    A(cat_tabla(items, lista(items, ["maquina"]), ["Tripul", "Daño est.", "Alc", "Cad", "HP", "Peso"],
                lambda it: [st(it, "tripul"), st(it, "dano_est"), st(it, "alc"), st(it, "cad"), st(it, "hp"), num(it["peso"])]))
    A("**Munición de asedio.**\n")
    A(cat_tabla(items, lista(items, None, ids=MUNICION_ASEDIO), ["Peso", "Daño"],
                lambda it: [num(it["peso"]), ", ".join("%s %s" % (k, v) for k, v in it["stats"].items())]))
    A("*El «barril explosivo de época» ya existe en el juego: es el Barril de pólvora (daña mucho las puertas; ver el sistema de casas).*\n")

    A("### G. Transporte y vehículos\n")
    A("**Cap** = carga en kg; **Vel** = metros por segundo; **Tir** = animales que la tiran; **Trip** = tripulantes. Las carretas las tiran caballos (ya hay caballos en el juego).\n")
    A(cat_tabla(items, lista(items, ["vehiculo"]), ["Cap", "Vel", "Tir", "Trip", "Peso"],
                lambda it: [st(it, "cap"), st(it, "vel"), st(it, "tir"), st(it, "trip"), num(it["peso"])]))
    A("**Piezas y accesorios:**\n")
    A(tabla(["Pieza", "Etapa", "Materiales", "Estación", "Tiempo", "Valor"],
            [fila_base(items, it) + [it["valor"]] for it in lista(items, None, ids=PIEZAS_TRANSPORTE)]))

    A("### H. Agricultura y ganadería\n")
    A(cat_tabla(items, lista(items, ["agricultura"]), ["Peso", "Notas"], lambda it: [num(it["peso"]), ", ".join("%s %s" % (k, v) for k, v in it["stats"].items()) or "—"]))
    A("Las azadas, hoces y guadañas están en la categoría A (herramientas). Los cultivos (trigo, lino) y los productos animales (lana, huevos, leche) están en la sección 7.\n")

    A("### I. Cocina, supervivencia y medicina\n")
    A(cat_tabla(items, lista(items, ["supervivencia"]), ["Peso", "Efecto"], lambda it: [num(it["peso"]), ", ".join("%s %s" % (k, v) for k, v in it["stats"].items()) or "—"]))
    A("**Alimentos y conservas.** Hambre = cuánto sacia; «dura» = días antes de pudrirse (las conservas duran semanas).\n")
    A(cat_tabla(items, lista(items, ["comida"]), ["Efecto"], lambda it: [", ".join("%s %s" % (k, v) for k, v in it["stats"].items())]))
    A("La **fogata** (ya construible), la **cocina**, el **horno de pan** y el **secadero** son estaciones (sección 6). Las **cuerdas** están en la sección 7.\n")

    A("### J. Construcción y fortificación\n")
    A("Las piezas no son objetos de la mochila: las coloca el sistema de construcción con el martillo y se **mejoran, reparan, dañan y destruyen** (ya existen esas operaciones). Esta tabla registra qué hay y qué falta.\n")
    A(tabla(["Pieza", "Etapa", "En el juego", "Costo", "Vida base", "Notas"],
            [[n, e, "✅ sí" if ex else "⬜ falta", c, hp, nt] for (_, n, e, ex, c, hp, nt) in CONSTRUCCION]))

    A("### K. Mobiliario y objetos de utilidad\n")
    A(cat_tabla(items, lista(items, ["mobiliario"], excluir={"cajon_carga"}), ["Peso", "Utilidad"],
                lambda it: [num(it["peso"]), ", ".join("%s %s" % (k, v) for k, v in it["stats"].items()) or "decorativo"]))
    A("Las mesas de trabajo y de herrería como **estaciones** están en la sección 6; las de esta tabla son los muebles.\n")

    # ------------------------------------------------------------------ 9
    A("## 9. Recetas por estación\n")
    A("Índice rápido: qué se fabrica en cada lugar. Las cantidades y materiales completos están en las tablas de la sección 8.\n")
    por_est = {}
    for r in rec.values():
        por_est.setdefault(r["est"], []).append(r)
    for est in [""] + [e for e in B.ESTACIONES if e != ""]:
        lst = por_est.get(est, [])
        if not lst:
            continue
        A("**%s** (%d):  " % (est_txt(est), len(lst)))
        A(", ".join("%s%s" % (nom(items, r["result"]), " 📜" if r["plano"] else "") for r in sorted(lst, key=lambda x: (x["etapa"], nom(items, x["result"])))) + "\n")

    # ------------------------------------------------------------------ 10
    A("## 10. Dependencias entre objetos\n")
    A("### Del cero a un objeto: ejemplos\n")
    A("Qué hace falta (materias primas y estaciones) para llegar a objetos importantes, empezando de cero. Es la ruta que guía el diseño de las zonas de recursos del mapa.\n")
    objetivos = ["hacha_piedra", "hacha_hierro", "espada_larga", "hacha_acero", "cota_malla", "armadura_placas", "arco_largo", "carreta_2", "carreta_pesada", "barril_polvora", "catapulta_pequena", "trebuchet"]
    filas = []
    for o in objetivos:
        primas, ests, pasos = M.ruta_desde_cero(items, o)
        filas.append([items[o]["nombre"], ", ".join("%d %s" % (n, nom(items, m)) for m, n in sorted(primas.items(), key=lambda x: -x[1])),
                      ", ".join(B.ESTACIONES[e][0] for e in sorted(ests, key=lambda e: B.ESTACIONES[e][1])) or "ninguna",
                      " → ".join(nom(items, x) for x in pasos)])
    A(tabla(["Objetivo", "Materias primas totales", "Estaciones necesarias", "Pasos de fabricación"], filas))
    A("### Los materiales que más se usan\n")
    rank = sorted(((len(v), k) for k, v in usado.items() if v), reverse=True)[:18]
    A(tabla(["Material", "Se usa en N recetas", "Ejemplos"], [[nom(items, k), n, ", ".join(nom(items, u) for u in usado[k][:4])] for n, k in rank]))
    A("Estos son los cuellos de botella de la economía: quien controle el hierro, la tabla y el cuero controla casi todo lo demás. Por eso las minas y los bosques son territorios disputables y pagan tributo al rey.\n")
    A("### Objetos sin salida\n")
    A("Los materiales que no se usan en ninguna receta se venden a NPC o se consumen (comida, remedios): " +
      ", ".join(sorted(nom(items, k) for k, v in usado.items() if not v and items[k]["cat"] == "material" and not items[k]["mats"])) + ".\n")

    # ------------------------------------------------------------------ 11
    A("## 11. Calidad y personalización\n")
    A("Cinco calidades que escalan las estadísticas del objeto (daño, protección, durabilidad) y su valor:\n")
    A(tabla(["Calidad", "Nivel", "Estadísticas", "Durabilidad", "Valor", "Cómo se ve"], [
        ["Rudimentaria", 0, "×0,80", "×0,70", "×0,60", "Gris apagado, marcas de martillo."], ["Común", 1, "×1,00", "×1,00", "×1,00", "Normal."],
        ["Buena", 2, "×1,10", "×1,20", "×1,40", "Borde pulido."], ["Superior", 3, "×1,25", "×1,45", "×2,00", "Brillo y detalles grabados."],
        ["Excepcional", 4, "×1,50", "×1,80", "×3,50", "Aura tenue; el nombre del artesano grabado."]]))
    A("**Cómo se decide la calidad.** Al terminar una fabricación se calcula un puntaje:\n")
    A("```\npuntaje = nivel_profesión × 0,5  +  bono_estación  +  bono_materiales  +  azar(−10 a +10)\n```\n")
    A(tabla(["Factor", "Valores"], [
        ["Nivel de profesión (0 a 100)", "Cada nivel suma 0,5 puntos (máximo 50)."],
        ["Bono de estación", "Estación de la etapa de la receta: +0; de etapa superior: +5 a +10; estación mejorada (ej. yunque con martillo de acero): +5."],
        ["Bono de materiales", "Materiales de calidad Buena o superior: +3 por material de ese nivel (máximo +15)."],
        ["Azar", "−10 a +10 por fabricación."]]))
    A(tabla(["Puntaje", "Calidad"], [["menos de 15", "Rudimentaria"], ["15 a 34", "Común"], ["35 a 54", "Buena"], ["55 a 74", "Superior"], ["75 o más", "Excepcional"]]))
    A("Un herrero experimentado (nivel 80, estación mejorada, buenos materiales) casi siempre produce calidad Superior o Excepcional; un principiante, Común o Rudimentaria. Los objetos que no se gastan (muebles, ropa de decoración) también tienen calidad.\n")
    A("**Personalización.** Ropa y banderas se pueden **teñir** (se gasta un tinte al fabricar y se elige el color); las armas y armaduras Excepcionales llevan grabado el nombre de quien las hizo; los muebles se colocan y se pueden rotar.\n")

    # ------------------------------------------------------------------ 12
    A("## 12. Economía y profesiones\n")
    A("### Valor de un objeto\n")
    A("```\nvalor = ( suma(valor de los materiales)  +  segundos de fabricación × 0,05 )  ×  1,2  ÷  cantidad que produce\n```\n"
      "Las materias primas tienen un valor fijo (por ejemplo Palo 1, Hierro 4, Plata 12, Oro 25). Todo lo demás se calcula de su receta, así que **cuando se cambia un precio o una receta, el valor de lo que depende de ella se actualiza solo**. La **Moneda** vale 1.\n")
    A("### Compra y venta\n")
    A(tabla(["Operación", "Precio"], [
        ["Un comerciante NPC vende al jugador", "valor × 1,30 × factor de escasez de la región"], ["Un comerciante NPC compra al jugador", "valor × 0,50 × factor de demanda"],
        ["Entre jugadores", "Libre (cartel, cofre de venta)."], ["Calidad", "Multiplica el precio según la tabla de la sección 11."],
        ["Impuesto de mercado", "El rey fija un porcentaje (0 a 90 %) que se descuenta de cada venta dentro de su reino; va al tesoro real, igual que el tributo de recolección."]]))
    A("Los factores de escasez y demanda se calculan por región y suben cuando falta un recurso (por eso viajar y comerciar tiene sentido).\n")
    A("### Ejemplos de valores\n")
    ej = ["hacha_piedra", "hacha_hierro", "hacha_acero", "espada_corta", "espada_larga", "mandoble", "cota_malla", "armadura_placas", "arco_largo", "ballesta",
          "carreta_2", "carreta_pesada", "barril_polvora", "catapulta_pequena", "trebuchet", "ropa_noble", "ganzua", "pan", "botiquin"]
    A(tabla(["Objeto", "Valor (monedas)", "Peso (kg)"], [[nom(items, i), items[i]["valor"], num(items[i]["peso"])] for i in ej]))
    A("### Profesiones\n")
    A("Cada fabricación da experiencia a la profesión de la receta: `experiencia = segundos × etapa`. Con la experiencia se sube de nivel (0 a 100):\n")
    A(tabla(["Profesión", "Qué fabrica", "Recetas"], [[n, d, sum(1 for r in rec.values() if r["prof"] == pid)] for pid, (n, d) in B.PROFESIONES.items() if pid]))
    A(tabla(["Beneficio por nivel", "Efecto"], [
        ["Calidad", "+0,5 puntos de puntaje por nivel (sección 11)."], ["Velocidad", "−0,3 % de tiempo de fabricación por nivel (hasta −30 %)."],
        ["Recetas", "Algunas recetas piden un nivel mínimo (por ejemplo, armadura de placas pide herrero 40)."], ["Enseñanza", "Con nivel 50 se pueden enseñar planos a otros jugadores."]]))
    A("Un jugador puede aprender todas las profesiones, pero la experiencia es de cada una: **especializarse** produce mejores objetos y abre una economía donde los artesanos viven de vender y de recibir encargos. Los NPC artesanos ofrecen servicios (reparar, enseñar planos) por monedas.\n")

    # ------------------------------------------------------------------ 13
    A("## 13. Mochila: tirar, dividir, mover y equipar\n")
    A("**Casilleros.** La mochila tiene **30 casilleros**: los **6 primeros son la barra rápida** (teclas 1 a 6) y los otros 24 la mochila. Mochilas y bolsas del catálogo suman casilleros más adelante. Un casillero guarda un solo tipo de objeto; los apilables llegan hasta su `stack`; las herramientas, armas y armaduras no se apilan.\n")
    A(tabla(["Acción", "Cómo se hace", "Qué pasa", "Estado"], [
        ["**Mover**", "Arrastrar un casillero sobre otro.", "Si el destino está vacío, lo deja ahí. Si tiene el mismo objeto apilable, se suman hasta el máximo del stack. Si tiene otro objeto (o el stack está lleno), se **intercambian**.", "✅ E2"],
        ["**Dividir**", "Clic derecho → «Dividir…».", "Un selector de cantidad separa parte del stack en otro casillero. Solo objetos apilables con 2 o más.", "✅ E2"],
        ["**Tirar**", "Clic derecho → «Tirar 1» o «Tirar todo»; tecla Q (tira 1 del casillero activo) o Ctrl+Q (todo); arrastrar el objeto fuera de la mochila.", "El objeto cae delante del jugador como objeto suelto y **cualquiera puede recogerlo**; espera 3 segundos antes de poder levantarse (para poder alejarse). Conserva calidad y desgaste. La llave de una casa no se puede tirar.", "✅ E2"],
        ["**Equipar**", "Doble clic o clic derecho → «Equipar» sobre una herramienta o arma; teclas 1 a 6 para la barra rápida.", "Una herramienta pasa a la mano y habilita su acción (el hacha tala, el barril se coloca con clic, la ganzúa abre con E). Si estaba en la mochila, se cambia de lugar con el casillero activo. **El barril de pólvora y la ganzúa solo funcionan equipados.** Las prendas se equipan en E9.", "✅ E2 (mano) · ⬜ E9 (cuerpo)"],
        ["**Usar**", "Doble clic o clic derecho → «Usar» sobre comida, vendas o remedios.", "Se consume 1 y se aplica el efecto.", "⬜ E11"],
        ["**Mover rápido**", "Mayús + clic izquierdo.", "Manda el objeto de la barra rápida a la mochila o al revés; con un cofre abierto, entre la mochila y el cofre.", "⬜ pendiente"],
        ["**Fabricar**", "Panel «Fabricar» junto a la mochila: elegir receta y apretar el botón.", "Verifica materiales, muestra una barra de progreso y entrega el resultado. Los materiales faltantes se ven en rojo.", "✅ E4 (a mano)"]]))
    A("**Reglas.** Sin lugar, lo que se recolecta o fabrica se tira al suelo cerca del jugador (nunca se pierde). Si se acaba lo que tenías en la mano (último barril, ganzúa rota, herramienta rota), el casillero queda vacío y las manos libres; con el mouse o las teclas 1 a 6 se elige otra cosa. Los objetos «de misión» como la llave de una casa no se pueden tirar.\n")
    A("**Equipamiento.** El panel muestra los lugares del cuerpo: cabeza, hombros, torso, manos, cintura, piernas, pies, espalda y escudo. En la etapa E2 solo funciona la **mano** (el casillero activo de la barra rápida); los demás lugares se activan en E9.\n")
    A("**Peso.** Cada objeto tiene peso. Pasado el límite de carga (60 kg base, más con mochila) el jugador se mueve más lento. Se activa en la etapa E3.\n")

    # ------------------------------------------------------------------ 14
    A("## 14. Plan de implementación por etapas y registro de avance\n")
    A("Cada etapa se implementa, se prueba con pruebas automáticas y **se verifica antes de pasar a la siguiente**. Este registro se actualiza a medida que se termina cada una (`tools/catalogo/datos_estado.py`).\n")
    simb = {"hecho": "✅ hecho", "en curso": "🔶 en curso", "pendiente": "⬜ pendiente"}
    A(tabla(["Etapa", "Nombre", "Estado"], [[e, n, simb[est]] for (e, n, _, _, est) in S.ETAPAS_IMPL]))
    for (e, n, qué, cómo, est) in S.ETAPAS_IMPL:
        A("### %s · %s — %s\n" % (e, n, simb[est]))
        A("**Contenido:** %s\n" % qué)
        A("**Cómo se verifica:** %s\n" % cómo)

    # ------------------------------------------------------------------ 15
    A("## 15. Decisiones abiertas y cambios\n")
    A("### Decisiones tomadas en este diseño\n")
    for t in [
        "Se mantiene el nombre `Hierro` para el mineral (como hoy) y se llama `Lingote de hierro` al metal fundido. Las piezas de construcción de nivel «metal» siguen costando `Hierro`.",
        "Las herramientas hoy infinitas pasan a ser objetos con durabilidad. Para no cambiar la experiencia, el jugador arranca con hacha, pico y martillo de piedra, y la durabilidad se activa en la etapa E3.",
        "La fibra vegetal es el recurso nuevo más simple: se saca de arbustos y pasto alto y alcanza para la primera cuerda y las primeras herramientas.",
        "Las recetas con estación solo se activan cuando esa estación existe como pieza construible (etapa E5).",
        "El bronce (cobre + estaño) existe como material decorativo y de monedas; no hay edad del bronce separada.",
    ]:
        A("- " + t)
    A("\n### Decisiones abiertas (a definir con el equipo)\n")
    for t in [
        "¿El jugador empieza con las herramientas de piedra, o de verdad sin nada (la primera hacha se hace con piedra y fibra recolectadas a mano)? Hoy se asume lo primero; cambiarlo es un ajuste del equipo inicial.",
        "Valores de peso y límite de carga: hay que probarlos jugando.",
        "Cuánto tarda cada hito de etapa: depende de la distancia entre minas y de cuántos jugadores haya.",
        "Si los planos se pueden comerciar entre jugadores o solo enseñar.",
        "Qué parte de la economía (precios NPC) va por región y cuál es global.",
    ]:
        A("- " + t)
    A("\n### Registro de cambios\n")
    A(tabla(["Fecha", "Cambio"], [["2026-12-06", "E0: documento y catálogo completo (231 objetos, 201 recetas, 20 estaciones). Generador de datos, Resources de Godot y registro de avance."],
         ["2026-12-06", "E1: Resources + registro `Items` + `ItemDB` como fachada. Mochila con 30 casilleros reales (API vieja conservada)."],
         ["2026-12-06", "E2: arrastrar, dividir, tirar y equipar. Barra rápida de 6 casilleros. Las herramientas dejaron de ser infinitas por defecto: el jugador arranca con hacha, pico y martillo de piedra en la barra. El barril de pólvora y la ganzúa pasan a la mochila y hay que equiparlos."],
         ["2026-12-06", "E4: motor de fabricación y panel «Fabricar». Los arbustos sueltan 3 de fibra vegetal. 11 recetas activas."]]))
    return "\n".join(p) + "\n"
