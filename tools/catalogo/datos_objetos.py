# -*- coding: utf-8 -*-
"""Catálogo de objetos fabricables (categorías A–K del documento de diseño).
Cada objeto: id -> dict(nombre, cat, etapa, mats, est, seg, prof, dur, peso, stats, desc, plano, cant, tool, slot, enabled)"""

OBJ = {}

def it(id, nombre, cat, etapa, mats, est, seg, prof, dur, peso, stats, desc, plano="", cant=1, tool="", slot="", stack=1):
    OBJ[id] = dict(nombre=nombre, cat=cat, etapa=etapa, mats=mats, est=est, seg=seg, prof=prof, dur=dur, peso=peso,
                   stats=stats, desc=desc, plano=plano, cant=cant, tool=tool, slot=slot, stack=stack)

# ================================================================ A. HERRAMIENTAS DE RECOLECCIÓN
# stats: vel = velocidad de trabajo (1.0 = base), dano = daño contra seres vivos, efi = eficiencia (más recurso por golpe)
H = "herramienta"
it("hacha_piedra", "Hacha de piedra", H, 1, {"piedra": 2, "palo": 2, "cuerda": 1}, "", 10, "", 60, 2.5, {"vel": 1.0, "dano": 8, "efi": 1.0}, "Tala árboles y rompe puertas flojas. La primera herramienta de todo jugador.", tool="axe")
it("hacha_mano", "Hacha de mano", H, 1, {"piedra": 1, "palo": 1, "cuerda": 1}, "", 6, "", 35, 1.2, {"vel": 1.2, "dano": 6, "efi": 0.7}, "Liviana: se usa con una mano y sirve para leña y palos.", tool="axe")
it("hacha_hierro", "Hacha de hierro", H, 3, {"lingote_hierro": 2, "tabla": 1, "cuerda": 1}, "yunque", 30, "herrero", 250, 3.0, {"vel": 1.4, "dano": 14, "efi": 1.6}, "Tala el doble de rápido que la de piedra.", tool="axe")
it("hacha_acero", "Hacha de acero", H, 4, {"lingote_acero": 2, "tabla": 1, "cuero": 1}, "yunque", 45, "herrero", 600, 3.0, {"vel": 1.8, "dano": 18, "efi": 2.2}, "La mejor hacha de trabajo.", plano="Plano: acero", tool="axe")
it("pico_piedra", "Pico de piedra", H, 1, {"piedra": 3, "palo": 2, "cuerda": 1}, "", 12, "", 60, 3.0, {"vel": 1.0, "dano": 7, "efi": 1.0}, "Rompe rocas y saca mineral de cobre, estaño y carbón.", tool="pickaxe")
it("pico_hierro", "Pico de hierro", H, 3, {"lingote_hierro": 3, "tabla": 1, "cuerda": 1}, "yunque", 35, "herrero", 260, 3.5, {"vel": 1.5, "dano": 12, "efi": 1.6}, "Saca hierro, plata y oro.", tool="pickaxe")
it("pico_acero", "Pico de acero", H, 4, {"lingote_acero": 3, "tabla": 1, "cuero": 1}, "yunque", 50, "herrero", 650, 3.5, {"vel": 2.0, "dano": 16, "efi": 2.3}, "Atraviesa la roca; rinde mucho más mineral.", plano="Plano: acero", tool="pickaxe")
it("martillo_construccion", "Martillo de construcción", H, 1, {"piedra": 2, "palo": 2, "cuerda": 1}, "", 12, "", 300, 2.0, {"vel": 1.0, "dano": 5}, "Coloca, mejora y repara piezas de construcción.", tool="hammer")
it("mazo_madera", "Mazo de madera", H, 1, {"tronco": 2, "cuerda": 1}, "", 8, "", 120, 4.0, {"vel": 0.8, "dano": 9}, "Clava estacas y empalizadas; sirve también de arma tosca.")
it("pala", "Pala", H, 2, {"palo": 2, "tabla": 1, "lingote_cobre": 1}, "mesa_trabajo", 15, "carpintero", 180, 2.5, {"vel": 1.0, "efi": 1.2}, "Cava, nivela terreno y siembra surcos.", tool="shovel")
it("azada", "Azada", H, 2, {"palo": 1, "tabla": 1, "lingote_cobre": 1}, "mesa_trabajo", 15, "agricultor", 160, 2.0, {"vel": 1.0, "efi": 1.2}, "Prepara la tierra de cultivo.", tool="hoe")
it("hoz", "Hoz", H, 2, {"lingote_cobre": 1, "palo": 1, "cuerda": 1}, "mesa_trabajo", 12, "agricultor", 140, 0.8, {"vel": 1.3, "efi": 1.3}, "Cosecha trigo y lino.", tool="sickle")
it("guadana", "Guadaña", H, 3, {"lingote_hierro": 2, "tabla": 1, "cuerda": 1}, "yunque", 25, "herrero", 220, 2.2, {"vel": 1.6, "efi": 1.8}, "Cosecha grandes campos de una pasada.", tool="scythe")
it("cuchillo_caza", "Cuchillo de caza", H, 3, {"lingote_hierro": 1, "cuero": 1, "tabla": 1}, "yunque", 18, "herrero", 150, 0.5, {"vel": 1.5, "dano": 7, "efi": 1.0}, "Desuella animales y sirve de arma de emergencia.", tool="knife")
it("cuchillo_despiece", "Cuchillo de despiece", H, 3, {"lingote_hierro": 1, "tabla": 1, "cuero": 1}, "yunque", 18, "herrero", 150, 0.6, {"vel": 1.2, "efi": 1.6}, "Saca más carne, piel y hueso de cada animal.", tool="butcher")
it("sierra_manual", "Sierra manual", H, 3, {"lingote_hierro": 2, "tabla": 2, "remache": 2}, "yunque", 25, "carpintero", 220, 1.5, {"vel": 1.0, "efi": 1.4}, "Aserra tablas a mano, sin banco.", tool="saw")
it("tenazas", "Tenazas", H, 3, {"lingote_hierro": 2, "remache": 1}, "yunque", 18, "herrero", 200, 1.2, {}, "Sostienen el metal caliente: necesarias en la fragua.", tool="tongs")
it("cincel", "Cincel", H, 3, {"lingote_hierro": 1, "tabla": 1}, "yunque", 12, "albanil", 200, 0.4, {"efi": 1.4}, "Talla bloques de piedra y detalles.", tool="chisel")
it("herramientas_herreria", "Martillo de herrero", H, 3, {"lingote_hierro": 2, "tabla": 1}, "yunque", 20, "herrero", 400, 2.5, {"efi": 1.0}, "El martillo de la fragua: sin él no se forja.", tool="smith_hammer")

# ================================================================ B. ARMAS CUERPO A CUERPO
# stats: dano, vel (golpes por segundo), alc (alcance en m), manos
M = "arma_cc"
it("garrote", "Garrote", M, 1, {"tronco": 1, "cuerda": 1}, "", 6, "", 60, 2.5, {"dano": 9, "vel": 1.0, "alc": 1.1, "manos": 1}, "Un palo grueso. Mejor que nada.", tool="melee")
it("maza", "Maza", M, 3, {"lingote_hierro": 3, "tabla": 1, "cuero": 1}, "yunque", 30, "herrero", 260, 3.0, {"dano": 20, "vel": 0.9, "alc": 1.1, "manos": 1}, "Aplasta cascos y gambesones; ignora parte de la armadura.", tool="melee")
it("daga", "Daga", M, 3, {"lingote_hierro": 1, "cuero": 1}, "yunque", 15, "herrero", 150, 0.5, {"dano": 10, "vel": 2.0, "alc": 0.6, "manos": 1}, "Rápida y silenciosa; ideal para emboscadas.", tool="melee")
it("cuchillo", "Cuchillo", M, 2, {"lingote_cobre": 1, "palo": 1, "cuerda": 1}, "mesa_trabajo", 10, "", 100, 0.4, {"dano": 6, "vel": 2.0, "alc": 0.5, "manos": 1}, "Cuchillo de cobre: corta, pero se embota rápido.", tool="melee")
it("espada_corta", "Espada corta", M, 3, {"lingote_hierro": 3, "cuero": 1, "tabla": 1, "carbon": 2}, "yunque", 45, "herrero", 300, 1.2, {"dano": 18, "vel": 1.4, "alc": 0.9, "manos": 1}, "El arma estándar del soldado.", tool="melee")
it("espada_larga", "Espada larga", M, 3, {"lingote_hierro": 4, "cuero": 1, "tabla": 1, "carbon": 2}, "yunque", 60, "herrero", 350, 1.6, {"dano": 24, "vel": 1.2, "alc": 1.1, "manos": 1}, "Equilibrada: buen alcance y buen daño.", tool="melee")
it("espada_bastarda", "Espada bastarda", M, 4, {"lingote_acero": 3, "cuero": 1, "tabla": 1, "carbon": 2}, "yunque", 75, "armero", 500, 2.0, {"dano": 30, "vel": 1.1, "alc": 1.2, "manos": 1}, "Se usa a una o dos manos.", plano="Plano: espadas de acero", tool="melee")
it("mandoble", "Mandoble", M, 4, {"lingote_acero": 4, "cuero": 2, "tabla": 1, "carbon": 3}, "yunque", 90, "armero", 520, 3.0, {"dano": 40, "vel": 0.8, "alc": 1.4, "manos": 2}, "Espada de dos manos que barre a varios enemigos.", plano="Plano: espadas de acero", tool="melee")
it("hacha_combate", "Hacha de combate", M, 3, {"lingote_hierro": 3, "tabla": 1, "cuero": 1}, "yunque", 35, "herrero", 280, 2.2, {"dano": 22, "vel": 1.1, "alc": 1.0, "manos": 1}, "Rompe escudos de madera.", tool="melee")
it("hacha_dos_manos", "Hacha de dos manos", M, 4, {"lingote_acero": 3, "tabla": 2, "cuero": 1}, "yunque", 70, "armero", 450, 4.0, {"dano": 38, "vel": 0.8, "alc": 1.3, "manos": 2}, "Devastadora, lenta y cansadora.", plano="Plano: armas pesadas", tool="melee")
it("martillo_guerra", "Martillo de guerra", M, 3, {"lingote_hierro": 3, "tabla": 1, "cuero": 1}, "yunque", 35, "herrero", 300, 2.8, {"dano": 21, "vel": 1.0, "alc": 1.0, "manos": 1}, "Abolla las armaduras de placas.", tool="melee")
it("martillo_pesado", "Martillo pesado", M, 4, {"lingote_acero": 4, "tabla": 2, "cuero": 1}, "yunque", 80, "armero", 480, 5.0, {"dano": 42, "vel": 0.7, "alc": 1.3, "manos": 2}, "Aplasta cualquier armadura.", plano="Plano: armas pesadas", tool="melee")
it("lanza", "Lanza", M, 1, {"tronco": 1, "piedra": 1, "cuerda": 1}, "", 10, "", 80, 2.0, {"dano": 14, "vel": 1.1, "alc": 2.0, "manos": 1}, "Punta de piedra: la primera arma de verdad.", tool="melee")
it("pica", "Pica", M, 3, {"tabla": 2, "lingote_hierro": 1, "cuerda": 1}, "mesa_trabajo", 25, "carpintero", 200, 3.5, {"dano": 16, "vel": 0.9, "alc": 3.2, "manos": 2}, "Para formaciones: frena caballos y cargas.", tool="melee")
it("alabarda", "Alabarda", M, 4, {"lingote_acero": 2, "tabla": 2, "cuero": 1, "remache": 2}, "yunque", 60, "armero", 400, 3.5, {"dano": 32, "vel": 0.9, "alc": 2.4, "manos": 2}, "Hacha, punta y gancho en una sola arma.", plano="Plano: armas de asta", tool="melee")
it("guadana_guerra", "Guadaña de guerra", M, 3, {"lingote_hierro": 2, "tabla": 2, "remache": 2}, "yunque", 40, "herrero", 220, 3.0, {"dano": 26, "vel": 0.9, "alc": 2.0, "manos": 2}, "Arma de campesinos levantados: barata y mortal.", tool="melee")

# ================================================================ B. ARMAS A DISTANCIA Y MUNICIÓN
# stats: dano, alc (m), vel (disparos por segundo), muni
D = "arma_dist"
it("honda", "Honda", D, 1, {"cuerda": 2, "piel": 1}, "", 8, "", 80, 0.2, {"dano": 7, "alc": 30, "vel": 0.8, "muni": "Piedra"}, "Dispara piedras. Barata y silenciosa.", tool="ranged")
it("arco_corto", "Arco corto", D, 2, {"tronco": 1, "cuerda": 2}, "mesa_trabajo", 20, "carpintero", 150, 0.8, {"dano": 12, "alc": 45, "vel": 0.9, "muni": "Flecha"}, "Para caza y escaramuzas.", tool="ranged")
it("arco_largo", "Arco largo", D, 2, {"tabla": 2, "cuerda": 3, "resina": 1}, "banco_carpintero", 40, "carpintero", 200, 1.0, {"dano": 20, "alc": 75, "vel": 0.6, "muni": "Flecha"}, "Mucho alcance, pero pide fuerza y práctica.", tool="ranged")
it("ballesta", "Ballesta", D, 3, {"tabla": 2, "lingote_hierro": 2, "cuerda": 2, "bisagra": 1}, "banco_carpintero", 50, "armero", 220, 3.0, {"dano": 28, "alc": 60, "vel": 0.35, "muni": "Virote"}, "Se carga lento pero atraviesa cuero.", tool="ranged")
it("ballesta_pesada", "Ballesta pesada", D, 4, {"tabla": 3, "lingote_acero": 3, "cadena": 1, "pieza_maquinaria": 1}, "taller_maquinas", 90, "armero", 300, 6.0, {"dano": 45, "alc": 80, "vel": 0.2, "muni": "Virote"}, "Atraviesa armaduras de malla.", plano="Plano: ballestas", tool="ranged")
it("jabalinas", "Jabalinas", D, 2, {"palo": 2, "piedra": 1}, "", 8, "", 30, 0.8, {"dano": 14, "alc": 20, "vel": 0.8, "muni": "(se recogen)"}, "Se arrojan; se pueden recoger.", cant=2, tool="ranged", stack=10)
it("dardos", "Dardos", D, 2, {"palo": 2, "pluma": 2}, "", 6, "", 20, 0.1, {"dano": 6, "alc": 18, "vel": 1.5, "muni": "(se recogen)"}, "Pequeños y rápidos.", cant=4, tool="ranged", stack=20)
A = "municion"
it("flecha_madera", "Flechas de madera", A, 2, {"palo": 2, "pluma": 2}, "", 8, "", 0, 0.05, {"dano": 8}, "Punta endurecida al fuego.", cant=4, stack=60)
it("flecha_hierro", "Flechas de hierro", A, 3, {"punta_metal": 2, "palo": 2, "pluma": 2}, "mesa_trabajo", 12, "armero", 0, 0.06, {"dano": 14}, "Penetran mejor el cuero.", cant=4, stack=60)
it("flecha_incendiaria", "Flechas incendiarias", A, 3, {"flecha_madera": 4, "resina": 2, "sebo": 1}, "mesa_alquimia", 15, "alquimista", 0, 0.06, {"dano": 6, "fuego": 8}, "Prenden techos de paja y madera.", cant=4, stack=40)
it("virote", "Virotes de ballesta", A, 3, {"punta_metal": 2, "palo": 2, "pluma": 2}, "mesa_trabajo", 12, "armero", 0, 0.08, {"dano": 20}, "Munición de ballesta.", cant=4, stack=60)

# ================================================================ C. ARMADURAS Y ESCUDOS
# stats: cort / cont / perf = protección en % contra cortante, contundente y perforante; pen = penalización de movimiento %
R = "armadura"
def arm(id, nombre, etapa, mats, est, seg, prof, slot, peso, cort, cont, perf, pen, desc, plano="", dur=200):
    it(id, nombre, R, etapa, mats, est, seg, prof, dur, peso, {"cort": cort, "cont": cont, "perf": perf, "pen": pen}, desc, plano=plano, slot=slot)
# ligeras (cuero)
arm("ropa_cuero", "Ropa de cuero", 2, {"cuero": 4, "hilo": 2}, "mesa_sastre", 30, "curtidor", "torso", 2.5, 8, 4, 6, 0, "Casaca de cuero: abriga y protege poco.")
arm("chaleco_cuero", "Chaleco de cuero", 2, {"cuero": 3, "hilo": 2}, "mesa_sastre", 25, "curtidor", "torso", 2.0, 10, 5, 8, 0, "Ligero, sin mangas.")
arm("pantalones_cuero", "Pantalones de cuero", 2, {"cuero": 3, "hilo": 2}, "mesa_sastre", 25, "curtidor", "piernas", 1.8, 6, 3, 5, 0, "Resisten espinas y filo leve.")
arm("botas", "Botas", 2, {"cuero": 2, "cuerda": 1}, "mesa_sastre", 20, "curtidor", "pies", 1.0, 3, 2, 3, 0, "Protegen del frío y las piedras.")
arm("guantes", "Guantes", 2, {"cuero": 1, "hilo": 1}, "mesa_sastre", 12, "curtidor", "manos", 0.2, 2, 1, 2, 0, "Evitan ampollas al trabajar.")
arm("capucha", "Capucha", 2, {"cuero": 1, "tela_lino": 1}, "mesa_sastre", 12, "sastre", "cabeza", 0.3, 3, 1, 3, 0, "Oculta el rostro y abriga.")
arm("capa_viaje", "Capa de viaje", 2, {"pano_lana": 2, "cuerda": 1}, "mesa_sastre", 25, "sastre", "espalda", 1.0, 2, 1, 2, 0, "Contra la lluvia y el viento.")
# intermedias
arm("cuero_endurecido", "Cuero endurecido", 3, {"cuero": 6, "resina": 2, "sebo": 1}, "mesa_armero", 45, "curtidor", "torso", 4.0, 20, 14, 16, 4, "Cuero hervido en resina: rígido y resistente.")
arm("chaleco_reforzado", "Chaleco reforzado", 3, {"cuero": 4, "remache": 8, "hilo": 2}, "mesa_armero", 40, "curtidor", "torso", 3.5, 18, 12, 18, 3, "Chaleco con remaches de hierro.")
arm("casco_cuero", "Casco de cuero", 2, {"cuero": 3, "resina": 1}, "mesa_sastre", 20, "curtidor", "cabeza", 0.8, 8, 6, 5, 1, "Gorro duro de cuero.")
arm("brazales", "Brazales", 3, {"cuero": 2, "remache": 4}, "mesa_armero", 25, "armero", "manos", 0.8, 8, 5, 7, 1, "Protegen los antebrazos.")
arm("grebas", "Grebas", 3, {"cuero": 3, "remache": 6}, "mesa_armero", 30, "armero", "piernas", 1.5, 10, 7, 9, 2, "Espinilleras reforzadas.")
# pesadas (metal)
arm("cota_malla", "Cota de malla", 3, {"lingote_hierro": 8, "remache": 40}, "mesa_armero", 120, "armero", "torso", 10.0, 55, 25, 35, 10, "Miles de anillos: gran defensa contra filo.", dur=400)
arm("casco_hierro", "Casco de hierro", 3, {"lingote_hierro": 3, "remache": 6, "cuero": 1}, "mesa_armero", 50, "armero", "cabeza", 2.0, 30, 22, 25, 3, "Abierto: buena visión.", dur=350)
arm("yelmo_cerrado", "Yelmo cerrado", 4, {"lingote_acero": 3, "remache": 8, "cuero": 1}, "mesa_armero", 70, "armero", "cabeza", 3.0, 42, 32, 38, 6, "Protege todo el rostro y reduce el campo de visión.", plano="Plano: armaduras de placas", dur=500)
arm("coraza_hierro", "Coraza de hierro", 3, {"pieza_armadura": 3, "cuero": 2}, "mesa_armero", 100, "armero", "torso", 12.0, 60, 40, 45, 14, "Peto y espaldar de placas de hierro.", dur=450)
arm("hombreras", "Hombreras", 3, {"pieza_armadura": 1, "cuero": 1}, "mesa_armero", 40, "armero", "hombros", 2.0, 15, 10, 12, 2, "Cubren los hombros.", dur=300)
arm("guanteletes", "Guanteletes", 4, {"pieza_armadura": 1, "cuero": 1}, "mesa_armero", 50, "armero", "manos", 1.5, 18, 12, 14, 2, "Protegen manos y muñecas.", plano="Plano: armaduras de placas", dur=350)
arm("grebas_metalicas", "Grebas metálicas", 4, {"pieza_armadura": 2, "cuero": 2}, "mesa_armero", 60, "armero", "piernas", 4.0, 30, 20, 25, 5, "Protección completa de las piernas.", plano="Plano: armaduras de placas", dur=420)
arm("armadura_placas", "Armadura completa de placas", 4, {"pieza_armadura": 6, "lingote_acero": 4, "cuero": 4, "cadena": 1}, "mesa_armero", 300, "armero", "torso", 22.0, 80, 60, 70, 25, "La defensa suprema: lenta, cara y casi invulnerable al filo.", plano="Plano: armaduras de placas", dur=800)
S = "escudo"
def esc(id, nombre, etapa, mats, est, seg, prof, peso, bloq, dur, desc, plano=""):
    it(id, nombre, S, etapa, mats, est, seg, prof, dur, peso, {"bloq": bloq}, desc, plano=plano, slot="escudo")
esc("escudo_madera", "Escudo de madera", 2, {"tabla": 3, "cuero": 1, "cuerda": 1}, "banco_carpintero", 25, "carpintero", 3.0, 40, 100, "Tablas atadas: se astilla rápido.")
esc("escudo_redondo", "Escudo redondo", 2, {"tabla": 4, "cuero": 2, "remache": 4}, "banco_carpintero", 35, "carpintero", 3.5, 55, 160, "Redondo, con refuerzo central.")
esc("escudo_reforzado", "Escudo reforzado", 3, {"tabla": 4, "placa_metal": 1, "remache": 8, "cuero": 1}, "mesa_armero", 45, "armero", 4.5, 70, 260, "Con borde y centro de metal.")
esc("escudo_hierro", "Escudo de hierro", 3, {"placa_metal": 3, "remache": 12, "cuero": 1}, "mesa_armero", 60, "armero", 6.0, 85, 380, "Pesado, aguanta mazazos.")
esc("escudo_guerra", "Escudo grande de guerra", 4, {"placa_metal": 4, "lingote_acero": 2, "remache": 16, "cuero": 2}, "mesa_armero", 80, "armero", 9.0, 95, 520, "Cubre el cuerpo entero; no se puede correr con él.", plano="Plano: escudos de torre")

# ================================================================ D. ROPA Y VESTIMENTA CIVIL
# stats: abrigo (frío soportado), est = estatus social (1 campesino, 2 comerciante, 3 noble)
V = "ropa"
def rop(id, nombre, etapa, mats, est, seg, prof, slot, peso, abrigo, estatus, desc, plano="", dur=150):
    it(id, nombre, V, etapa, mats, est, seg, prof, dur, peso, {"abrigo": abrigo, "estatus": estatus}, desc, plano=plano, slot=slot)
rop("camisa_lino", "Camisa de lino", 2, {"tela_lino": 2, "hilo": 2}, "mesa_sastre", 20, "sastre", "torso", 0.4, 4, 1, "Ropa de todos los días.")
rop("pantalon_tela", "Pantalones de tela", 2, {"tela_lino": 2, "hilo": 2}, "mesa_sastre", 20, "sastre", "piernas", 0.5, 4, 1, "Pantalones sueltos de campo.")
rop("tunica", "Túnica", 2, {"tela_lino": 3, "hilo": 2}, "mesa_sastre", 25, "sastre", "torso", 0.6, 5, 1, "Larga y simple.")
rop("vestido", "Vestido medieval", 2, {"tela_lino": 4, "pano_lana": 1, "hilo": 3}, "mesa_sastre", 40, "sastre", "torso", 0.9, 6, 2, "Vestido de mujer del pueblo.")
rop("ropa_campesino", "Ropa de campesino", 2, {"tela_lino": 4, "hilo": 3, "cuerda": 1}, "mesa_sastre", 35, "sastre", "torso", 0.9, 5, 1, "Resistente al trabajo duro.")
rop("ropa_comerciante", "Ropa de comerciante", 3, {"pano_lana": 3, "tela_lino": 2, "hilo": 4, "remache": 2}, "mesa_sastre", 55, "sastre", "torso", 1.2, 8, 2, "Buen paño y cinturón con hebilla.")
rop("ropa_noble", "Ropa de noble", 4, {"pano_lana": 4, "tela_lino": 3, "hilo": 6, "lingote_plata": 1}, "mesa_sastre", 90, "sastre", "torso", 1.4, 9, 3, "Telas finas, bordados y plata.", plano="Plano: sastrería noble")
rop("ropa_invierno", "Ropa de invierno", 2, {"pano_lana": 4, "piel": 2, "hilo": 3}, "mesa_sastre", 45, "sastre", "torso", 2.0, 30, 1, "Doble capa de lana y forro de piel.")
rop("abrigo_piel", "Abrigo de piel", 2, {"piel": 6, "hilo": 4, "sebo": 1}, "mesa_sastre", 60, "curtidor", "torso", 3.0, 45, 1, "El mayor abrigo; pesado.")
rop("capa", "Capa", 2, {"pano_lana": 3, "cuerda": 1}, "mesa_sastre", 25, "sastre", "espalda", 1.0, 10, 2, "Capa larga con broche.")
rop("capucha_civil", "Capucha de tela", 2, {"tela_lino": 1, "hilo": 1}, "mesa_sastre", 10, "sastre", "cabeza", 0.2, 5, 1, "Capucha simple.")
rop("guantes_tela", "Guantes de lana", 2, {"pano_lana": 1, "hilo": 1}, "mesa_sastre", 10, "sastre", "manos", 0.2, 8, 1, "Para el frío.")
rop("botas_civiles", "Botas de viaje", 2, {"cuero": 2, "cuerda": 1}, "mesa_sastre", 20, "curtidor", "pies", 1.0, 6, 1, "Cómodas para largas marchas.")
rop("cinturon", "Cinturón", 2, {"cuero": 1, "remache": 1}, "mesa_sastre", 10, "curtidor", "cintura", 0.2, 0, 1, "Sostiene bolsas y herramientas.")
rop("sombrero", "Sombrero", 2, {"pano_lana": 1, "hilo": 1}, "mesa_sastre", 12, "sastre", "cabeza", 0.2, 2, 2, "De fieltro, con ala.")
rop("ropa_viaje", "Ropa de viaje", 2, {"pano_lana": 3, "cuero": 1, "hilo": 3, "cuerda": 1}, "mesa_sastre", 40, "sastre", "torso", 1.5, 15, 1, "Abrigada e impermeable.")
# Tintes (cambian el color de la ropa)
for tid, tn, orig in [("tinte_rojo", "Tinte rojo", {"bayas": 6}), ("tinte_azul", "Tinte azul", {"lino": 4, "hierbas": 2}),
                      ("tinte_verde", "Tinte verde", {"hierbas": 6}), ("tinte_amarillo", "Tinte amarillo", {"hierbas": 3, "bayas": 3}),
                      ("tinte_negro", "Tinte negro", {"carbon_vegetal": 3, "resina": 1}), ("tinte_morado", "Tinte morado", {"bayas": 8, "sal": 2})]:
    it(tid, tn, "material", 2, orig, "mesa_sastre", 10, "alquimista" if tid == "tinte_morado" else "sastre", 0, 0.1, {}, "Se gasta 1 al fabricar para elegir el color de la prenda.", cant=3, stack=40)

# ================================================================ F. MÁQUINAS DE GUERRA Y ASEDIO
# stats: tripul = jugadores necesarios, dano_est = daño a estructuras, alc = alcance (m), cad = segundos entre disparos, hp
G = "maquina"
def maq(id, nombre, etapa, mats, seg, tripul, dano_est, alc, cad, hp, peso, desc, plano=""):
    it(id, nombre, G, etapa, mats, "taller_maquinas", seg, "armero", hp, peso, {"tripul": tripul, "dano_est": dano_est, "alc": alc, "cad": cad, "hp": hp}, desc, plano=plano)
maq("catapulta_pequena", "Catapulta pequeña", 4, {"tabla": 30, "cuerda": 15, "pieza_maquinaria": 3, "cuero": 4}, 240, 2, 180, 70, 20, 600, 220.0, "Lanza piedras contra empalizadas y puertas.", "Plano: catapultas")
maq("catapulta_pesada", "Catapulta pesada", 5, {"tabla": 60, "cuerda": 30, "pieza_maquinaria": 6, "cuero": 8, "cadena": 2}, 420, 4, 380, 110, 35, 1200, 600.0, "Rompe murallas de piedra tras muchos impactos.", "Plano: catapultas pesadas")
maq("trebuchet", "Trebuchet", 5, {"tabla": 90, "cuerda": 40, "pieza_maquinaria": 8, "cadena": 3, "bloque_piedra": 10}, 600, 6, 600, 160, 60, 1800, 1200.0, "El arma de asedio por excelencia: contrapeso enorme.", "Plano: trebuchet")
maq("balista", "Balista", 4, {"tabla": 20, "cuerda": 12, "pieza_maquinaria": 2, "lingote_acero": 2}, 180, 2, 90, 120, 6, 500, 150.0, "Dispara virotes enormes contra tropas y torres.", "Plano: balistas")
maq("ariete", "Ariete", 4, {"tronco": 6, "tabla": 20, "cadena": 2, "lingote_hierro": 6, "cuero": 6}, 240, 4, 400, 0, 2, 800, 500.0, "Golpea portones desde cerca; necesita tropa que lo proteja.", "Plano: ariete")
maq("torre_asedio", "Torre de asedio", 5, {"tabla": 120, "clavo": 200, "lingote_hierro": 20, "cuero": 20, "cuerda": 30}, 600, 6, 0, 0, 0, 2000, 1500.0, "Permite escalar murallas bajo protección.", "Plano: torre de asedio")
maq("escalera_asalto", "Escalera de asalto", 4, {"tabla": 8, "cuerda": 6, "clavo": 20}, 60, 2, 0, 0, 0, 200, 40.0, "Se apoya en la muralla; se sube bajo fuego.", "Plano: asedio básico")
maq("mantlet", "Mantlet (escudo móvil)", 4, {"tabla": 12, "cuero": 4, "clavo": 20, "rueda": 2}, 90, 2, 0, 0, 0, 500, 120.0, "Pared con ruedas que protege de flechas.", "Plano: asedio básico")
maq("lanzapiedras", "Lanzapiedras", 4, {"tabla": 18, "cuerda": 10, "pieza_maquinaria": 2, "cuero": 3}, 150, 2, 120, 60, 12, 400, 120.0, "Versión ligera de la catapulta: dispara más rápido.", "Plano: catapultas")
maq("trabuco", "Trabuco", 5, {"tabla": 70, "cuerda": 35, "pieza_maquinaria": 6, "cadena": 2, "bloque_piedra": 6}, 480, 5, 300, 130, 45, 1400, 800.0, "Contrapeso mediano: alcance y daño superiores a la catapulta.", "Plano: trebuchet")
# Munición de asedio
it("roca_pesada", "Roca pesada", A, 4, {"bloque_piedra": 2}, "mesa_albanil", 20, "albanil", 0, 8.0, {"dano_est": 120}, "Munición para catapultas y trabucos.", stack=5)
it("proyectil_incendiario", "Proyectil incendiario", A, 4, {"barril": 1, "resina": 4, "sebo": 3, "tela_lino": 2}, "mesa_alquimia", 40, "alquimista", 0, 6.0, {"dano_est": 40, "fuego": 25}, "Barril de brea: prende lo que toca.", plano="Plano: fuego de asedio", stack=5)
it("barril_polvora", "Barril de pólvora", A, 3, {"barril": 1, "polvora": 8, "cuerda": 1}, "mesa_alquimia", 40, "alquimista", 0, 10.0, {"dano_puerta": 1800, "mecha": 6}, "Se coloca al pie de una puerta o muro: mecha de 6 segundos y explota.", plano="Plano: pólvora", stack=5, tool="powder")
it("virote_grande", "Virotes grandes", A, 4, {"punta_metal": 4, "tabla": 2, "pluma": 4}, "taller_maquinas", 30, "armero", 0, 1.5, {"dano": 90}, "Munición de balista.", cant=3, stack=20)
it("proyectil_cadena", "Proyectil de cadena", A, 4, {"cadena": 2, "lingote_hierro": 2}, "taller_maquinas", 35, "armero", 0, 5.0, {"dano": 70, "dano_est": 30}, "Barre tropas apiñadas.", plano="Plano: proyectiles especiales", stack=5)
