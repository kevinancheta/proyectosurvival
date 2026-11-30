# Proyecto Survival

Survival 3D multijugador con estética medieval, inspirado en Rust, The Forest y Reign of Kings. Un jugador puede ser el rey y fijar el tributo: el porcentaje de recursos que juntan los demás y van al tesoro del trono.

Mundo abierto de **2 × 2 km** (Reino de Valdoria), fijo e igual en cada partida. Hecho con **Godot 4.2 o superior** (versión estándar, no la ".NET"). Usa el renderizador de compatibilidad, así que corre también en computadoras modestas.

## Cómo abrirlo

1. Bajá Godot 4 desde https://godotengine.org/download (no necesita instalación).
2. Clonás o descargás este repositorio.
3. Abrí Godot, tocá **Importar** y elegí el archivo `project.godot` de esta carpeta.
4. Tocá **Importar y editar** y después **F5** para jugar.

La primera vez Godot tarda un momento en importar el proyecto. Si aparece algún error rojo en la consola de abajo, copialo completo y pasáselo a Claude.

## Controles

| Tecla | Acción |
|---|---|
| WASD o flechas | Moverte |
| Mouse | Mirar |
| Shift | Correr |
| Espacio | Saltar |
| Clic izquierdo (mantenido) | Golpear: talar árboles y picar rocas |
| 1 / 2 o rueda del mouse | Cambiar entre hacha y pico |
| Esc | Soltar el mouse (clic para volver a capturarlo) |

## Recolección

- Apuntá a un árbol o una roca con la mira: aparece "Clic izquierdo: Talar árbol" o "Picar roca".
- **Hacha** para la madera y **pico** para la piedra. Cada uno sirve para lo otro, pero mucho más lento: el texto de la mira avisa cuando llevás la herramienta equivocada.
- Un árbol aguanta 6 golpes de hacha (o 15 de pico), se sacude, cae y suelta 2 a 4 troncos. Queda el tocón.
- Una roca aguanta 4 golpes de pico (o 10 de hacha). Va soltando piedras mientras se rompe y se achica. Rinde 6 piedras en total con cualquiera de las dos herramientas.
- Los troncos y las piedras sueltos se recogen caminando cerca. La mochila está abajo a la izquierda.

## Estructura

- `scenes/main.tscn`: escena principal.
- `scripts/main.gd`: genera el terreno, los árboles y las rocas, y crea al jugador. Las constantes de arriba (tamaño del mundo, cantidad de árboles, altura de las colinas) se pueden cambiar.
- `scripts/tree_factory.gd`: fabrica los árboles (pinos, robles, secos) y arbustos con formas irregulares.
- `scripts/player.gd`: jugador en primera persona, herramientas, golpes y mochila.
- `scripts/tool_factory.gd`: modelos del hacha y el pico que se ven en pantalla.
- `scripts/harvestable.gd`: lógica de cada árbol y roca (golpes, caída, drops).
- `scripts/pickup.gd`: troncos y piedras sueltos en el suelo.
- `scripts/inventory.gd`: la mochila (cuántos objetos de cada tipo).
- `tests/harvest_test.gd`: prueba automática de la recolección. Se corre con `godot --headless --path . -s res://tests/harvest_test.gd`. Los avisos `mesh_get_surface_count` que salen en ese modo son normales (no hay pantalla) y no afectan al juego.
- `scripts/mesh_builder.gd`: arma modelos por código (cajas, cilindros, techos a dos aguas) con colisión.
- `scripts/medieval_factory.gd`: casas con entramado de madera, torres, castillo con sala del trono, antorchas, fogatas, pozo, puestos de mercado, empalizadas, banderas.
- `scripts/settlements.gd`: dónde van la aldea (70, 35), el castillo (125, -130), el camino de tierra y tres puestos de vigilancia.
- `scripts/flicker.gd`: luz de fuego que titila.
- `tests/structures_test.gd`: comprueba que se entra a las casas y al castillo (`godot --headless --path . -s res://tests/structures_test.gd`).
- `scripts/build_catalog.gd`, `scripts/piece.gd`, `scripts/builder.gd`: construcción. El catálogo define las piezas, los niveles y sus costos, `piece.gd` es cada pieza (nivel, vida, mejora) y `builder.gd` el fantasma y la grilla de 3 m.
- `tests/build_test.gd`: prueba de la construcción (`godot --headless --path . -s res://tests/build_test.gd`).
- `scripts/world_map.gd`: el diseño del mundo: regiones, relieve, costa, nieve y densidades de árboles, rocas y pasto por región. Lo usa `main.gd`.
- `tools/preview_map.gd`: dibuja el mapa visto desde arriba.
- `tests/world_test.gd`: prueba el mapa (regiones, relieve, costa, chunks, vegetación): `godot --headless --path . -s res://tests/world_test.gd`.
- `scripts/day_night.gd`: ciclo de día y noche (dura 10 minutos reales por día).

## El mundo (Reino de Valdoria)

Mapa de 2000 × 2000 m. El eje X va al este y el eje Z al sur (el norte es -Z); el centro es (0, 0). Todo el diseño geográfico está en `scripts/world_map.gd` como datos, sin azar.

| Región | Dónde | Carácter |
|---|---|---|
| Cordillera Norte | norte | picos nevados (hasta ~200 m), minas, con un paso de montaña para el camino real en x ≈ 120 |
| Sierras del Borde | bordes este y oeste | cierran el mapa |
| Gran Bosque de Occidente | oeste | bosque denso, colinas |
| Llanuras Reales | centro | capital, aldea, campos, pocos árboles |
| Pinar del Este | este | pinos y robles |
| Tierras Baldías | noreste | mesetas rocosas, muchos minerales, casi sin árboles |
| Marisma de Fenmoor | sureste | llano y bajo, árboles secos |
| Costa Sur | sur | playas al oeste, acantilados al este, mar |

Para ver el mapa desde arriba: `godot --headless --path . -s res://tools/preview_map.gd` (escribe `/tmp/mapa.png` e imprime estadísticas).

El terreno se arma en 400 chunks de 100 m (cuadros de 4 m). `height_at(x, z)` lee una grilla ya calculada con la misma triangulación que la malla, así que coincide exactamente con lo que se pisa. La carga completa tarda unos segundos.

Etapas del mapa: 1. [x] terreno por regiones, montañas, costa, nieve, chunks · 2. [ ] ríos, lagos y puentes · 3. [ ] vegetación y zonas de recursos afinadas por bioma · 4. [ ] capital, muralla, caminos · 5. [ ] castillos secundarios, aldeas, bandidos, ruinas, cuevas · 6. [ ] pulido visual y rendimiento.

## Plan

1. [x] Mundo base: terreno, bosque, jugador y ciclo de día y noche.
2. [x] Recolección: talar árboles, picar rocas, inventario.
3. [x] Construcción estilo Rust: piezas de paja que se mejoran a madera, piedra y metal.
4. [ ] Supervivencia: hambre, sed, frío y enemigos de noche.
5. [ ] Servidor multijugador.
6. [ ] Sistema de rey: trono, tributo, leyes.

## Construcción (tecla 3, martillo) — estilo Rust
- Rueda del mouse o Q: elegir pieza. R: girar. Clic izquierdo: colocarla (siempre de **paja**, se paga al instante).
- Clic derecho apuntando a una pieza: mejorarla al siguiente nivel: paja → madera → piedra → metal.
- Cada nivel se paga con un material: Paja = Palos, Madera = Troncos, Piedra = Piedras, Metal = Mineral.
- Piso y pared (base 8): 8 palos / 7 troncos / 10 piedras / 6 mineral. Puerta y empalizada (base 6), techo (base 8). Fogata (2 troncos + 3 piedras) y cofre (5 troncos) no se mejoran.
- Aguante: paja ×0.5, madera ×1, piedra ×2.5, metal ×4. Hacha o pico rompen la pieza y devuelven la mitad de su costo.
- E: abrir/cerrar puertas y usar el cofre (guarda todo o saca todo).

## Recursos
- Palos: arbustos (1 golpe), árboles finos (2 golpes) y también los árboles normales.
- Troncos: árboles normales. Piedras: rocas. Mineral: las rocas rojizas (pico).

## Árboles realistas (pack de modelos)

- `scripts/pack_trees.gd` carga 5 árboles de `assets/trees/` (abeto, abeto Douglas, pino silvestre, roble y abedul) y los usa en lugar de los pinos y robles hechos por código. El árbol seco y los finos (palos) siguen siendo los de siempre.
- Si faltan los `.glb` de `assets/trees/`, el juego usa los árboles por código y todo funciona igual.
- Cada árbol se dibuja con varios niveles de detalle (cerca / medio / lejos / billboard) en celdas de 128 m (`VEG_CELL` en `main.gd`); las distancias están en `_build_tree_lods`.
- `harvestable.gd` mueve y oculta la instancia en todos los niveles al talar (`lod_refs`).
- Los materiales del pack se corrigen al cargar: sin colores de vértice (teñían los troncos de azul), sin brillo, follaje con recorte de transparencia y aclarado (`TINT_*`).

## Terreno con detalle (shader)

- El suelo ya no es facetado: `main.gd` arma cada chunk con vértices compartidos, normales suaves y, por vértice, el color de la región (`REGION_COL_STEP`) y los pesos de cada capa (`_terrain_weights`: camino, arena, roca, nieve).
- `shaders/terrain.gdshader` mezcla las capas con texturas de detalle (pasto con manchas y zonas secas, tierra con piedritas, arena con ondas, roca proyectada desde tres ejes, nieve) y agrega relieve fino. Las dos texturas de ruido las genera `scripts/terrain_material.gd`, sin archivos de imagen.
- Para ajustar el look: los colores de cada capa están al principio de `fragment()` en el shader y la fuerza del relieve en `bump_grass` / `bump_rock`.
- La colisión y `height_at` no cambian: la malla usa la misma diagonal que antes.

## Casas de troncos y paja

- `make_cabin` (en `medieval_factory.gd`) arma las casas de la aldea: paredes de troncos horizontales de verdad (se entrelazan en las esquinas), base de piedra, techo de paja a dos aguas, hastiales de tablones, puerta abierta con herrajes, ventanas con postigos, chimenea de piedra, banco y pila de leña. Con `upper = true` es más alta y tiene una ventanita de altillo. `make_house` (entramado y revoque) sigue disponible.
- `make_palisade` ahora arma estacas de troncos con la punta tallada y travesaños.
- `MeshBuilder` aprendió a marcar cada cara con un material (`K_WOOD`, `K_THATCH`, `K_PLANKS`, `K_STONE`) y tiene `log_x` (tronco redondo) y `stake` (estaca con punta). Las estructuras que no usan materiales (el castillo, las torres) siguen con colores lisos como antes.
- `shaders/building.gdshader` dibuja esos materiales con texturas generadas por código (veta de madera, hebras de paja, juntas de tablones, piedras con mortero, anillos en las testas).

## Casas: alquiler, puertas y candado (etapa 1)

Las 7 casas de la aldea empiezan **libres y con la puerta abierta**, para que cualquiera las recorra.

- **Cartel de alquiler** junto a cada puerta: `[E]` alquila (50 monedas, 7 días de juego), renueva el alquiler o repone la puerta si la rompieron (20 troncos). Una casa por persona. Al vencer, la casa vuelve a ser libre.
- **Puerta con bisagras** (`scripts/door.gd`): `[E]` abre y cierra. Al alquilar, la casa recibe un **candado antiguo** de hierro, la puerta queda cerrada y te dan la **llave** (`Llave de la casa N`). El inquilino cierra con `[E]` y queda trabada.
- **Para entrar a una casa ajena**: las puertas son **muy duras**: tienen 3000 de vida y el **hacha** (15 de daño) tarda unos 200 golpes, casi 2 minutos seguidos; el pico (5) mucho más. La **ganzúa** (mantener `[E]` unos 15 s mirando la puerta, con 6 % por segundo de que se rompa) abre la cerradura sin romperla. Las puertas de casas libres no se rompen.
- `scripts/property_manager.gd` guarda todo el estado (quién alquila, hasta cuándo, llaves). Está pensado para que más adelante estas funciones pasen a ser pedidos al servidor.
- El jugador arranca con 120 monedas y 3 ganzúas **solo para probar** (`_spawn_player` en `main.gd`).
- Prueba automática: `godot --headless --path . -s res://tests/door_test.gd`.
- Falta (próximas etapas): explosivos, que el dueño se entere del intento de entrada, qué se pierde al raidear, y moneda real.

## Barril de pólvora y aviso al dueño (etapa 2 de las casas)

- **Barril de pólvora** (`scripts/explosive.gd`): mirás al lugar (por ejemplo, el pie de una puerta ajena) y apretás **G**. Tiene una mecha de 6 segundos. Al explotar le hace hasta 1800 de daño a la puerta (tiene 3000; el daño baja con la distancia, y desde unos 4,5 m ya no llega), empuja a quien esté cerca y revuelve los objetos sueltos. Con **E** se apaga la mecha y recuperás el barril. Las puertas de casas libres no sufren daño. Arrancás con 3 barriles **solo para probar** (`main.gd`).
- **Aviso al dueño** (`PropertyManager.report_intrusion`): cuando alguien golpea con el hacha, usa ganzúa o explota algo en la puerta de una casa alquilada, el inquilino recibe un aviso (como mucho uno cada 20 segundos por casa). El dueño no se avisa a sí mismo. La señal `intrusion` queda lista para cuando haya servidor.
- Prueba automática: `godot --headless --path . -s res://tests/explosive_test.gd`.
- Falta: sonido de la explosión y de los golpes (no hay audio en el proyecto), cómo se consigue la pólvora de verdad (hoy solo el kit de prueba) y qué se pierde al raidear.
