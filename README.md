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
- `scripts/water_map.gd`: el agua del mundo como datos: ríos, lagos y sitios de puentes. WorldMap la usa para excavar el terreno.
- `scripts/water_builder.gd`: dibuja las superficies de agua y arma los puentes (piedra y madera, con colisión).
- `scripts/kingdoms.gd`: los seis reinos como datos (sede, minerales, materiales y animales). `WorldMap.kingdom_at(x, z)` dice de qué reino es un punto.
- `tests/kingdoms_test.gd`: prueba los reinos y el reparto del mineral: `godot --headless --path . -s res://tests/kingdoms_test.gd`.
- `tests/water_test.gd`: prueba el agua (ríos hasta el mar, orillas, vegetación, puentes que se cruzan caminando): `godot --headless --path . -s res://tests/water_test.gd`.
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

Etapas del mapa: 1. [x] terreno por regiones, montañas, costa, nieve, chunks · 2. [x] ríos, lagos y puentes · 3. [x] seis reinos con bioma, materiales y animales propios (los animales son solo datos por ahora) · 4. [ ] capital, muralla, caminos · 5. [ ] castillos secundarios, aldeas, bandidos, ruinas, cuevas · 6. [ ] pulido visual y rendimiento.

### Agua (etapa 2)

| Agua | Dónde | Notas |
|---|---|---|
| Río Valdor | nace en el Lago Boreal (al pie de las montañas, al norte), pasa junto a la capital y baja al mar | el río grande y navegable: 28 a 48 m de ancho y 3,2 m de calado, pensado para barcos en el futuro; 1 puente de piedra y 1 de madera |
| Río Hojarasca | nace en el Lago Espejo (Gran Bosque), baja al mar por el oeste | 1 puente de madera |
| Arroyo Claro | nace en el Lago del Rey (Llanuras), baja al mar | 1 pasarela de madera |
| Charcas de Fenmoor | marisma del sureste | 4 charcas poco profundas |

- **La capital es una isla:** el Foso de la Capital (anillo de agua de 20 m de ancho) rodea el castillo y se junta con el Valdor. Un muro de piedra con colisión en el borde interior del foso impide entrar vadeando; **el único acceso es el Puente de la Capital**, al sur, por donde llega el camino desde la aldea.
- **Los barcos del futuro:** el Valdor es navegable desde el Lago Boreal (el puerto del norte, al pie de la escarpa de la cordillera) hasta el mar. Más al norte el terreno sube 35 m en menos de 100 m, demasiado para un río navegable, así que el camino a la Nieve sale de ese puerto por tierra.
- Los ríos bajan siempre y desembocan en el mar. Se pueden vadear (cauce de 1,4 a 1,8 m, sin colisión en el agua); los puentes tienen colisión y se cruzan caminando.
- No crecen árboles ni pasto dentro del agua ni en las rampas de los puentes; las rocas sí pueden asomar en la orilla.
- El agua se define en `water_map.gd` (`RIVERS`, `LAKES`, `BRIDGES`): para mover o agregar uno basta con editar esos datos.
- En el mapa de `tools/preview_map.gd` el agua sale en azul y los puentes en rojo.
- Pendiente de esta etapa: nadar y la velocidad dentro del agua.

**Nombres del agua** (se editan en `scripts/water_map.gd`):
- Ríos: Río Valdor, Río Hojarasca, Arroyo Claro.
- Lagos y charcas: Lago Boreal (nace el Valdor), Foso de la Capital (anillo de agua alrededor del castillo), Lago Espejo (nace el Hojarasca, Gran Bosque), Lago del Rey (nace el Arroyo Claro, Llanuras Reales) y 4 Charcas de Fenmoor (marisma).
- Puentes: Puente de la Capital (piedra, único acceso a la isla), Puente del Rey (piedra, Valdor), Puente de los Molinos (madera, Valdor), Pasarela del Claro (madera, Arroyo Claro) y Puente del Bosque (madera, Hojarasca).
- Regiones (de la etapa 1): Cordillera Norte, Sierras del Borde, Gran Bosque de Occidente, Llanuras Reales, Pinar del Este, Tierras Baldías, Marisma de Fenmoor y Costa Sur.

### Los seis reinos (etapa 3)

El rey vive en la capital de la Corona. Los otros cinco reinos le pagan tributo y pueden rebelarse para derrocarlo (el sistema de rey y tributo es de una etapa posterior; el mapa ya sabe de qué reino es cada lugar).

| Reino | Dónde | Minerales | Otros materiales | Animales (datos para la etapa de supervivencia) |
|---|---|---|---|---|
| Corona (capital) | Llanuras Reales y costa sur | Hierro (poco) | Trigo, lino, arcilla, piedra de cantera | Oveja, vaca, caballo, gallina |
| Nieve | Cordillera Norte | Hierro, Plata | Piedra dura, pieles | Lobo, oso, alce, cabra de montaña, zorro |
| Bosque | Gran Bosque de Occidente y sierras del oeste | ninguno | Madera de roble y abedul, resina, hierbas | Ciervo, jabalí, conejo, zorro, lobo del bosque |
| Pinar | Pinar del Este y sierras del este | Cobre | Madera de pino, brea | Oso, lince, alce, lobo |
| Baldías | Tierras Baldías (noreste) | Oro, Carbón, Azufre | Piedra roja | Buitre, serpiente, escorpión, chacal |
| Pantano | Marisma de Fenmoor y costa del sureste | Estaño | Turba, juncos, hierbas raras | Cocodrilo, serpiente, rana, jabalí de pantano |

- Las rocas con veta llevan el mineral de su reino y cambian de color (hierro rojizo, plata clara, carbón oscuro, oro y azufre amarillos...). La Nieve y las Baldías son las más ricas.
- El nivel Metal de la construcción ahora se paga con **Hierro**, que solo hay en la Nieve y (poco) en la Corona: hay que viajar o comerciar.
- Las sedes de los castillos de cada reino están definidas en `scripts/kingdoms.gd` (`seat`); el de la Corona ya existe, los demás se construyen en la etapa 5.
- Todo se edita en `scripts/kingdoms.gd`.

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
- Cada nivel se paga con un material: Paja = Palos, Madera = Troncos, Piedra = Piedras, Metal = Hierro.
- Piso y pared (base 8): 8 palos / 7 troncos / 10 piedras / 6 mineral. Puerta y empalizada (base 6), techo (base 8). Fogata (2 troncos + 3 piedras) y cofre (5 troncos) no se mejoran.
- Aguante: paja ×0.5, madera ×1, piedra ×2.5, metal ×4. Hacha o pico rompen la pieza y devuelven la mitad de su costo.
- E: abrir/cerrar puertas y usar el cofre (guarda todo o saca todo).

## Recursos
- Palos: arbustos (1 golpe), árboles finos (2 golpes) y también los árboles normales.
- Troncos: árboles normales. Piedras: rocas. Minerales: las rocas con veta (pico). El tipo depende del reino: Hierro, Plata, Cobre, Oro, Carbón, Azufre y Estaño (ver Reinos).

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
