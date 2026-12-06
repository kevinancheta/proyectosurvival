# -*- coding: utf-8 -*-
"""Catálogo, segunda parte: transporte, agricultura, cocina y supervivencia, construcción, mobiliario y objetos especiales."""
from datos_objetos import it, OBJ

# ================================================================ ESPECIALES (ya existen en el juego)
it("moneda", "Moneda", "moneda", 1, {}, "", 0, "", 0, 0.01, {}, "Moneda de cobre acuñada por el reino. Sirve para alquilar casas y comerciar.", stack=100)
it("ganzua", "Ganzúa", "herramienta", 3, {"lingote_hierro": 1}, "yunque", 15, "herrero", 1, 0.1, {"tiempo_cerradura": 15}, "Abre cerraduras ajenas despacio (mantené E). Se puede romper.", plano="Plano: cerrajería", tool="lockpick", stack=5)

# ================================================================ G. TRANSPORTE
T = "vehiculo"
# stats: cap = capacidad de carga en kg, vel = velocidad en m/s, tir = animales que la tiran, trip = tripulantes
def veh(id, nombre, etapa, mats, est, seg, prof, cap, vel, tir, trip, peso, desc, plano="", dur=400):
    it(id, nombre, T, etapa, mats, est, seg, prof, dur, peso, {"cap": cap, "vel": vel, "tir": tir, "trip": trip}, desc, plano=plano)
veh("carreta_mano", "Carreta pequeña de mano", 2, {"tabla": 10, "rueda": 1, "eje": 1, "cuerda": 2}, "banco_carpintero", 50, "carpintero", 200, 3.5, 0, 1, 25.0, "Una persona la empuja: 200 kg de carga.")
veh("carreta_2", "Carreta de dos ruedas", 2, {"tabla": 18, "rueda": 2, "eje": 1, "clavo": 20, "cuerda": 4}, "carretero", 80, "carpintero", 500, 4.5, 1, 1, 60.0, "La tira un caballo: 500 kg.")
veh("carreta_4", "Carreta de cuatro ruedas", 3, {"tabla": 30, "rueda": 4, "eje": 2, "clavo": 40, "bisagra": 2, "cuerda": 6}, "carretero", 140, "carpintero", 1200, 4.0, 2, 2, 120.0, "Dos caballos y 1200 kg.")
veh("carreta_pesada", "Carreta de carga pesada", 4, {"tabla": 50, "rueda": 4, "eje": 2, "lingote_hierro": 10, "clavo": 60, "cadena": 2}, "carretero", 200, "carpintero", 3000, 3.0, 4, 2, 260.0, "Cuatro caballos; transporta material de asedio.", "Plano: carretas militares", 700)
veh("carro_transporte", "Carro de transporte", 3, {"tabla": 24, "rueda": 4, "eje": 2, "clavo": 30, "cuero": 4}, "carretero", 120, "carpintero", 800, 5.0, 2, 2, 100.0, "Techado de lona: ideal para mercaderes.")
veh("carro_guerra", "Carro de guerra", 4, {"tabla": 40, "rueda": 4, "eje": 2, "lingote_hierro": 8, "pieza_maquinaria": 2, "cuero": 6}, "carretero", 220, "armero", 600, 6.0, 2, 3, 200.0, "Rápido y con plataforma para arqueros.", "Plano: carretas militares", 600)
veh("carreta_blindada", "Carreta blindada", 5, {"tabla": 60, "rueda": 4, "eje": 2, "placa_metal": 12, "remache": 60, "cadena": 2}, "carretero", 300, "armero", 1500, 3.0, 4, 3, 450.0, "Cubierta de placas: resiste flechas y fuego.", "Plano: carretas militares", 1000)
veh("trineo", "Trineo", 2, {"tabla": 10, "cuerda": 4, "palo": 6}, "mesa_trabajo", 45, "carpintero", 300, 4.0, 1, 1, 30.0, "Desliza por la nieve y el barro.")
# piezas y accesorios
it("asiento", "Asiento", "pieza", 2, {"tabla": 2, "cuero": 1}, "banco_carpintero", 15, "carpintero", 0, 2.0, {}, "Para carretas y carros.")
it("arnes", "Arnés", "pieza", 2, {"cuero": 4, "remache": 4, "cuerda": 2}, "mesa_sastre", 30, "curtidor", 300, 3.0, {}, "Une el caballo a la carreta.")
it("riendas", "Riendas", "pieza", 2, {"cuero": 2, "remache": 2}, "mesa_sastre", 15, "curtidor", 300, 0.6, {}, "Para guiar caballos.")
it("enganche", "Enganche", "pieza", 3, {"lingote_hierro": 1, "cadena": 1}, "yunque", 18, "herrero", 400, 2.0, {}, "Une dos carretas o una carreta a un caballo.")
it("cajon_carga", "Cajón de carga", "mobiliario", 2, {"tabla": 8, "clavo": 12}, "banco_carpintero", 30, "carpintero", 300, 12.0, {"cap_extra": 150}, "Se monta sobre la carreta: +150 kg.")

# ================================================================ K. MOBILIARIO (los barriles se usan en varias categorías)
K = "mobiliario"
def mob(id, nombre, etapa, mats, est, seg, prof, peso, stats, desc, plano="", dur=0):
    it(id, nombre, K, etapa, mats, est, seg, prof, dur, peso, stats, desc, plano=plano)
mob("barril", "Barril", 2, {"tabla": 6, "lingote_hierro": 1}, "banco_carpintero", 30, "carpintero", 6.0, {"cap": 60}, "Guarda líquidos, grano o pólvora. Aros de hierro.")
mob("mesa", "Mesa", 2, {"tabla": 6, "clavo": 8}, "mesa_trabajo", 25, "carpintero", 12.0, {}, "Mesa de comedor.")
mob("silla", "Silla", 2, {"tabla": 3, "clavo": 4}, "mesa_trabajo", 15, "carpintero", 4.0, {}, "Para sentarse.")
mob("banco", "Banco", 2, {"tabla": 3, "clavo": 4}, "mesa_trabajo", 12, "carpintero", 5.0, {}, "Banco largo.")
mob("cama", "Cama", 2, {"tabla": 8, "pano_lana": 2, "lana": 4, "clavo": 8}, "banco_carpintero", 40, "carpintero", 25.0, {"descanso": 100}, "Permite dormir y guardar el punto de reaparición.")
mob("cofre", "Cofre", 2, {"tabla": 8, "bisagra": 2, "clavo": 12}, "banco_carpintero", 30, "carpintero", 20.0, {"casilleros": 24}, "Guarda objetos. Se le puede poner candado.")
mob("armario", "Armario", 3, {"tabla": 14, "bisagra": 4, "clavo": 20}, "banco_carpintero", 50, "carpintero", 40.0, {"casilleros": 18}, "Para ropa y equipo.")
mob("estanteria", "Estantería", 2, {"tabla": 8, "clavo": 12}, "banco_carpintero", 30, "carpintero", 18.0, {"casilleros": 12}, "Almacenamiento visible.")
mob("soporte_armas", "Soporte para armas", 3, {"tabla": 6, "clavo": 6, "cuero": 1}, "banco_carpintero", 25, "carpintero", 10.0, {"casilleros": 6}, "Exhibe y guarda armas.")
mob("perchero", "Perchero", 2, {"palo": 4, "tabla": 2, "clavo": 4}, "mesa_trabajo", 15, "carpintero", 5.0, {"casilleros": 6}, "Cuelga ropa y capas.")
mob("bandera", "Bandera", 2, {"tela_lino": 4, "palo": 2, "tinte_rojo": 1}, "mesa_sastre", 30, "sastre", 3.0, {"color": 1}, "Marca la pertenencia a un clan o reino. Se elige el color.")
mob("decoracion", "Decoración", 2, {"tabla": 2, "tela_lino": 1}, "mesa_trabajo", 15, "carpintero", 2.0, {}, "Cuadros, tapices y adornos del hogar.")
mob("mapa", "Mapa", 2, {"cuero": 1, "sebo": 1, "carbon_vegetal": 1}, "mesa_trabajo", 25, "sastre", 0.2, {}, "Pergamino de cuero con el terreno conocido.")
mob("cartel", "Cartel", 1, {"tabla": 2, "palo": 1}, "", 8, "carpintero", 3.0, {}, "Cartel con texto: avisa, alquila o vende.")
mob("mesa_herreria", "Mesa de herrería (mueble)", 3, {"tabla": 10, "lingote_hierro": 4}, "mesa_trabajo", 45, "herrero", 40.0, {}, "Soporte para guardar herramientas de la fragua.")

# ================================================================ H. AGRICULTURA Y GANADERÍA
Ag = "agricultura"
it("regadera", "Regadera", Ag, 2, {"tabla": 2, "lingote_cobre": 1}, "mesa_trabajo", 15, "agricultor", 200, 1.0, {"agua": 10}, "Riega los cultivos.", tool="watering_can")
it("cerca", "Cerca", Ag, 1, {"palo": 6, "cuerda": 2}, "", 8, "agricultor", 80, 4.0, {"hp": 80}, "Cierra campos y corrales.", cant=1, stack=20)
it("comedero", "Comedero", Ag, 2, {"tabla": 4, "clavo": 6}, "mesa_trabajo", 15, "agricultor", 0, 8.0, {"cap": 30}, "Alimenta a los animales.")
it("bebedero", "Bebedero", Ag, 2, {"tabla": 4, "clavo": 6, "tronco": 1}, "mesa_trabajo", 15, "agricultor", 0, 8.0, {"cap": 50}, "Agua para los animales.")
it("corral", "Corral", Ag, 2, {"palo": 20, "tabla": 6, "cuerda": 6}, "establo_trabajo", 40, "agricultor", 0, 20.0, {"animales": 8}, "Recinto de animales: ovejas, cabras y cerdos.")
it("gallinero", "Gallinero", Ag, 2, {"tabla": 12, "palo": 10, "clavo": 15}, "establo_trabajo", 45, "agricultor", 0, 30.0, {"animales": 6, "huevos": 1}, "Produce huevos.")
it("establo", "Establo", Ag, 3, {"tabla": 40, "tronco": 10, "clavo": 60, "bisagra": 4}, "carretero", 120, "carpintero", 0, 200.0, {"animales": 6}, "Guarda caballos y bueyes.")
it("arado", "Arado", Ag, 3, {"tabla": 10, "lingote_hierro": 3, "cuerda": 4}, "carretero", 60, "agricultor", 300, 40.0, {"surcos": 3}, "Lo tira un caballo; abre varios surcos a la vez.")
it("saco", "Saco", Ag, 2, {"tela_lino": 2, "hilo": 2}, "mesa_sastre", 12, "sastre", 150, 0.3, {"cap": 40}, "Transporta grano y harina.")
it("trampa_animal", "Trampa para animales", Ag, 2, {"palo": 4, "cuerda": 2, "hueso": 1}, "", 12, "", 5, 1.5, {}, "Atrapa conejos, zorros y aves.")
it("semillas_trigo", "Semillas de trigo", Ag, 2, {"trigo": 1}, "", 2, "agricultor", 0, 0.05, {}, "Se siembran con azada.", cant=3, stack=100)
it("semillas_lino", "Semillas de lino", Ag, 2, {"lino": 1}, "", 2, "agricultor", 0, 0.05, {}, "Se siembran con azada.", cant=3, stack=100)

# ================================================================ I. COCINA, SUPERVIVENCIA Y MEDICINA
C = "supervivencia"
it("olla", "Olla", C, 2, {"lingote_cobre": 3}, "horno_arcilla", 30, "herrero", 300, 2.0, {}, "Para hervir sopas y estofados sobre la fogata.")
it("parrilla", "Parrilla", C, 2, {"lingote_hierro": 2, "palo": 4}, "yunque", 20, "herrero", 400, 2.0, {}, "Asa carne y pescado sobre las brasas.")
it("bolsa", "Bolsa", C, 2, {"cuero": 2, "cuerda": 1}, "mesa_sastre", 15, "curtidor", 200, 0.5, {"casilleros": 6}, "Suma casilleros a la mochila.")
it("mochila", "Mochila", C, 2, {"cuero": 5, "cuerda": 3, "remache": 6}, "mesa_sastre", 35, "curtidor", 300, 1.5, {"casilleros": 12}, "Más casilleros y más peso transportable.", slot="espalda")
it("cantimplora", "Cantimplora", C, 2, {"cuero": 2, "cuerda": 1, "sebo": 1}, "mesa_sastre", 15, "curtidor", 150, 0.4, {"agua": 5}, "Lleva agua potable.")
it("antorcha", "Antorcha", C, 1, {"palo": 1, "resina": 1, "fibra": 1}, "", 4, "", 90, 0.5, {"luz": 8}, "Ilumina unos minutos.", stack=10, cant=2)
it("lampara", "Lámpara de aceite", C, 3, {"lingote_cobre": 1, "cristal": 1, "sebo": 3}, "mesa_alquimia", 25, "alquimista", 400, 0.8, {"luz": 12}, "Luz estable y larga.")
it("cama_paja", "Cama de paja", C, 1, {"palo": 10, "fibra": 20}, "", 20, "", 0, 8.0, {"descanso": 50}, "Refugio básico para dormir.")
it("venda", "Venda", C, 2, {"tela_lino": 1}, "", 4, "", 0, 0.1, {"cura": 15, "sangrado": 1}, "Frena el sangrado.", cant=2, stack=20)
it("botiquin", "Botiquín medieval", C, 3, {"venda": 4, "unguento": 2, "frasco": 1, "cuero": 1}, "mesa_alquimia", 30, "alquimista", 0, 1.0, {"cura": 80}, "Cura heridas graves.")
it("unguento", "Ungüento", C, 2, {"hierbas": 4, "sebo": 1}, "mesa_alquimia", 15, "alquimista", 0, 0.2, {"cura": 30}, "Para quemaduras y cortes.", cant=2, stack=20)
it("remedio", "Remedio", C, 3, {"hierbas": 6, "sal": 1, "frasco": 1}, "mesa_alquimia", 25, "alquimista", 0, 0.2, {"cura": 40, "efecto": "fiebre"}, "Quita enfermedades y fiebres.", stack=10)
it("frasco", "Frasco", C, 3, {"cristal": 1}, "mesa_alquimia", 10, "alquimista", 0, 0.2, {}, "Recipiente de vidrio.", cant=2, stack=40)
# alimentos
F = "comida"
it("carne_asada", "Carne asada", F, 1, {"carne_cruda": 1}, "fogata", 20, "cocinero", 0, 0.4, {"hambre": 30}, "Cocida al fuego.", stack=10)
it("pescado_asado", "Pescado asado", F, 1, {"pescado_crudo": 1}, "fogata", 15, "cocinero", 0, 0.3, {"hambre": 25}, "Ligero y nutritivo.", stack=10)
it("pan", "Pan", F, 2, {"trigo": 3, "sal": 1}, "horno_pan", 25, "cocinero", 0, 0.4, {"hambre": 35}, "Dura varios días.", stack=10)
it("estofado", "Estofado", F, 2, {"carne_cruda": 2, "hierbas": 1, "sal": 1}, "cocina", 30, "cocinero", 0, 0.8, {"hambre": 60, "calor": 10}, "Plato caliente que da energía.", stack=5)
it("carne_seca", "Carne seca", F, 2, {"carne_cruda": 2, "sal": 1}, "secadero", 60, "cocinero", 0, 0.3, {"hambre": 25, "dura": 30}, "Conserva: dura semanas.", stack=20)
it("pescado_seco", "Pescado seco", F, 2, {"pescado_crudo": 2, "sal": 1}, "secadero", 60, "cocinero", 0, 0.3, {"hambre": 22, "dura": 30}, "Conserva de pescado.", stack=20)
it("queso", "Queso", F, 2, {"leche": 3, "sal": 1}, "cocina", 40, "cocinero", 0, 0.5, {"hambre": 30, "dura": 20}, "Conserva láctea.", stack=10)

# ================================================================ J. CONSTRUCCIÓN Y FORTIFICACIÓN (no son objetos de la mochila: las coloca el sistema de construcción)
# existe = ya está en el juego (build_catalog.gd). La mejora de nivel (paja > madera > piedra > metal) ya existe.
CONSTRUCCION = [
    # id, nombre, etapa, existe, costo base (unidades por nivel o costo fijo), hp base, notas
    ("piso", "Piso", 1, True, "8 unidades del nivel", 60, "Ya existe. Se mejora de paja a metal."),
    ("pared", "Pared de madera / piedra / reforzada", 1, True, "8 unidades del nivel", 60, "Ya existe con cuatro niveles: paja, madera, piedra, metal."),
    ("pared_puerta", "Pared con puerta", 1, True, "6 unidades del nivel", 45, "Ya existe. Falta la puerta con bisagras y candado del sistema de casas."),
    ("techo", "Techo", 1, True, "8 unidades del nivel", 40, "Ya existe."),
    ("empalizada", "Empalizada", 1, True, "6 unidades del nivel", 50, "Ya existe; en las aldeas ya se ve la versión de estacas talladas."),
    ("puerta", "Puerta", 2, True, "2 tablas + 2 bisagras + 1 candado opcional", 3000, "Ya existe en las casas de la aldea (3000 de vida, candado, ganzúa, hacha, explosivos)."),
    ("portón", "Portón", 3, False, "10 tablas + 6 bisagras + 20 clavos", 6000, "Doble hoja; se refuerza con placas."),
    ("ventana", "Ventana", 2, False, "2 tablas + 1 vidrio", 150, "Con postigos que se cierran."),
    ("escalera", "Escalera", 2, False, "6 tablas + 8 clavos", 200, "Sube de piso a piso."),
    ("torre", "Torre", 4, False, "60 bloques + 20 tablas + 10 lingotes", 12000, "Torre de piedra con almenas."),
    ("muralla", "Muralla", 4, False, "30 bloques + 10 mortero", 15000, "Tramo de 3 m."),
    ("trampa", "Trampa", 2, False, "estacas + cuerda", 60, "Foso con estacas, trampa de oso, cuerda con campanas."),
    ("puente", "Puente", 2, False, "12 tablas + 6 troncos", 400, "Cruza ríos y fosos."),
    ("puerta_levadiza", "Puerta levadiza", 5, False, "6 tablas + 4 cadenas + 8 placas", 9000, "Se abre y cierra con un cabrestante."),
    ("reja", "Reja", 3, False, "6 lingotes + 8 remaches", 2500, "Ve a través; difícil de romper."),
    ("bandera_pared", "Banderas", 2, False, "ver mobiliario", 30, "Estandartes de clan y reino."),
    ("antorcha_pared", "Antorcha de pared", 1, False, "1 antorcha + 1 clavo", 20, "Soporte fijo."),
    ("torre_vigilancia", "Torre de vigilancia", 3, True, "40 tablas + 10 troncos", 5000, "Los puestos de vigilancia ya están en el mapa."),
]
