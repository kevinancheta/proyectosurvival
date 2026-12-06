# -*- coding: utf-8 -*-
"""Registro de avance: etapas de implementación del sistema de crafteo.
estado: "hecho", "en curso" o "pendiente".  Se actualiza a mano a medida que se termina cada etapa y se vuelve a correr generar.py."""

ETAPAS_IMPL = [
    ("E0", "Diseño y catálogo", "Documento de diseño, catálogo completo (objetos, materiales, recetas, estaciones, etapas), generador de datos y Resources de Godot.",
     "El generador valida el catálogo (materiales y estaciones existen, sin ciclos de recetas) y genera los Resources.", "hecho"),
    ("E1", "Datos en Resources + registro + mochila de casilleros", "ItemData, RecipeData, StationData y un registro (Items) que los carga. ItemDB pasa a leer del registro. La mochila guarda casilleros reales (objeto, cantidad, calidad, durabilidad) y mantiene la API vieja (add, remove, get_count).",
     "tests/crafting_data_test.gd (los .tres cargan, ids únicos, referencias válidas) y tests/inventory_test.gd (apilar, dividir, mover, tirar). Todos los tests viejos siguen pasando.", "hecho"),
    ("E2", "Acciones de la mochila: tirar, dividir, mover, equipar", "Interfaz con mouse: arrastrar y soltar, doble clic para equipar, menú contextual (Equipar, Dividir…, Tirar 1, Tirar todo), barra rápida de 6 casilleros con teclas 1 a 6, Q para tirar. Lo que se tira aparece en el suelo y se puede recoger. El barril de pólvora y la ganzúa hay que equiparlos para usarlos.",
     "tests/inventory_test.gd (acciones) y tests/inventory_ui_test.gd (la interfaz responde a cada acción).", "hecho"),
    ("E3", "Durabilidad y estadísticas de herramientas", "Las herramientas se gastan y se rompen. Velocidad, daño y eficiencia salen del objeto equipado (hacha de piedra vs hierro). Reparación.",
     "Test de desgaste, ruptura y rendimiento por material.", "pendiente"),
    ("E4", "Crafteo a mano", "Motor de fabricación (verificar materiales, descontar, tiempo con barra de progreso, entregar). Panel «Fabricar» al lado de la mochila. Fibra vegetal que sueltan los arbustos. 11 recetas sin estación activas: cuerda, hacha de piedra, hacha de mano, pico de piedra, martillo, mazo, garrote, lanza, jabalinas, cerca y cama de paja.",
     "tests/crafting_test.gd: fabricar, materiales insuficientes, mochila llena, cancelar.", "hecho"),
    ("E5", "Estaciones de trabajo", "Fogata, mesa de trabajo, horno de arcilla, banco de carpintero... como piezas del sistema de construcción. El menú de crafteo muestra las recetas de la estación cercana.",
     "Test de cercanía de estación y de recetas por estación.", "pendiente"),
    ("E6", "Progresión y planos", "Etapas tecnológicas con hitos, planos que se aprenden (hallazgos, maestros artesanos), recetas bloqueadas.", "Test de desbloqueo.", "pendiente"),
    ("E7", "Calidad y profesiones", "Cinco calidades, experiencia por profesión, bonificaciones.", "Test de cálculo de calidad y de experiencia.", "pendiente"),
    ("E8", "Armas y armaduras", "Estadísticas de combate, tipos de daño, penalización de movimiento, escudos. Requiere el sistema de combate.", "Tests de daño y protección.", "pendiente"),
    ("E9", "Ropa, equipamiento y personalización", "Casilleros de cuerpo, abrigo, estatus social, tintes y colores.", "Test de equipamiento y abrigo.", "pendiente"),
    ("E10", "Transporte", "Carretas tiradas por caballos, carga, arneses.", "Test de carga y tracción.", "pendiente"),
    ("E11", "Agricultura, ganadería, cocina y medicina", "Cultivos, corrales, comida, conservas, vendas y remedios.", "Tests de cultivo y cocina.", "pendiente"),
    ("E12", "Máquinas de guerra y asedio", "Catapultas, trebuchet, ariete, torres. Tripulación de varios jugadores.", "Tests de montaje y daño a estructuras.", "pendiente"),
    ("E13", "Economía y comercio", "Precios, comerciantes NPC, mercados, impuestos del reino sobre ventas.", "Tests de precios.", "pendiente"),
]
