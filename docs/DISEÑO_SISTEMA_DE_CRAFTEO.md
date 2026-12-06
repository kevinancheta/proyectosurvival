# DISEÑO SISTEMA DE CRAFTEO

> **Survival medieval · mundo de reinos.** Documento de diseño del sistema de crafteo, fabricación, inventario y economía de objetos.
> Se genera con `python tools/catalogo/generar.py` a partir de los datos de `tools/catalogo/datos_*.py`: **ese es el único lugar donde se cambian los números**. El mismo comando escribe los Resources de Godot (`data/`), así el documento y el juego nunca se contradicen.

**Cómo leer este documento:** la sección 1 resume el sistema; la 2 analiza lo que ya existe en el proyecto; la 3 y la 4 fijan la arquitectura y los datos; de la 5 a la 11 está el catálogo y las reglas; la 12 describe las acciones de la mochila (tirar, dividir, equipar) y la 13 el plan por etapas con su registro de avance.

## Índice

1. Resumen y principios
2. Análisis del proyecto actual
3. Arquitectura técnica para Godot
4. Modelo de datos
5. Progresión tecnológica
6. Estaciones de trabajo
7. Materiales y recursos
8. Catálogo de objetos (categorías A a K)
9. Recetas por estación
10. Dependencias entre objetos
11. Calidad y personalización
12. Economía y profesiones
13. Mochila: tirar, dividir, mover y equipar
14. Plan de implementación por etapas y registro de avance
15. Decisiones abiertas y cambios

## 1. Resumen y principios

El jugador empieza sin nada y progresa recolectando, fabricando, construyendo, comerciando y desarrollando tecnología, desde un hacha de piedra hasta castillos, ejércitos y máquinas de asedio. Este documento define **qué se puede fabricar, con qué, dónde, en cuánto tiempo y en qué orden se desbloquea**, y cómo se guarda cada objeto en la mochila.

| Cifras del catálogo |  |
|---|---|
| Objetos y materiales | 231 |
| Recetas | 201 |
| Estaciones de trabajo | 20 |
| Planos distintos | 20 |
| Profesiones | 9 |
| Etapas tecnológicas | 5 |
| Recetas activas hoy en el juego | 11 |

### Principios de diseño

- **Profundidad con utilidad real.** Cada objeto existe porque resuelve algo: talar, minar, pelear, abrigar, transportar, construir o comerciar. No hay objetos de relleno.
- **Todo es dato.** Un objeto, una receta o una estación es un archivo `.tres` (Resource de Godot). Agregar uno nuevo no requiere tocar código.
- **Una sola fuente de verdad.** Los números viven en `tools/catalogo/datos_*.py`; el documento y los Resources se generan de ahí.
- **No se duplica lo que ya existe.** El sistema reutiliza la mochila, el HUD, el jugador, la construcción, las puertas y las recetas de mejora que ya están en el proyecto (sección 2).
- **Progresión por etapas y por conocimiento.** Las etapas no son un reloj: se avanzan con hitos (sección 5). Además hay planos, maestros artesanos y estaciones que se desbloquean aparte.
- **Preparado para servidor.** Toda acción (mover, dividir, tirar, equipar, fabricar) pasa por funciones únicas que luego pueden volverse pedidos al servidor, igual que el sistema de casas.
- **Equilibrio ajustable.** Los valores son orientativos: se cambian en un solo lugar y se regeneran.

## 2. Análisis del proyecto actual

Revisión del repositorio antes de diseñar, como pide el requisito de no duplicar sistemas. Motor: **Godot 4.2+** con el renderizador de compatibilidad; las pruebas corren sin pantalla (`godot --headless -s res://tests/...`).

| Sistema actual | Archivo(s) | Qué hace hoy | Qué se hace con él |
|---|---|---|---|
| Mochila | `scripts/inventory.gd` | Un diccionario nombre→cantidad (`add`, `remove`, `get_count`, señal `changed`). **No tiene casilleros reales**: no se puede dividir un stack, ni tirar uno, ni equipar un objeto concreto. | Se reescribe con casilleros reales (objeto, cantidad, calidad, durabilidad) **conservando la API vieja**, así nada de lo existente se rompe. |
| Datos de objetos | `scripts/item_db.gd` | Tabla constante con ícono, tamaño de stack, color y descripción de unos 15 objetos, y la lista de herramientas. | Pasa a ser una **fachada** que lee del nuevo registro de Resources. Las funciones `info()`, `icon()`, etc. siguen existiendo. |
| Interfaz de mochila | `scripts/hud.gd` | Dibuja casilleros derivados del diccionario, barra de 3 herramientas, mensajes y puntería. Sin acciones con el mouse. | Se amplía: arrastrar, menú contextual, barra rápida de 6 casilleros y panel de crafteo. |
| Jugador y herramientas | `scripts/player.gd`, `scripts/tool_factory.gd` | Herramientas fijas (hacha, pico, martillo, barril de pólvora, ganzúa) elegidas con 1–5; el golpe llama a `take_hit(posición, herramienta)`. | La herramienta activa pasa a salir del **objeto equipado** (`tool_id`). Se mantienen los modelos en mano y el protocolo `get_prompt/interact/take_hit`. |
| Recolección | `scripts/harvestable.gd`, `scripts/pickup.gd` | Árboles, rocas y vetas sueltan objetos (`Tronco`, `Palo`, `Piedra`, minerales). Los objetos sueltos del suelo son cuerpos físicos que se recogen con E. | Se reutiliza `pickup.gd` para **tirar objetos** de la mochila. Se agrega Fibra vegetal a los arbustos. |
| Construcción | `scripts/builder.gd`, `scripts/build_catalog.gd`, `scripts/piece.gd` | Piezas (piso, pared, puerta, techo, empalizada, fogata, cofre) con niveles paja→madera→piedra→metal; costos en `Palo`, `Tronco`, `Piedra`, `Hierro`; mejora y reparación. | Las **estaciones de trabajo** se construyen como piezas nuevas de este catálogo. Los costos y las mejoras actuales no cambian. |
| Casas y puertas | `scripts/door.gd`, `scripts/property_manager.gd`, `scripts/rent_sign.gd`, `scripts/explosive.gd` | Alquiler con llave, candado, ganzúa, hacha y barril de pólvora. Usan `Moneda`, `Ganzúa`, `Barril de pólvora` y `Llave de la casa N`. | Esos objetos se registran en el catálogo (`moneda`, `ganzua`, `barril_polvora`) y `llave_casa` queda como objeto especial. Todo sigue funcionando. |
| Reinos y tributo | `scripts/kingdoms.gd` | Sistema de reinos con rey y tributo sobre lo recolectado. | No se toca. La economía de este documento (sección 12) se apoya en él para los impuestos de mercado. |
| Íconos y modelos | `assets/icons/*.png`, `assets/objects/*.glb` | Íconos PNG de 128 px con contorno oscuro y modelos de objetos sueltos. | Cada objeto del catálogo declara el nombre de su ícono; si falta el archivo, se dibuja un círculo de color (ya existe ese respaldo). |
| Pruebas | `tests/*.gd` | Ocho pruebas sin pantalla (mundo, recolección, construcción, estructuras, puertas, explosivos, reinos, agua). | Cada etapa nueva suma sus pruebas y **todas las viejas deben seguir pasando**. |

**Lo que falta y este diseño agrega:** casilleros reales con acciones, objetos como datos, recetas y estaciones, durabilidad, calidad, progresión por planos y economía de objetos.

**Reglas para no duplicar:**

- No se crea otra mochila ni otro sistema de interfaz: se amplía `inventory.gd` y `hud.gd`.
- No se crea otro sistema de construcción: las estaciones son piezas de `build_catalog.gd`.
- No se crea otro sistema de objetos sueltos: se usa `pickup.gd`.
- Los nombres viejos de objetos (`Tronco`, `Piedra`, `Hierro`...) siguen funcionando: el registro los traduce a identificadores nuevos (`tronco`, `piedra`, `hierro`).
- Las herramientas hoy infinitas (hacha, pico, martillo) pasan a ser objetos reales **sin cambiar cómo se juega**: el jugador arranca con las tres de piedra.

## 3. Arquitectura técnica para Godot

Separación pedida por el requisito: datos, recetas, estaciones, inventario, interfaz, progresión, durabilidad, equipamiento, modelos e íconos. Sin `class_name` globales (el proyecto usa `preload`), para que funcione igual en cualquier versión de Godot 4.

```
res://
├─ data/
│  ├─ items/       un .tres por objeto (ItemData)
│  ├─ recipes/     un .tres por receta (RecipeData)
│  ├─ stations/    un .tres por estación (StationData)
│  └─ tech/        un .tres por etapa tecnológica (TechStage)
├─ scripts/crafting/
│  ├─ item_data.gd, recipe_data.gd, station_data.gd, tech_stage.gd   (los Resources)
│  ├─ items.gd              registro: carga data/, busca por id o nombre viejo, valida
│  ├─ crafting_service.gd   motor de fabricación (verifica, descuenta, entrega)
│  └─ crafting_panel.gd     panel de crafteo de la interfaz
├─ scripts/inventory.gd     mochila con casilleros reales (API vieja conservada)
├─ scripts/item_db.gd       fachada sobre el registro (compatibilidad)
├─ scripts/hud.gd           interfaz: mochila, barra rápida, panel de crafteo
├─ assets/icons/            íconos PNG
└─ tools/catalogo/          fuente única de datos y generador (Python)
```

### Capas y responsabilidades

| Capa | Responsabilidad | No debe hacer |
|---|---|---|
| Datos (`data/*.tres`) | Describir objetos, recetas, estaciones y etapas. | Contener lógica. |
| Registro `Items` | Cargar los datos una vez, buscar por id o por nombre viejo, resolver alias, validar referencias. | Conocer la interfaz o el jugador. |
| Mochila `Inventory` | Guardar casilleros y aplicar operaciones: agregar, quitar, mover, dividir, tirar, equipar. Emitir `changed`. | Dibujar ni crear objetos en el mundo (avisa con una señal). |
| Servicio de crafteo | Dado un jugador, una receta y una estación: decir si se puede, descontar materiales, entregar el resultado con su calidad. | Dibujar la interfaz. |
| Interfaz (`hud.gd`, panel) | Mostrar y capturar entradas; llamar a la mochila y al servicio. | Cambiar datos directamente. |
| Jugador | Leer el objeto equipado para saber qué herramienta/arma está activa, y gastarle durabilidad. | Saber de recetas. |

**Flujo de una fabricación:** `Interfaz` → `CraftingService.puede(receta)` → `CraftingService.empezar(receta)` (barra de progreso) → al terminar `Inventory.quitar(materiales)` + `Inventory.agregar(resultado, calidad)`. Si no hay lugar, el resultado se tira al suelo junto al jugador.

**Compatibilidad hacia atrás:** `Inventory.add("Tronco", 3)` sigue funcionando; el registro traduce `"Tronco"` a `tronco`. Los objetos dinámicos como `Llave de la casa 3` (uno por casa) no están en el catálogo: se guardan con su nombre como identificador y `ItemDB` les da una ficha propia.

**Servidor:** las operaciones de mochila y de fabricación son funciones con parámetros simples (ids, índices, cantidades), pensadas para convertirse en RPC con autoridad del servidor. La interfaz nunca modifica la mochila por su cuenta.

**Herramienta de datos:** `python tools/catalogo/generar.py` valida el catálogo (todo material existe, toda estación existe, no hay ciclos de recetas) y reescribe los `.tres`. Los `.tres` también se pueden editar a mano en el editor de Godot; si se regeneran se pierden esas ediciones, por eso los números se cambian en los `datos_*.py`.

## 4. Modelo de datos

### ItemData (`data/items/<id>.tres`)

| Campo | Tipo | Para qué sirve |
|---|---|---|
| `id` | StringName | Identificador único, sin tildes (`hacha_piedra`). |
| `display_name` | String | Nombre que ve el jugador. |
| `description` | String | Texto de ayuda. |
| `category` | String | herramienta, arma_cc, arma_dist, municion, armadura, escudo, ropa, material, comida, supervivencia, vehiculo, mobiliario, agricultura, maquina, pieza, moneda. |
| `tier` | int | Etapa tecnológica (1 a 5). |
| `stack` | int | Cuántos caben en un casillero (1 = no se apila). |
| `weight` | float | Kilos por unidad. |
| `value` | int | Valor base en monedas (se calcula de la receta). |
| `durability` | int | Usos antes de romperse (0 = no se gasta). |
| `repairable` | bool | Si se puede reparar. |
| `icon` | String | Nombre del PNG en `assets/icons`. |
| `model` | String | Modelo 3D (vacío = genérico). |
| `tool_id` | String | Acción que habilita al equiparlo (`axe`, `pickaxe`, `hammer`, `powder`, `lockpick`, `melee`, `ranged`...). |
| `slot` | String | Dónde se equipa: mano, cabeza, torso, piernas, pies, manos, hombros, espalda, cintura, escudo. |
| `stats` | Dictionary | Estadísticas propias del tipo (daño, alcance, protección, abrigo, capacidad...). |
| `legacy_names` | PackedStringArray | Nombres que usaba el juego antes. |
| `blueprint` | String | Plano necesario para fabricarlo. |
| `implemented` | bool | Si el juego ya sabe usarlo. |

### RecipeData (`data/recipes/r_<id>.tres`)

| Campo | Tipo | Para qué sirve |
|---|---|---|
| `id`, `result`, `result_count` | StringName / int | Qué se obtiene y cuántos. |
| `materials` | Dictionary | id de objeto → cantidad. |
| `station` | StringName | Estación requerida (vacío = a mano). |
| `time` | float | Segundos de fabricación. |
| `tier` | int | Etapa tecnológica. |
| `profession`, `skill_min` | String / int | Profesión que gana experiencia y nivel mínimo. |
| `unlock`, `blueprint` | String | `auto` o `plano` y el nombre del plano. |
| `enabled` | bool | Si la receta ya está activa en el juego. |

### StationData (`data/stations/<id>.tres`) y TechStage (`data/tech/etapa_N.tres`)

La estación guarda `display_name`, `description`, `tier`, `build_cost` (para construirla), `requires_near` (otras estaciones que deben estar cerca; el yunque pide la fragua) y `enabled`. La etapa guarda su número, nombre y descripción.

### Casillero de la mochila (en memoria y en el guardado futuro)

```
{ "id": "hacha_hierro", "count": 1, "quality": 2, "durability": 187 }
```
`quality` va de 0 (rudimentaria) a 4 (excepcional); `durability` vale -1 si el objeto no se gasta. Dos casilleros solo se fusionan si tienen el mismo `id`, la misma calidad y el mismo desgaste.

## 5. Progresión tecnológica

| Etapa | Nombre | Qué se desbloquea | Hito para entrar |
|---|---|---|---|
| 1 | Supervivencia primitiva | Herramientas de piedra, armas improvisadas, ropa básica, refugios sencillos, fogatas. | Se empieza aquí. |
| 2 | Edad de la madera | Herramientas mejoradas, arcos, escudos de madera, construcciones de madera, carretas básicas. | Construir una mesa de trabajo y fabricar tablas. |
| 3 | Edad del hierro | Herramientas de hierro, espadas, armaduras, herrería, construcciones reforzadas. | Fundir el primer lingote de cobre en un horno de arcilla y construir un horno de fundición. |
| 4 | Edad del acero | Armas superiores, armaduras pesadas, máquinas de asedio, carretas militares, fortificaciones avanzadas. | Producir el primer lingote de acero en un horno de acero (requiere el plano). |
| 5 | Desarrollo feudal | Castillos, murallas, torres, ejércitos, máquinas de guerra, infraestructura de reino. | Fundar o conquistar un castillo y tener un taller de máquinas. |

**Cómo se desbloquea una receta.** Una receta se puede usar cuando se cumplen **todas** estas condiciones:

- El jugador alcanzó la etapa de la receta (por hitos) **o** la aprendió por otro medio.
- Si la receta tiene plano (📜 en las tablas), el jugador **aprendió ese plano**.
- Tiene cerca la estación requerida (y su acompañante, como la fragua para el yunque).
- Su nivel en la profesión alcanza el mínimo de la receta, si lo tiene.
- Tiene los materiales en la mochila.

**Planos y conocimiento.** Los planos son objetos especiales que se aprenden: se hallan en ruinas, fortalezas y campamentos de bandidos, los venden maestros artesanos NPC por monedas, o los enseña otro jugador de la profesión. Una vez aprendidos no se pierden. Planos del catálogo:

| Plano | Permite fabricar |
|---|---|
| Plano: acero | Hacha de acero, Lingote de acero, Pico de acero |
| Plano: ariete | Ariete |
| Plano: armaduras de placas | Armadura completa de placas, Grebas metálicas, Guanteletes, Yelmo cerrado |
| Plano: armas de asta | Alabarda |
| Plano: armas pesadas | Hacha de dos manos, Martillo pesado |
| Plano: asedio básico | Escalera de asalto, Mantlet (escudo móvil) |
| Plano: balistas | Balista |
| Plano: ballestas | Ballesta pesada |
| Plano: carretas militares | Carreta blindada, Carreta de carga pesada, Carro de guerra |
| Plano: catapultas | Catapulta pequeña, Lanzapiedras |
| Plano: catapultas pesadas | Catapulta pesada |
| Plano: cerrajería | Ganzúa |
| Plano: escudos de torre | Escudo grande de guerra |
| Plano: espadas de acero | Espada bastarda, Mandoble |
| Plano: fuego de asedio | Proyectil incendiario |
| Plano: proyectiles especiales | Proyectil de cadena |
| Plano: pólvora | Barril de pólvora, Pólvora |
| Plano: sastrería noble | Ropa de noble |
| Plano: torre de asedio | Torre de asedio |
| Plano: trebuchet | Trabuco, Trebuchet |

## 6. Estaciones de trabajo

Las estaciones se construyen como piezas con el martillo, igual que la fogata y el cofre actuales. Algunas necesitan otra estación **cerca** (el yunque no funciona sin la fragua). La fabricación solo se ofrece estando a pocos metros de la estación.

| Estación | Etapa | Para qué sirve | Costo de construcción | Requiere cerca | Recetas |
|---|---|---|---|---|---|
| Fogata | 1 | Cocina, hace carbón vegetal y da calor. | 3 Tronco, 4 Piedra | — | 3 |
| Mesa de trabajo | 1 | Carpintería básica: mangos, herramientas simples, tablas a mano. | 6 Tronco, 4 Palo | — | 20 |
| Horno de arcilla | 2 | Cuece ladrillos y funde cobre y estaño. | 15 Arcilla, 10 Piedra | — | 5 |
| Banco de carpintero | 2 | Aserrar tablas, ruedas, arcos y mobiliario. | 10 Tabla, 12 Clavo, 4 Tronco | — | 15 |
| Telar | 2 | Teje lino y lana en telas. | 8 Tabla, 6 Cuerda, 6 Palo | — | 2 |
| Curtiduría | 2 | Curte pieles en cuero. | 6 Tabla, 4 Cuerda, 4 Sal | — | 1 |
| Mesa de sastre | 2 | Corta y cose ropa y telas. | 8 Tabla, 4 Hilo de lino | — | 37 |
| Mesa de albañil | 2 | Talla piedra, mezcla mortero. | 12 Piedra, 4 Tabla | — | 3 |
| Horno de pan | 2 | Hornea pan y tartas. | 20 Ladrillo, 6 Arcilla | — | 1 |
| Cocina | 2 | Hornea, hierve y conserva alimentos. | 12 Ladrillo, 4 Tabla, 6 Piedra | Fogata | 2 |
| Secadero | 2 | Seca carne, pescado y hierbas. | 6 Tabla, 4 Cuerda | — | 2 |
| Horno de fundición | 3 | Funde hierro, plata y oro en lingotes. | 30 Ladrillo, 20 Piedra, 6 Carbón | — | 4 |
| Fragua | 3 | Calienta el metal para forjarlo. | 20 Ladrillo, 10 Piedra, 4 Tabla | — | 0 |
| Yunque | 3 | Se usa junto a la fragua para forjar herramientas, armas y piezas. | 8 Lingote de hierro, 2 Tronco | Fragua | 37 |
| Mesa de alquimia | 3 | Pólvora, ungüentos y remedios. | 8 Tabla, 2 Lingote de cobre, 6 Arena | — | 9 |
| Mesa de armero | 3 | Arma y ajusta armaduras y armas de calidad. | 10 Tabla, 4 Lingote de hierro, 4 Cuero curtido | Yunque | 15 |
| Horno de acero | 4 | Convierte lingotes de hierro en acero (crisol). | 40 Ladrillo, 10 Lingote de hierro, 12 Carbón | — | 1 |
| Taller de máquinas | 4 | Construye máquinas de guerra y de asedio. | 40 Tabla, 60 Clavo, 12 Lingote de hierro, 20 Cuerda | — | 13 |
| Taller de carretas | 3 | Carretas, ruedas, ejes y arneses. | 20 Tabla, 30 Clavo, 6 Lingote de hierro | — | 8 |
| Corral de trabajo | 2 | Cría y ordeñe de animales, gallinero. | 10 Tabla, 20 Palo, 6 Cuerda | — | 2 |

*Sin estación («a mano»):* 21 recetas, fabricables desde la mochila.

### Cadena de estaciones

Cada flecha significa «hace falta esa estación para fabricar un material que se necesita para construir la siguiente».

```mermaid
graph LR
  curtiduria["Curtiduría"] --> mesa_armero["Mesa de armero"]
  fogata["Fogata"] --> cocina["Cocina"]
  fragua["Fragua"] --> yunque["Yunque"]
  horno_arcilla["Horno de arcilla"] --> cocina["Cocina"]
  horno_arcilla["Horno de arcilla"] --> fragua["Fragua"]
  horno_arcilla["Horno de arcilla"] --> horno_acero["Horno de acero"]
  horno_arcilla["Horno de arcilla"] --> horno_fundicion["Horno de fundición"]
  horno_arcilla["Horno de arcilla"] --> horno_pan["Horno de pan"]
  horno_arcilla["Horno de arcilla"] --> mesa_alquimia["Mesa de alquimia"]
  horno_fundicion["Horno de fundición"] --> carretero["Taller de carretas"]
  horno_fundicion["Horno de fundición"] --> horno_acero["Horno de acero"]
  horno_fundicion["Horno de fundición"] --> mesa_armero["Mesa de armero"]
  horno_fundicion["Horno de fundición"] --> taller_maquinas["Taller de máquinas"]
  horno_fundicion["Horno de fundición"] --> yunque["Yunque"]
  mesa_trabajo["Mesa de trabajo"] --> banco_carpintero["Banco de carpintero"]
  mesa_trabajo["Mesa de trabajo"] --> carretero["Taller de carretas"]
  mesa_trabajo["Mesa de trabajo"] --> cocina["Cocina"]
  mesa_trabajo["Mesa de trabajo"] --> curtiduria["Curtiduría"]
  mesa_trabajo["Mesa de trabajo"] --> establo_trabajo["Corral de trabajo"]
  mesa_trabajo["Mesa de trabajo"] --> fragua["Fragua"]
  mesa_trabajo["Mesa de trabajo"] --> mesa_albanil["Mesa de albañil"]
  mesa_trabajo["Mesa de trabajo"] --> mesa_alquimia["Mesa de alquimia"]
  mesa_trabajo["Mesa de trabajo"] --> mesa_armero["Mesa de armero"]
  mesa_trabajo["Mesa de trabajo"] --> mesa_sastre["Mesa de sastre"]
  mesa_trabajo["Mesa de trabajo"] --> secadero["Secadero"]
  mesa_trabajo["Mesa de trabajo"] --> taller_maquinas["Taller de máquinas"]
  mesa_trabajo["Mesa de trabajo"] --> telar["Telar"]
  yunque["Yunque"] --> banco_carpintero["Banco de carpintero"]
  yunque["Yunque"] --> carretero["Taller de carretas"]
  yunque["Yunque"] --> mesa_armero["Mesa de armero"]
  yunque["Yunque"] --> taller_maquinas["Taller de máquinas"]
```

## 7. Materiales y recursos

**Materias primas** (se recolectan, cazan o cultivan) y **materiales procesados** (se fabrican). Los marcados con ✅ ya existen en el juego.

### Materias primas

| Material | Etapa | Tipo | De dónde sale | Peso | Valor | Apila |
|---|---|---|---|---|---|---|
| Arcilla | 1 | recolección | Orillas de ríos y lagos | 1.5 | 1 | 30 |
| Azufre ✅ | 1 | recolección | Minas (Baldías) | 1 | 6 | 20 |
| Bayas | 1 | recolección | Arbustos silvestres | 0.1 | 1 | 60 |
| Carbón ✅ | 1 | recolección | Minas (Baldías) | 1 | 3 | 30 |
| Carne cruda | 1 | caza | Animales | 0.5 | 3 | 20 |
| Cobre ✅ | 1 | recolección | Minas (Pinar) | 2 | 5 | 20 |
| Estaño ✅ | 1 | recolección | Minas (Pantano) | 2 | 6 | 20 |
| Fibra vegetal ✅ | 1 | recolección | Arbustos y pasto alto | 0.05 | 1 | 100 |
| Hierbas medicinales | 1 | recolección | Claros del bosque | 0.1 | 2 | 60 |
| Hierro ✅ | 1 | recolección | Minas (Nieve, Corona) | 2 | 4 | 20 |
| Hueso | 1 | caza | Animales | 0.5 | 2 | 40 |
| Oro ✅ | 1 | recolección | Minas (Baldías) | 2 | 25 | 20 |
| Palo ✅ | 1 | recolección | Arbustos y árboles finos | 0.3 | 1 | 40 |
| Pescado crudo | 1 | caza | Ríos, lagos y costa | 0.4 | 3 | 20 |
| Piedra ✅ | 1 | recolección | Rocas | 1.5 | 1 | 30 |
| Piel cruda | 1 | caza | Animales | 1 | 4 | 20 |
| Plata ✅ | 1 | recolección | Minas (Nieve) | 2 | 12 | 20 |
| Pluma | 1 | caza | Aves | 0.02 | 1 | 200 |
| Resina | 1 | recolección | Pinos y abetos | 0.2 | 2 | 40 |
| Sebo | 1 | caza | Animales | 0.3 | 2 | 40 |
| Tronco ✅ | 1 | recolección | Tala de árboles | 4 | 2 | 20 |
| Arena | 2 | recolección | Playas y orillas | 1.5 | 1 | 30 |
| Huevo | 2 | ganadería | Gallinero | 0.1 | 2 | 30 |
| Lana | 2 | ganadería | Ovejas | 0.3 | 3 | 40 |
| Leche | 2 | ganadería | Vacas y cabras | 1 | 3 | 10 |
| Lino | 2 | agricultura | Cultivo de lino | 0.2 | 2 | 60 |
| Sal | 2 | recolección | Costa y salinas | 0.3 | 3 | 40 |
| Trigo | 2 | agricultura | Cultivo de trigo | 0.2 | 2 | 60 |
| Salitre | 3 | recolección | Cuevas y Pantano | 0.8 | 8 | 20 |

### Materiales procesados y piezas

| Material | Etapa | Materiales | Estación | Tiempo | Peso | Valor | Se usa en |
|---|---|---|---|---|---|---|---|
| Carbón vegetal (×2) | 1 | 2 Tronco | Fogata | 20 s | 0.6 | 3 | Ladrillo, Lingote de cobre, Lingote de estaño… |
| Cuerda | 1 | 3 Fibra vegetal | A mano | 3 s | 0.1 | 4 | Hacha de piedra, Hacha de mano, Hacha de hierro… |
| Tabla (×2) | 1 | 1 Tronco | Mesa de trabajo | 6 s | 1.5 | 2 | Rueda de madera, Hacha de hierro, Hacha de acero… |
| Bloque de piedra | 2 | 3 Piedra | Mesa de albañil | 12 s | 4 | 5 | Trebuchet, Trabuco, Roca pesada |
| Clavo (×10) | 2 | 1 Lingote de hierro | Yunque | 10 s | 0.02 | 2 | Rueda de madera, Torre de asedio, Escalera de asalto… |
| Cuero curtido | 2 | 1 Piel cruda, 1 Sal, 1 Sebo | Curtiduría | 20 s | 0.8 | 12 | Hacha de acero, Pico de acero, Cuchillo de caza… |
| Eje | 2 | 1 Tronco, 1 Lingote de hierro | Banco de carpintero | 15 s | 4 | 21 | Carreta pequeña de mano, Carreta de dos ruedas, Carreta de cuatro ruedas… |
| Hilo de lino (×2) | 2 | 2 Lino | A mano | 5 s | 0.05 | 3 | Tela de lino, Ropa de cuero, Chaleco de cuero… |
| Ladrillo (×2) | 2 | 3 Arcilla, 1 Carbón vegetal | Horno de arcilla | 15 s | 2 | 5 |  |
| Lingote de bronce (×2) | 2 | 2 Lingote de cobre, 1 Lingote de estaño | Horno de arcilla | 20 s | 3 | 32 |  |
| Lingote de cobre | 2 | 2 Cobre, 1 Carbón vegetal | Horno de arcilla | 15 s | 3 | 17 | Lingote de bronce, Pala, Azada… |
| Lingote de estaño | 2 | 2 Estaño, 1 Carbón vegetal | Horno de arcilla | 15 s | 3 | 19 | Lingote de bronce |
| Mortero (×2) | 2 | 1 Arcilla, 2 Arena, 1 Piedra | Mesa de albañil | 8 s | 1 | 3 |  |
| Paño de lana | 2 | 3 Lana | Telar | 12 s | 0.5 | 12 | Capa de viaje, Vestido medieval, Ropa de comerciante… |
| Rueda de madera | 2 | 4 Tabla, 6 Clavo | Banco de carpintero | 25 s | 6 | 22 | Mantlet (escudo móvil), Carreta pequeña de mano, Carreta de dos ruedas… |
| Tela de lino | 2 | 4 Hilo de lino | Telar | 10 s | 0.3 | 13 | Capucha, Camisa de lino, Pantalones de tela… |
| Bisagra (×2) | 3 | 1 Lingote de hierro | Yunque | 8 s | 0.3 | 10 | Pieza de maquinaria, Ballesta, Carreta de cuatro ruedas… |
| Cabeza de hacha | 3 | 2 Lingote de hierro, 1 Carbón | Yunque | 20 s | 1.5 | 41 |  |
| Cadena | 3 | 2 Lingote de hierro | Yunque | 15 s | 1 | 37 | Ballesta pesada, Armadura completa de placas, Catapulta pesada… |
| Herradura (×4) | 3 | 2 Lingote de hierro | Yunque | 14 s | 0.5 | 10 |  |
| Hoja de espada | 3 | 3 Lingote de hierro, 1 Carbón | Yunque | 30 s | 1.5 | 59 |  |
| Lingote de hierro | 3 | 2 Hierro, 1 Carbón | Horno de fundición | 25 s | 3 | 15 | Lingote de acero, Clavo, Bisagra… |
| Lingote de oro | 3 | 2 Oro, 1 Carbón | Horno de fundición | 30 s | 3 | 66 |  |
| Lingote de plata | 3 | 2 Plata, 1 Carbón | Horno de fundición | 25 s | 3 | 34 | Ropa de noble |
| Pieza de armadura | 3 | 2 Placa metálica, 4 Remache | Yunque | 25 s | 2 | 98 | Coraza de hierro, Hombreras, Guanteletes… |
| Placa metálica | 3 | 2 Lingote de hierro | Yunque | 18 s | 2 | 37 | Pieza de armadura, Escudo reforzado, Escudo de hierro… |
| Punta metálica (×6) | 3 | 1 Lingote de hierro | Yunque | 10 s | 0.1 | 4 | Flechas de hierro, Virotes de ballesta, Virotes grandes |
| Pólvora (×2) 📜 | 3 | 3 Carbón vegetal, 2 Azufre, 3 Salitre | Mesa de alquimia | 20 s | 0.5 | 28 | Barril de pólvora |
| Remache (×10) | 3 | 1 Lingote de hierro | Yunque | 8 s | 0.02 | 2 | Pieza de armadura, Pieza de maquinaria, Sierra manual… |
| Vidrio (×2) | 3 | 4 Arena, 1 Carbón | Horno de fundición | 20 s | 0.5 | 5 | Lámpara de aceite, Frasco |
| Lingote de acero 📜 | 4 | 2 Lingote de hierro, 2 Carbón | Horno de acero | 45 s | 3 | 46 | Hacha de acero, Pico de acero, Espada bastarda… |
| Pieza de maquinaria | 4 | 2 Lingote de hierro, 1 Bisagra, 4 Remache | Yunque | 20 s | 3 | 57 | Ballesta pesada, Catapulta pequeña, Catapulta pesada… |

## 8. Catálogo de objetos (categorías A a K)

📜 = necesita plano. «(×n)» = cantidad que produce cada fabricación. Peso en kg, durabilidad en usos, tiempo en segundos. Los valores son orientativos y se ajustan en `tools/catalogo/datos_*.py`.

### A. Herramientas de recolección

Estadísticas: **Vel** = velocidad de trabajo (1,0 = base), **Daño** = daño contra seres vivos, **Efic** = eficiencia (más recurso por golpe). Cada herramienta se gasta con el uso (**Dur**).

| Objeto | Etapa | Materiales | Estación | Tiempo | Dur | Peso | Vel | Daño | Efic | Valor |
|---|---|---|---|---|---|---|---|---|---|---|
| Hacha de mano | 1 | 1 Piedra, 1 Palo, 1 Cuerda | A mano | 6 s | 35 | 1.2 | 1.2 | 6 | 0.7 | 8 |
| Hacha de piedra | 1 | 2 Piedra, 2 Palo, 1 Cuerda | A mano | 10 s | 60 | 2.5 | 1 | 8 | 1 | 10 |
| Martillo de construcción | 1 | 2 Piedra, 2 Palo, 1 Cuerda | A mano | 12 s | 300 | 2 | 1 | 5 | — | 11 |
| Mazo de madera | 1 | 2 Tronco, 1 Cuerda | A mano | 8 s | 120 | 4 | 0.8 | 9 | — | 10 |
| Pico de piedra | 1 | 3 Piedra, 2 Palo, 1 Cuerda | A mano | 12 s | 60 | 3 | 1 | 7 | 1 | 12 |
| Azada | 2 | 1 Palo, 1 Tabla, 1 Lingote de cobre | Mesa de trabajo | 15 s | 160 | 2 | 1 | — | 1.2 | 24 |
| Hoz | 2 | 1 Lingote de cobre, 1 Palo, 1 Cuerda | Mesa de trabajo | 12 s | 140 | 0.8 | 1.3 | — | 1.3 | 27 |
| Pala | 2 | 2 Palo, 1 Tabla, 1 Lingote de cobre | Mesa de trabajo | 15 s | 180 | 2.5 | 1 | — | 1.2 | 25 |
| Cincel | 3 | 1 Lingote de hierro, 1 Tabla | Yunque | 12 s | 200 | 0.4 | — | — | 1.4 | 21 |
| Cuchillo de caza | 3 | 1 Lingote de hierro, 1 Cuero curtido, 1 Tabla | Yunque | 18 s | 150 | 0.5 | 1.5 | 7 | 1 | 35 |
| Cuchillo de despiece | 3 | 1 Lingote de hierro, 1 Tabla, 1 Cuero curtido | Yunque | 18 s | 150 | 0.6 | 1.2 | — | 1.6 | 35 |
| Ganzúa 📜 | 3 | 1 Lingote de hierro | Yunque | 15 s | 1 | 0.1 | — | — | — | 19 |
| Guadaña | 3 | 2 Lingote de hierro, 1 Tabla, 1 Cuerda | Yunque | 25 s | 220 | 2.2 | 1.6 | — | 1.8 | 43 |
| Hacha de hierro | 3 | 2 Lingote de hierro, 1 Tabla, 1 Cuerda | Yunque | 30 s | 250 | 3 | 1.4 | 14 | 1.6 | 44 |
| Martillo de herrero | 3 | 2 Lingote de hierro, 1 Tabla | Yunque | 20 s | 400 | 2.5 | — | — | 1 | 39 |
| Pico de hierro | 3 | 3 Lingote de hierro, 1 Tabla, 1 Cuerda | Yunque | 35 s | 260 | 3.5 | 1.5 | 12 | 1.6 | 62 |
| Sierra manual | 3 | 2 Lingote de hierro, 2 Tabla, 2 Remache | Yunque | 25 s | 220 | 1.5 | 1 | — | 1.4 | 45 |
| Tenazas | 3 | 2 Lingote de hierro, 1 Remache | Yunque | 18 s | 200 | 1.2 | — | — | — | 39 |
| Hacha de acero 📜 | 4 | 2 Lingote de acero, 1 Tabla, 1 Cuero curtido | Yunque | 45 s | 600 | 3 | 1.8 | 18 | 2.2 | 128 |
| Pico de acero 📜 | 4 | 3 Lingote de acero, 1 Tabla, 1 Cuero curtido | Yunque | 50 s | 650 | 3.5 | 2 | 16 | 2.3 | 182 |

### B. Armas

**Cuerpo a cuerpo.** **Daño**, **Vel** (golpes por segundo), **Alc** (alcance en metros), **Manos**.

| Objeto | Etapa | Materiales | Estación | Tiempo | Dur | Peso | Daño | Vel | Alc | Manos | Valor |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Garrote | 1 | 1 Tronco, 1 Cuerda | A mano | 6 s | 60 | 2.5 | 9 | 1 | 1.1 | 1 | 8 |
| Lanza | 1 | 1 Tronco, 1 Piedra, 1 Cuerda | A mano | 10 s | 80 | 2 | 14 | 1.1 | 2 | 1 | 9 |
| Cuchillo | 2 | 1 Lingote de cobre, 1 Palo, 1 Cuerda | Mesa de trabajo | 10 s | 100 | 0.4 | 6 | 2 | 0.5 | 1 | 27 |
| Daga | 3 | 1 Lingote de hierro, 1 Cuero curtido | Yunque | 15 s | 150 | 0.5 | 10 | 2 | 0.6 | 1 | 33 |
| Espada corta | 3 | 3 Lingote de hierro, 1 Cuero curtido, 1 Tabla, 2 Carbón | Yunque | 45 s | 300 | 1.2 | 18 | 1.4 | 0.9 | 1 | 79 |
| Espada larga | 3 | 4 Lingote de hierro, 1 Cuero curtido, 1 Tabla, 2 Carbón | Yunque | 60 s | 350 | 1.6 | 24 | 1.2 | 1.1 | 1 | 98 |
| Guadaña de guerra | 3 | 2 Lingote de hierro, 2 Tabla, 2 Remache | Yunque | 40 s | 220 | 3 | 26 | 0.9 | 2 | 2 | 46 |
| Hacha de combate | 3 | 3 Lingote de hierro, 1 Tabla, 1 Cuero curtido | Yunque | 35 s | 280 | 2.2 | 22 | 1.1 | 1 | 1 | 72 |
| Martillo de guerra | 3 | 3 Lingote de hierro, 1 Tabla, 1 Cuero curtido | Yunque | 35 s | 300 | 2.8 | 21 | 1 | 1 | 1 | 72 |
| Maza | 3 | 3 Lingote de hierro, 1 Tabla, 1 Cuero curtido | Yunque | 30 s | 260 | 3 | 20 | 0.9 | 1.1 | 1 | 71 |
| Pica | 3 | 2 Tabla, 1 Lingote de hierro, 1 Cuerda | Mesa de trabajo | 25 s | 200 | 3.5 | 16 | 0.9 | 3.2 | 2 | 27 |
| Alabarda 📜 | 4 | 2 Lingote de acero, 2 Tabla, 1 Cuero curtido, 2 Remache | Yunque | 60 s | 400 | 3.5 | 32 | 0.9 | 2.4 | 2 | 135 |
| Espada bastarda 📜 | 4 | 3 Lingote de acero, 1 Cuero curtido, 1 Tabla, 2 Carbón | Yunque | 75 s | 500 | 2 | 30 | 1.1 | 1.2 | 1 | 191 |
| Hacha de dos manos 📜 | 4 | 3 Lingote de acero, 2 Tabla, 1 Cuero curtido | Yunque | 70 s | 450 | 4 | 38 | 0.8 | 1.3 | 2 | 185 |
| Mandoble 📜 | 4 | 4 Lingote de acero, 2 Cuero curtido, 1 Tabla, 3 Carbón | Yunque | 90 s | 520 | 3 | 40 | 0.8 | 1.4 | 2 | 264 |
| Martillo pesado 📜 | 4 | 4 Lingote de acero, 2 Tabla, 1 Cuero curtido | Yunque | 80 s | 480 | 5 | 42 | 0.7 | 1.3 | 2 | 240 |

**A distancia y munición.**

| Objeto | Etapa | Materiales | Estación | Tiempo | Dur | Peso | Daño | Alcance (m) | Disp/s | Munición | Valor |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Honda | 1 | 2 Cuerda, 1 Piel cruda | A mano | 8 s | 80 | 0.2 | 7 | 30 | 0.8 | Piedra | 15 |
| Arco corto | 2 | 1 Tronco, 2 Cuerda | Mesa de trabajo | 20 s | 150 | 0.8 | 12 | 45 | 0.9 | Flecha | 13 |
| Arco largo | 2 | 2 Tabla, 3 Cuerda, 1 Resina | Banco de carpintero | 40 s | 200 | 1 | 20 | 75 | 0.6 | Flecha | 22 |
| Dardos (×4) | 2 | 2 Palo, 2 Pluma | A mano | 6 s | 20 | 0.1 | 6 | 18 | 1.5 | (se recogen) | 2 |
| Jabalinas (×2) | 2 | 2 Palo, 1 Piedra | A mano | 8 s | 30 | 0.8 | 14 | 20 | 0.8 | (se recogen) | 3 |
| Ballesta | 3 | 2 Tabla, 2 Lingote de hierro, 2 Cuerda, 1 Bisagra | Banco de carpintero | 50 s | 220 | 3 | 28 | 60 | 0.35 | Virote | 62 |
| Ballesta pesada 📜 | 4 | 3 Tabla, 3 Lingote de acero, 1 Cadena, 1 Pieza de maquinaria | Taller de máquinas | 90 s | 300 | 6 | 45 | 80 | 0.2 | Virote | 284 |

| Objeto | Etapa | Materiales | Estación | Tiempo | Peso | Daño | Valor |
|---|---|---|---|---|---|---|---|
| Flechas de madera (×4) | 2 | 2 Palo, 2 Pluma | A mano | 8 s | 0.05 | 8 | 2 |
| Flechas de hierro (×4) | 3 | 2 Punta metálica, 2 Palo, 2 Pluma | Mesa de trabajo | 12 s | 0.06 | 14 | 4 |
| Flechas incendiarias (×4) | 3 | 4 Flechas de madera, 2 Resina, 1 Sebo | Mesa de alquimia | 15 s | 0.06 | 6 | 4 |
| Virotes de ballesta (×4) | 3 | 2 Punta metálica, 2 Palo, 2 Pluma | Mesa de trabajo | 12 s | 0.08 | 20 | 4 |

### C. Armaduras y escudos

Protección en porcentaje contra daño **cortante**, **contundente** y **perforante**; **Pen** = penalización de movimiento en %. Cada armadura ocupa un lugar del cuerpo (**Lugar**).

| Objeto | Etapa | Materiales | Estación | Tiempo | Lugar | Dur | Peso | Cort | Cont | Perf | Pen | Valor |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Botas | 2 | 2 Cuero curtido, 1 Cuerda | Mesa de sastre | 20 s | pies | 200 | 1 | 3 | 2 | 3 | 0 | 35 |
| Capa de viaje | 2 | 2 Paño de lana, 1 Cuerda | Mesa de sastre | 25 s | espalda | 200 | 1 | 2 | 1 | 2 | 0 | 34 |
| Capucha | 2 | 1 Cuero curtido, 1 Tela de lino | Mesa de sastre | 12 s | cabeza | 200 | 0.3 | 3 | 1 | 3 | 0 | 31 |
| Casco de cuero | 2 | 3 Cuero curtido, 1 Resina | Mesa de sastre | 20 s | cabeza | 200 | 0.8 | 8 | 6 | 5 | 1 | 47 |
| Chaleco de cuero | 2 | 3 Cuero curtido, 2 Hilo de lino | Mesa de sastre | 25 s | torso | 200 | 2 | 10 | 5 | 8 | 0 | 51 |
| Guantes | 2 | 1 Cuero curtido, 1 Hilo de lino | Mesa de sastre | 12 s | manos | 200 | 0.2 | 2 | 1 | 2 | 0 | 19 |
| Pantalones de cuero | 2 | 3 Cuero curtido, 2 Hilo de lino | Mesa de sastre | 25 s | piernas | 200 | 1.8 | 6 | 3 | 5 | 0 | 51 |
| Ropa de cuero | 2 | 4 Cuero curtido, 2 Hilo de lino | Mesa de sastre | 30 s | torso | 200 | 2.5 | 8 | 4 | 6 | 0 | 66 |
| Brazales | 3 | 2 Cuero curtido, 4 Remache | Mesa de armero | 25 s | manos | 200 | 0.8 | 8 | 5 | 7 | 1 | 39 |
| Casco de hierro | 3 | 3 Lingote de hierro, 6 Remache, 1 Cuero curtido | Mesa de armero | 50 s | cabeza | 350 | 2 | 30 | 22 | 25 | 3 | 84 |
| Chaleco reforzado | 3 | 4 Cuero curtido, 8 Remache, 2 Hilo de lino | Mesa de armero | 40 s | torso | 200 | 3.5 | 18 | 12 | 18 | 3 | 84 |
| Coraza de hierro | 3 | 3 Pieza de armadura, 2 Cuero curtido | Mesa de armero | 100 s | torso | 450 | 12 | 60 | 40 | 45 | 14 | 386 |
| Cota de malla | 3 | 8 Lingote de hierro, 40 Remache | Mesa de armero | 120 s | torso | 400 | 10 | 55 | 25 | 35 | 10 | 236 |
| Cuero endurecido | 3 | 6 Cuero curtido, 2 Resina, 1 Sebo | Mesa de armero | 45 s | torso | 200 | 4 | 20 | 14 | 16 | 4 | 97 |
| Grebas | 3 | 3 Cuero curtido, 6 Remache | Mesa de armero | 30 s | piernas | 200 | 1.5 | 10 | 7 | 9 | 2 | 59 |
| Hombreras | 3 | 1 Pieza de armadura, 1 Cuero curtido | Mesa de armero | 40 s | hombros | 300 | 2 | 15 | 10 | 12 | 2 | 134 |
| Armadura completa de placas 📜 | 4 | 6 Pieza de armadura, 4 Lingote de acero, 4 Cuero curtido, 1 Cadena | Mesa de armero | 300 s | torso | 800 | 22 | 80 | 60 | 70 | 25 | 1038 |
| Grebas metálicas 📜 | 4 | 2 Pieza de armadura, 2 Cuero curtido | Mesa de armero | 60 s | piernas | 420 | 4 | 30 | 20 | 25 | 5 | 267 |
| Guanteletes 📜 | 4 | 1 Pieza de armadura, 1 Cuero curtido | Mesa de armero | 50 s | manos | 350 | 1.5 | 18 | 12 | 14 | 2 | 135 |
| Yelmo cerrado 📜 | 4 | 3 Lingote de acero, 8 Remache, 1 Cuero curtido | Mesa de armero | 70 s | cabeza | 500 | 3 | 42 | 32 | 38 | 6 | 199 |

**Escudos.** **Bloq** = porcentaje de daño que detiene.

| Objeto | Etapa | Materiales | Estación | Tiempo | Dur | Peso | Bloq | Valor |
|---|---|---|---|---|---|---|---|---|
| Escudo de madera | 2 | 3 Tabla, 1 Cuero curtido, 1 Cuerda | Banco de carpintero | 25 s | 100 | 3 | 40 | 26 |
| Escudo redondo | 2 | 4 Tabla, 2 Cuero curtido, 4 Remache | Banco de carpintero | 35 s | 160 | 3.5 | 55 | 47 |
| Escudo de hierro | 3 | 3 Placa metálica, 12 Remache, 1 Cuero curtido | Mesa de armero | 60 s | 380 | 6 | 85 | 175 |
| Escudo reforzado | 3 | 4 Tabla, 1 Placa metálica, 8 Remache, 1 Cuero curtido | Mesa de armero | 45 s | 260 | 4.5 | 70 | 85 |
| Escudo grande de guerra 📜 | 4 | 4 Placa metálica, 2 Lingote de acero, 16 Remache, 2 Cuero curtido | Mesa de armero | 80 s | 520 | 9 | 95 | 352 |

### D. Ropa y vestimenta civil

**Abrigo** = frío que soporta; **Estatus** = 1 campesino, 2 comerciante, 3 noble (los NPC y otros jugadores reaccionan a la vestimenta). El **color** se elige al fabricar gastando un tinte.

| Objeto | Etapa | Materiales | Estación | Tiempo | Lugar | Peso | Abrigo | Estatus | Valor |
|---|---|---|---|---|---|---|---|---|---|
| Abrigo de piel | 2 | 6 Piel cruda, 4 Hilo de lino, 1 Sebo | Mesa de sastre | 60 s | torso | 3 | 45 | 1 | 48 |
| Botas de viaje | 2 | 2 Cuero curtido, 1 Cuerda | Mesa de sastre | 20 s | pies | 1 | 6 | 1 | 35 |
| Camisa de lino | 2 | 2 Tela de lino, 2 Hilo de lino | Mesa de sastre | 20 s | torso | 0.4 | 4 | 1 | 39 |
| Capa | 2 | 3 Paño de lana, 1 Cuerda | Mesa de sastre | 25 s | espalda | 1 | 10 | 2 | 48 |
| Capucha de tela | 2 | 1 Tela de lino, 1 Hilo de lino | Mesa de sastre | 10 s | cabeza | 0.2 | 5 | 1 | 20 |
| Cinturón | 2 | 1 Cuero curtido, 1 Remache | Mesa de sastre | 10 s | cintura | 0.2 | 0 | 1 | 18 |
| Guantes de lana | 2 | 1 Paño de lana, 1 Hilo de lino | Mesa de sastre | 10 s | manos | 0.2 | 8 | 1 | 18 |
| Pantalones de tela | 2 | 2 Tela de lino, 2 Hilo de lino | Mesa de sastre | 20 s | piernas | 0.5 | 4 | 1 | 39 |
| Ropa de campesino | 2 | 4 Tela de lino, 3 Hilo de lino, 1 Cuerda | Mesa de sastre | 35 s | torso | 0.9 | 5 | 1 | 78 |
| Ropa de invierno | 2 | 4 Paño de lana, 2 Piel cruda, 3 Hilo de lino | Mesa de sastre | 45 s | torso | 2 | 30 | 1 | 77 |
| Ropa de viaje | 2 | 3 Paño de lana, 1 Cuero curtido, 3 Hilo de lino, 1 Cuerda | Mesa de sastre | 40 s | torso | 1.5 | 15 | 1 | 72 |
| Sombrero | 2 | 1 Paño de lana, 1 Hilo de lino | Mesa de sastre | 12 s | cabeza | 0.2 | 2 | 2 | 18 |
| Túnica | 2 | 3 Tela de lino, 2 Hilo de lino | Mesa de sastre | 25 s | torso | 0.6 | 5 | 1 | 54 |
| Vestido medieval | 2 | 4 Tela de lino, 1 Paño de lana, 3 Hilo de lino | Mesa de sastre | 40 s | torso | 0.9 | 6 | 2 | 88 |
| Ropa de comerciante | 3 | 3 Paño de lana, 2 Tela de lino, 4 Hilo de lino, 2 Remache | Mesa de sastre | 55 s | torso | 1.2 | 8 | 2 | 93 |
| Ropa de noble 📜 | 4 | 4 Paño de lana, 3 Tela de lino, 6 Hilo de lino, 1 Lingote de plata | Mesa de sastre | 90 s | torso | 1.4 | 9 | 3 | 166 |

**Tintes** (cada fabricación rinde 3): Tinte amarillo (3 Hierbas medicinales, 3 Bayas); Tinte azul (4 Lino, 2 Hierbas medicinales); Tinte morado (8 Bayas, 2 Sal); Tinte negro (3 Carbón vegetal, 1 Resina); Tinte rojo (6 Bayas); Tinte verde (6 Hierbas medicinales).

### E. Herrería y fabricación de materiales

Lingotes, clavos, bisagras, cadenas, puntas, herraduras, placas, remaches y piezas de armadura y maquinaria. Hornos, fraguas, yunques y mesas de trabajo están en la sección 6.

| Pieza | Etapa | Materiales | Estación | Tiempo | Peso | Valor |
|---|---|---|---|---|---|---|
| Clavo (×10) | 2 | 1 Lingote de hierro | Yunque | 10 s | 0.02 | 2 |
| Eje | 2 | 1 Tronco, 1 Lingote de hierro | Banco de carpintero | 15 s | 4 | 21 |
| Lingote de bronce (×2) | 2 | 2 Lingote de cobre, 1 Lingote de estaño | Horno de arcilla | 20 s | 3 | 32 |
| Lingote de cobre | 2 | 2 Cobre, 1 Carbón vegetal | Horno de arcilla | 15 s | 3 | 17 |
| Lingote de estaño | 2 | 2 Estaño, 1 Carbón vegetal | Horno de arcilla | 15 s | 3 | 19 |
| Rueda de madera | 2 | 4 Tabla, 6 Clavo | Banco de carpintero | 25 s | 6 | 22 |
| Bisagra (×2) | 3 | 1 Lingote de hierro | Yunque | 8 s | 0.3 | 10 |
| Cabeza de hacha | 3 | 2 Lingote de hierro, 1 Carbón | Yunque | 20 s | 1.5 | 41 |
| Cadena | 3 | 2 Lingote de hierro | Yunque | 15 s | 1 | 37 |
| Herradura (×4) | 3 | 2 Lingote de hierro | Yunque | 14 s | 0.5 | 10 |
| Hoja de espada | 3 | 3 Lingote de hierro, 1 Carbón | Yunque | 30 s | 1.5 | 59 |
| Lingote de hierro | 3 | 2 Hierro, 1 Carbón | Horno de fundición | 25 s | 3 | 15 |
| Lingote de oro | 3 | 2 Oro, 1 Carbón | Horno de fundición | 30 s | 3 | 66 |
| Lingote de plata | 3 | 2 Plata, 1 Carbón | Horno de fundición | 25 s | 3 | 34 |
| Pieza de armadura | 3 | 2 Placa metálica, 4 Remache | Yunque | 25 s | 2 | 98 |
| Placa metálica | 3 | 2 Lingote de hierro | Yunque | 18 s | 2 | 37 |
| Punta metálica (×6) | 3 | 1 Lingote de hierro | Yunque | 10 s | 0.1 | 4 |
| Remache (×10) | 3 | 1 Lingote de hierro | Yunque | 8 s | 0.02 | 2 |
| Lingote de acero 📜 | 4 | 2 Lingote de hierro, 2 Carbón | Horno de acero | 45 s | 3 | 46 |
| Pieza de maquinaria | 4 | 2 Lingote de hierro, 1 Bisagra, 4 Remache | Yunque | 20 s | 3 | 57 |

### F. Máquinas de guerra y asedio

**Tripul** = jugadores necesarios para montarla y manejarla; **Daño est.** = daño a estructuras por impacto; **Alc** = alcance en metros; **Cad** = segundos entre disparos; **HP** = vida. Todas se fabrican en el taller de máquinas y la mayoría pesan tanto que hacen falta varios jugadores (o carretas) para moverlas.

| Objeto | Etapa | Materiales | Estación | Tiempo | Tripul | Daño est. | Alc | Cad | HP | Peso | Valor |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Ariete 📜 | 4 | 6 Tronco, 20 Tabla, 2 Cadena, 6 Lingote de hierro, 6 Cuero curtido | Taller de máquinas | 240 s | 4 | 400 | 0 | 2 | 800 | 500 | 341 |
| Balista 📜 | 4 | 20 Tabla, 12 Cuerda, 2 Pieza de maquinaria, 2 Lingote de acero | Taller de máquinas | 180 s | 2 | 90 | 120 | 6 | 500 | 150 | 342 |
| Catapulta pequeña 📜 | 4 | 30 Tabla, 15 Cuerda, 3 Pieza de maquinaria, 4 Cuero curtido | Taller de máquinas | 240 s | 2 | 180 | 70 | 20 | 600 | 220 | 392 |
| Escalera de asalto 📜 | 4 | 8 Tabla, 6 Cuerda, 20 Clavo | Taller de máquinas | 60 s | 2 | 0 | 0 | 0 | 200 | 40 | 88 |
| Lanzapiedras 📜 | 4 | 18 Tabla, 10 Cuerda, 2 Pieza de maquinaria, 3 Cuero curtido | Taller de máquinas | 150 s | 2 | 120 | 60 | 12 | 400 | 120 | 262 |
| Mantlet (escudo móvil) 📜 | 4 | 12 Tabla, 4 Cuero curtido, 20 Clavo, 2 Rueda de madera | Taller de máquinas | 90 s | 2 | 0 | 0 | 0 | 500 | 120 | 178 |
| Catapulta pesada 📜 | 5 | 60 Tabla, 30 Cuerda, 6 Pieza de maquinaria, 8 Cuero curtido, 2 Cadena | Taller de máquinas | 420 s | 4 | 380 | 110 | 35 | 1200 | 600 | 867 |
| Torre de asedio 📜 | 5 | 120 Tabla, 200 Clavo, 20 Lingote de hierro, 20 Cuero curtido, 30 Cuerda | Taller de máquinas | 600 s | 6 | 0 | 0 | 0 | 2000 | 1500 | 1450 |
| Trabuco 📜 | 5 | 70 Tabla, 35 Cuerda, 6 Pieza de maquinaria, 2 Cadena, 6 Bloque de piedra | Taller de máquinas | 480 s | 5 | 300 | 130 | 45 | 1400 | 800 | 825 |
| Trebuchet 📜 | 5 | 90 Tabla, 40 Cuerda, 8 Pieza de maquinaria, 3 Cadena, 10 Bloque de piedra | Taller de máquinas | 600 s | 6 | 600 | 160 | 60 | 1800 | 1200 | 1087 |

**Munición de asedio.**

| Objeto | Etapa | Materiales | Estación | Tiempo | Peso | Daño | Valor |
|---|---|---|---|---|---|---|---|
| Barril de pólvora 📜 | 3 | 1 Barril, 8 Pólvora, 1 Cuerda | Mesa de alquimia | 40 s | 10 | dano_puerta 1800, mecha 6 | 308 |
| Proyectil de cadena 📜 | 4 | 2 Cadena, 2 Lingote de hierro | Taller de máquinas | 35 s | 5 | dano 70, dano_est 30 | 125 |
| Proyectil incendiario 📜 | 4 | 1 Barril, 4 Resina, 3 Sebo, 2 Tela de lino | Mesa de alquimia | 40 s | 6 | dano_est 40, fuego 25 | 86 |
| Roca pesada | 4 | 2 Bloque de piedra | Mesa de albañil | 20 s | 8 | dano_est 120 | 12 |
| Virotes grandes (×3) | 4 | 4 Punta metálica, 2 Tabla, 4 Pluma | Taller de máquinas | 30 s | 1.5 | dano 90 | 9 |

*El «barril explosivo de época» ya existe en el juego: es el Barril de pólvora (daña mucho las puertas; ver el sistema de casas).*

### G. Transporte y vehículos

**Cap** = carga en kg; **Vel** = metros por segundo; **Tir** = animales que la tiran; **Trip** = tripulantes. Las carretas las tiran caballos (ya hay caballos en el juego).

| Objeto | Etapa | Materiales | Estación | Tiempo | Cap | Vel | Tir | Trip | Peso | Valor |
|---|---|---|---|---|---|---|---|---|---|---|
| Carreta de dos ruedas | 2 | 18 Tabla, 2 Rueda de madera, 1 Eje, 20 Clavo, 4 Cuerda | Taller de carretas | 80 s | 500 | 4.5 | 1 | 1 | 60 | 173 |
| Carreta pequeña de mano | 2 | 10 Tabla, 1 Rueda de madera, 1 Eje, 2 Cuerda | Banco de carpintero | 50 s | 200 | 3.5 | 0 | 1 | 25 | 80 |
| Trineo | 2 | 10 Tabla, 4 Cuerda, 6 Palo | Mesa de trabajo | 45 s | 300 | 4 | 1 | 1 | 30 | 45 |
| Carreta de cuatro ruedas | 3 | 30 Tabla, 4 Rueda de madera, 2 Eje, 40 Clavo, 2 Bisagra, 6 Cuerda | Taller de carretas | 140 s | 1200 | 4 | 2 | 2 | 120 | 347 |
| Carro de transporte | 3 | 24 Tabla, 4 Rueda de madera, 2 Eje, 30 Clavo, 4 Cuero curtido | Taller de carretas | 120 s | 800 | 5 | 2 | 2 | 100 | 323 |
| Carreta de carga pesada 📜 | 4 | 50 Tabla, 4 Rueda de madera, 2 Eje, 10 Lingote de hierro, 60 Clavo, 2 Cadena | Taller de carretas | 200 s | 3000 | 3 | 4 | 2 | 260 | 642 |
| Carro de guerra 📜 | 4 | 40 Tabla, 4 Rueda de madera, 2 Eje, 8 Lingote de hierro, 2 Pieza de maquinaria, 6 Cuero curtido | Taller de carretas | 220 s | 600 | 6 | 2 | 3 | 200 | 594 |
| Carreta blindada 📜 | 5 | 60 Tabla, 4 Rueda de madera, 2 Eje, 12 Placa metálica, 60 Remache, 2 Cadena | Taller de carretas | 300 s | 1500 | 3 | 4 | 3 | 450 | 1011 |

**Piezas y accesorios:**

| Pieza | Etapa | Materiales | Estación | Tiempo | Valor |
|---|---|---|---|---|---|
| Arnés | 2 | 4 Cuero curtido, 4 Remache, 2 Cuerda | Mesa de sastre | 30 s | 78 |
| Asiento | 2 | 2 Tabla, 1 Cuero curtido | Banco de carpintero | 15 s | 19 |
| Cajón de carga | 2 | 8 Tabla, 12 Clavo | Banco de carpintero | 30 s | 42 |
| Eje | 2 | 1 Tronco, 1 Lingote de hierro | Banco de carpintero | 15 s | 21 |
| Riendas | 2 | 2 Cuero curtido, 2 Remache | Mesa de sastre | 15 s | 35 |
| Rueda de madera | 2 | 4 Tabla, 6 Clavo | Banco de carpintero | 25 s | 22 |
| Enganche | 3 | 1 Lingote de hierro, 1 Cadena | Yunque | 18 s | 63 |

### H. Agricultura y ganadería

| Objeto | Etapa | Materiales | Estación | Tiempo | Peso | Notas | Valor |
|---|---|---|---|---|---|---|---|
| Cerca | 1 | 6 Palo, 2 Cuerda | A mano | 8 s | 4 | hp 80 | 17 |
| Bebedero | 2 | 4 Tabla, 6 Clavo, 1 Tronco | Mesa de trabajo | 15 s | 8 | cap 50 | 24 |
| Comedero | 2 | 4 Tabla, 6 Clavo | Mesa de trabajo | 15 s | 8 | cap 30 | 21 |
| Corral | 2 | 20 Palo, 6 Tabla, 6 Cuerda | Corral de trabajo | 40 s | 20 | animales 8 | 64 |
| Gallinero | 2 | 12 Tabla, 10 Palo, 15 Clavo | Corral de trabajo | 45 s | 30 | animales 6, huevos 1 | 68 |
| Regadera | 2 | 2 Tabla, 1 Lingote de cobre | Mesa de trabajo | 15 s | 1 | agua 10 | 25 |
| Saco | 2 | 2 Tela de lino, 2 Hilo de lino | Mesa de sastre | 12 s | 0.3 | cap 40 | 38 |
| Semillas de lino (×3) | 2 | 1 Lino | A mano | 2 s | 0.05 | — | 1 |
| Semillas de trigo (×3) | 2 | 1 Trigo | A mano | 2 s | 0.05 | — | 1 |
| Trampa para animales | 2 | 4 Palo, 2 Cuerda, 1 Hueso | A mano | 12 s | 1.5 | — | 17 |
| Arado | 3 | 10 Tabla, 3 Lingote de hierro, 4 Cuerda | Taller de carretas | 60 s | 40 | surcos 3 | 92 |
| Establo | 3 | 40 Tabla, 10 Tronco, 60 Clavo, 4 Bisagra | Taller de carretas | 120 s | 200 | animales 6 | 273 |

Las azadas, hoces y guadañas están en la categoría A (herramientas). Los cultivos (trigo, lino) y los productos animales (lana, huevos, leche) están en la sección 7.

### I. Cocina, supervivencia y medicina

| Objeto | Etapa | Materiales | Estación | Tiempo | Peso | Efecto | Valor |
|---|---|---|---|---|---|---|---|
| Antorcha (×2) | 1 | 1 Palo, 1 Resina, 1 Fibra vegetal | A mano | 4 s | 0.5 | luz 8 | 3 |
| Cama de paja | 1 | 10 Palo, 20 Fibra vegetal | A mano | 20 s | 8 | descanso 50 | 38 |
| Bolsa | 2 | 2 Cuero curtido, 1 Cuerda | Mesa de sastre | 15 s | 0.5 | casilleros 6 | 35 |
| Cantimplora | 2 | 2 Cuero curtido, 1 Cuerda, 1 Sebo | Mesa de sastre | 15 s | 0.4 | agua 5 | 37 |
| Mochila | 2 | 5 Cuero curtido, 3 Cuerda, 6 Remache | Mesa de sastre | 35 s | 1.5 | casilleros 12 | 101 |
| Olla | 2 | 3 Lingote de cobre | Horno de arcilla | 30 s | 2 | — | 62 |
| Parrilla | 2 | 2 Lingote de hierro, 4 Palo | Yunque | 20 s | 2 | — | 42 |
| Ungüento (×2) | 2 | 4 Hierbas medicinales, 1 Sebo | Mesa de alquimia | 15 s | 0.2 | cura 30 | 7 |
| Venda (×2) | 2 | 1 Tela de lino | A mano | 4 s | 0.1 | cura 15, sangrado 1 | 8 |
| Botiquín medieval | 3 | 4 Venda, 2 Ungüento, 1 Frasco, 1 Cuero curtido | Mesa de alquimia | 30 s | 1 | cura 80 | 74 |
| Frasco (×2) | 3 | 1 Vidrio | Mesa de alquimia | 10 s | 0.2 | — | 4 |
| Lámpara de aceite | 3 | 1 Lingote de cobre, 1 Vidrio, 3 Sebo | Mesa de alquimia | 25 s | 0.8 | luz 12 | 35 |
| Remedio | 3 | 6 Hierbas medicinales, 1 Sal, 1 Frasco | Mesa de alquimia | 25 s | 0.2 | cura 40, efecto fiebre | 24 |

**Alimentos y conservas.** Hambre = cuánto sacia; «dura» = días antes de pudrirse (las conservas duran semanas).

| Objeto | Etapa | Materiales | Estación | Tiempo | Efecto | Valor |
|---|---|---|---|---|---|---|
| Carne asada | 1 | 1 Carne cruda | Fogata | 20 s | hambre 30 | 5 |
| Pescado asado | 1 | 1 Pescado crudo | Fogata | 15 s | hambre 25 | 5 |
| Carne seca | 2 | 2 Carne cruda, 1 Sal | Secadero | 60 s | hambre 25, dura 30 | 15 |
| Estofado | 2 | 2 Carne cruda, 1 Hierbas medicinales, 1 Sal | Cocina | 30 s | hambre 60, calor 10 | 15 |
| Pan | 2 | 3 Trigo, 1 Sal | Horno de pan | 25 s | hambre 35 | 13 |
| Pescado seco | 2 | 2 Pescado crudo, 1 Sal | Secadero | 60 s | hambre 22, dura 30 | 15 |
| Queso | 2 | 3 Leche, 1 Sal | Cocina | 40 s | hambre 30, dura 20 | 17 |

La **fogata** (ya construible), la **cocina**, el **horno de pan** y el **secadero** son estaciones (sección 6). Las **cuerdas** están en la sección 7.

### J. Construcción y fortificación

Las piezas no son objetos de la mochila: las coloca el sistema de construcción con el martillo y se **mejoran, reparan, dañan y destruyen** (ya existen esas operaciones). Esta tabla registra qué hay y qué falta.

| Pieza | Etapa | En el juego | Costo | Vida base | Notas |
|---|---|---|---|---|---|
| Piso | 1 | ✅ sí | 8 unidades del nivel | 60 | Ya existe. Se mejora de paja a metal. |
| Pared de madera / piedra / reforzada | 1 | ✅ sí | 8 unidades del nivel | 60 | Ya existe con cuatro niveles: paja, madera, piedra, metal. |
| Pared con puerta | 1 | ✅ sí | 6 unidades del nivel | 45 | Ya existe. Falta la puerta con bisagras y candado del sistema de casas. |
| Techo | 1 | ✅ sí | 8 unidades del nivel | 40 | Ya existe. |
| Empalizada | 1 | ✅ sí | 6 unidades del nivel | 50 | Ya existe; en las aldeas ya se ve la versión de estacas talladas. |
| Puerta | 2 | ✅ sí | 2 tablas + 2 bisagras + 1 candado opcional | 3000 | Ya existe en las casas de la aldea (3000 de vida, candado, ganzúa, hacha, explosivos). |
| Portón | 3 | ⬜ falta | 10 tablas + 6 bisagras + 20 clavos | 6000 | Doble hoja; se refuerza con placas. |
| Ventana | 2 | ⬜ falta | 2 tablas + 1 vidrio | 150 | Con postigos que se cierran. |
| Escalera | 2 | ⬜ falta | 6 tablas + 8 clavos | 200 | Sube de piso a piso. |
| Torre | 4 | ⬜ falta | 60 bloques + 20 tablas + 10 lingotes | 12000 | Torre de piedra con almenas. |
| Muralla | 4 | ⬜ falta | 30 bloques + 10 mortero | 15000 | Tramo de 3 m. |
| Trampa | 2 | ⬜ falta | estacas + cuerda | 60 | Foso con estacas, trampa de oso, cuerda con campanas. |
| Puente | 2 | ⬜ falta | 12 tablas + 6 troncos | 400 | Cruza ríos y fosos. |
| Puerta levadiza | 5 | ⬜ falta | 6 tablas + 4 cadenas + 8 placas | 9000 | Se abre y cierra con un cabrestante. |
| Reja | 3 | ⬜ falta | 6 lingotes + 8 remaches | 2500 | Ve a través; difícil de romper. |
| Banderas | 2 | ⬜ falta | ver mobiliario | 30 | Estandartes de clan y reino. |
| Antorcha de pared | 1 | ⬜ falta | 1 antorcha + 1 clavo | 20 | Soporte fijo. |
| Torre de vigilancia | 3 | ✅ sí | 40 tablas + 10 troncos | 5000 | Los puestos de vigilancia ya están en el mapa. |

### K. Mobiliario y objetos de utilidad

| Objeto | Etapa | Materiales | Estación | Tiempo | Peso | Utilidad | Valor |
|---|---|---|---|---|---|---|---|
| Cartel | 1 | 2 Tabla, 1 Palo | A mano | 8 s | 3 | decorativo | 5 |
| Banco | 2 | 3 Tabla, 4 Clavo | Mesa de trabajo | 12 s | 5 | decorativo | 15 |
| Bandera | 2 | 4 Tela de lino, 2 Palo, 1 Tinte rojo | Mesa de sastre | 30 s | 3 | color 1 | 69 |
| Barril | 2 | 6 Tabla, 1 Lingote de hierro | Banco de carpintero | 30 s | 6 | cap 60 | 30 |
| Cama | 2 | 8 Tabla, 2 Paño de lana, 4 Lana, 8 Clavo | Banco de carpintero | 40 s | 25 | descanso 100 | 76 |
| Cofre | 2 | 8 Tabla, 2 Bisagra, 12 Clavo | Banco de carpintero | 30 s | 20 | casilleros 24 | 64 |
| Decoración | 2 | 2 Tabla, 1 Tela de lino | Mesa de trabajo | 15 s | 2 | decorativo | 20 |
| Estantería | 2 | 8 Tabla, 12 Clavo | Banco de carpintero | 30 s | 18 | casilleros 12 | 42 |
| Mapa | 2 | 1 Cuero curtido, 1 Sebo, 1 Carbón vegetal | Mesa de trabajo | 25 s | 0.2 | decorativo | 22 |
| Mesa | 2 | 6 Tabla, 8 Clavo | Mesa de trabajo | 25 s | 12 | decorativo | 29 |
| Perchero | 2 | 4 Palo, 2 Tabla, 4 Clavo | Mesa de trabajo | 15 s | 5 | casilleros 6 | 18 |
| Silla | 2 | 3 Tabla, 4 Clavo | Mesa de trabajo | 15 s | 4 | decorativo | 15 |
| Armario | 3 | 14 Tabla, 4 Bisagra, 20 Clavo | Banco de carpintero | 50 s | 40 | casilleros 18 | 114 |
| Mesa de herrería (mueble) | 3 | 10 Tabla, 4 Lingote de hierro | Mesa de trabajo | 45 s | 40 | decorativo | 90 |
| Soporte para armas | 3 | 6 Tabla, 6 Clavo, 1 Cuero curtido | Banco de carpintero | 25 s | 10 | casilleros 6 | 39 |

Las mesas de trabajo y de herrería como **estaciones** están en la sección 6; las de esta tabla son los muebles.

## 9. Recetas por estación

Índice rápido: qué se fabrica en cada lugar. Las cantidades y materiales completos están en las tablas de la sección 8.

**A mano** (21):  
Antorcha, Cama de paja, Cartel, Cerca, Cuerda, Garrote, Hacha de mano, Hacha de piedra, Honda, Lanza, Martillo de construcción, Mazo de madera, Pico de piedra, Dardos, Flechas de madera, Hilo de lino, Jabalinas, Semillas de lino, Semillas de trigo, Trampa para animales, Venda

**Fogata** (3):  
Carbón vegetal, Carne asada, Pescado asado

**Mesa de trabajo** (20):  
Tabla, Arco corto, Azada, Banco, Bebedero, Comedero, Cuchillo, Decoración, Hoz, Mapa, Mesa, Pala, Perchero, Regadera, Silla, Trineo, Flechas de hierro, Mesa de herrería (mueble), Pica, Virotes de ballesta

**Horno de arcilla** (5):  
Ladrillo, Lingote de bronce, Lingote de cobre, Lingote de estaño, Olla

**Banco de carpintero** (15):  
Arco largo, Asiento, Barril, Cajón de carga, Cama, Carreta pequeña de mano, Cofre, Eje, Escudo de madera, Escudo redondo, Estantería, Rueda de madera, Armario, Ballesta, Soporte para armas

**Telar** (2):  
Paño de lana, Tela de lino

**Curtiduría** (1):  
Cuero curtido

**Mesa de sastre** (37):  
Abrigo de piel, Arnés, Bandera, Bolsa, Botas, Botas de viaje, Camisa de lino, Cantimplora, Capa, Capa de viaje, Capucha, Capucha de tela, Casco de cuero, Chaleco de cuero, Cinturón, Guantes, Guantes de lana, Mochila, Pantalones de cuero, Pantalones de tela, Riendas, Ropa de campesino, Ropa de cuero, Ropa de invierno, Ropa de viaje, Saco, Sombrero, Tinte amarillo, Tinte azul, Tinte morado, Tinte negro, Tinte rojo, Tinte verde, Túnica, Vestido medieval, Ropa de comerciante, Ropa de noble 📜

**Mesa de albañil** (3):  
Bloque de piedra, Mortero, Roca pesada

**Horno de pan** (1):  
Pan

**Cocina** (2):  
Estofado, Queso

**Secadero** (2):  
Carne seca, Pescado seco

**Horno de fundición** (4):  
Lingote de hierro, Lingote de oro, Lingote de plata, Vidrio

**Yunque** (37):  
Clavo, Parrilla, Bisagra, Cabeza de hacha, Cadena, Cincel, Cuchillo de caza, Cuchillo de despiece, Daga, Enganche, Espada corta, Espada larga, Ganzúa 📜, Guadaña, Guadaña de guerra, Hacha de combate, Hacha de hierro, Herradura, Hoja de espada, Martillo de guerra, Martillo de herrero, Maza, Pico de hierro, Pieza de armadura, Placa metálica, Punta metálica, Remache, Sierra manual, Tenazas, Alabarda 📜, Espada bastarda 📜, Hacha de acero 📜, Hacha de dos manos 📜, Mandoble 📜, Martillo pesado 📜, Pico de acero 📜, Pieza de maquinaria

**Mesa de alquimia** (9):  
Ungüento, Barril de pólvora 📜, Botiquín medieval, Flechas incendiarias, Frasco, Lámpara de aceite, Pólvora 📜, Remedio, Proyectil incendiario 📜

**Mesa de armero** (15):  
Brazales, Casco de hierro, Chaleco reforzado, Coraza de hierro, Cota de malla, Cuero endurecido, Escudo de hierro, Escudo reforzado, Grebas, Hombreras, Armadura completa de placas 📜, Escudo grande de guerra 📜, Grebas metálicas 📜, Guanteletes 📜, Yelmo cerrado 📜

**Horno de acero** (1):  
Lingote de acero 📜

**Taller de máquinas** (13):  
Ariete 📜, Balista 📜, Ballesta pesada 📜, Catapulta pequeña 📜, Escalera de asalto 📜, Lanzapiedras 📜, Mantlet (escudo móvil) 📜, Proyectil de cadena 📜, Virotes grandes, Catapulta pesada 📜, Torre de asedio 📜, Trabuco 📜, Trebuchet 📜

**Taller de carretas** (8):  
Carreta de dos ruedas, Arado, Carreta de cuatro ruedas, Carro de transporte, Establo, Carreta de carga pesada 📜, Carro de guerra 📜, Carreta blindada 📜

**Corral de trabajo** (2):  
Corral, Gallinero

## 10. Dependencias entre objetos

### Del cero a un objeto: ejemplos

Qué hace falta (materias primas y estaciones) para llegar a objetos importantes, empezando de cero. Es la ruta que guía el diseño de las zonas de recursos del mapa.

| Objetivo | Materias primas totales | Estaciones necesarias | Pasos de fabricación |
|---|---|---|---|
| Hacha de piedra | 3 Fibra vegetal, 2 Piedra, 2 Palo | ninguna | Cuerda → Hacha de piedra |
| Hacha de hierro | 4 Hierro, 3 Fibra vegetal, 2 Carbón, 1 Tronco | Mesa de trabajo, Horno de fundición, Yunque | Lingote de hierro → Tabla → Cuerda → Hacha de hierro |
| Espada larga | 8 Hierro, 6 Carbón, 1 Piel cruda, 1 Sal, 1 Sebo, 1 Tronco | Mesa de trabajo, Curtiduría, Horno de fundición, Yunque | Lingote de hierro → Cuero curtido → Tabla → Espada larga |
| Hacha de acero | 8 Hierro, 8 Carbón, 1 Tronco, 1 Piel cruda, 1 Sal, 1 Sebo | Mesa de trabajo, Curtiduría, Yunque, Horno de fundición, Horno de acero | Lingote de hierro → Lingote de acero → Tabla → Cuero curtido → Hacha de acero |
| Cota de malla | 24 Hierro, 12 Carbón | Horno de fundición, Yunque, Mesa de armero | Lingote de hierro → Remache → Cota de malla |
| Armadura completa de placas | 74 Hierro, 45 Carbón, 4 Piel cruda, 4 Sal, 4 Sebo | Curtiduría, Yunque, Mesa de armero, Horno de fundición, Horno de acero | Lingote de hierro → Placa metálica → Remache → Pieza de armadura → Lingote de acero → Cuero curtido → Cadena → Armadura completa de placas |
| Arco largo | 9 Fibra vegetal, 1 Tronco, 1 Resina | Mesa de trabajo, Banco de carpintero | Tabla → Cuerda → Arco largo |
| Carreta de dos ruedas | 14 Tronco, 12 Fibra vegetal, 10 Hierro, 5 Carbón | Mesa de trabajo, Banco de carpintero, Yunque, Horno de fundición, Taller de carretas | Tabla → Lingote de hierro → Clavo → Rueda de madera → Eje → Cuerda → Carreta de dos ruedas |
| Carreta de carga pesada | 50 Hierro, 35 Tronco, 25 Carbón | Mesa de trabajo, Banco de carpintero, Yunque, Horno de fundición, Taller de carretas | Tabla → Lingote de hierro → Clavo → Rueda de madera → Eje → Cadena → Carreta de carga pesada |
| Barril de pólvora | 15 Tronco, 12 Salitre, 8 Azufre, 3 Fibra vegetal, 2 Hierro, 1 Carbón | Mesa de trabajo, Fogata, Banco de carpintero, Mesa de alquimia, Horno de fundición | Tabla → Lingote de hierro → Barril → Carbón vegetal → Pólvora → Cuerda → Barril de pólvora |
| Catapulta pequeña | 45 Fibra vegetal, 20 Hierro, 15 Tronco, 10 Carbón, 4 Piel cruda, 4 Sal, 4 Sebo | Mesa de trabajo, Curtiduría, Yunque, Horno de fundición, Taller de máquinas | Tabla → Cuerda → Lingote de hierro → Bisagra → Remache → Pieza de maquinaria → Cuero curtido → Catapulta pequeña |
| Trebuchet | 120 Fibra vegetal, 60 Hierro, 45 Tronco, 30 Carbón, 30 Piedra | Mesa de trabajo, Mesa de albañil, Yunque, Horno de fundición, Taller de máquinas | Tabla → Cuerda → Lingote de hierro → Bisagra → Remache → Pieza de maquinaria → Cadena → Bloque de piedra → Trebuchet |

### Los materiales que más se usan

| Material | Se usa en N recetas | Ejemplos |
|---|---|---|
| Tabla | 72 | Rueda de madera, Hacha de hierro, Hacha de acero, Pico de hierro |
| Cuero curtido | 58 | Hacha de acero, Pico de acero, Cuchillo de caza, Cuchillo de despiece |
| Cuerda | 45 | Hacha de piedra, Hacha de mano, Hacha de hierro, Pico de piedra |
| Lingote de hierro | 43 | Lingote de acero, Clavo, Bisagra, Cadena |
| Palo | 24 | Hacha de piedra, Hacha de mano, Pico de piedra, Martillo de construcción |
| Remache | 22 | Pieza de armadura, Pieza de maquinaria, Sierra manual, Tenazas |
| Clavo | 22 | Rueda de madera, Torre de asedio, Escalera de asalto, Mantlet (escudo móvil) |
| Hilo de lino | 20 | Tela de lino, Ropa de cuero, Chaleco de cuero, Pantalones de cuero |
| Tela de lino | 14 | Capucha, Camisa de lino, Pantalones de tela, Túnica |
| Lingote de acero | 12 | Hacha de acero, Pico de acero, Espada bastarda, Mandoble |
| Carbón | 11 | Lingote de hierro, Lingote de plata, Lingote de oro, Lingote de acero |
| Tronco | 10 | Tabla, Carbón vegetal, Eje, Mazo de madera |
| Paño de lana | 10 | Capa de viaje, Vestido medieval, Ropa de comerciante, Ropa de noble |
| Cadena | 10 | Ballesta pesada, Armadura completa de placas, Catapulta pesada, Trebuchet |
| Sebo | 9 | Cuero curtido, Flechas incendiarias, Cuero endurecido, Abrigo de piel |
| Sal | 8 | Cuero curtido, Tinte morado, Remedio, Pan |
| Rueda de madera | 8 | Mantlet (escudo móvil), Carreta pequeña de mano, Carreta de dos ruedas, Carreta de cuatro ruedas |
| Pieza de maquinaria | 8 | Ballesta pesada, Catapulta pequeña, Catapulta pesada, Trebuchet |

Estos son los cuellos de botella de la economía: quien controle el hierro, la tabla y el cuero controla casi todo lo demás. Por eso las minas y los bosques son territorios disputables y pagan tributo al rey.

### Objetos sin salida

Los materiales que no se usan en ninguna receta se venden a NPC o se consumen (comida, remedios): Huevo.

## 11. Calidad y personalización

Cinco calidades que escalan las estadísticas del objeto (daño, protección, durabilidad) y su valor:

| Calidad | Nivel | Estadísticas | Durabilidad | Valor | Cómo se ve |
|---|---|---|---|---|---|
| Rudimentaria | 0 | ×0,80 | ×0,70 | ×0,60 | Gris apagado, marcas de martillo. |
| Común | 1 | ×1,00 | ×1,00 | ×1,00 | Normal. |
| Buena | 2 | ×1,10 | ×1,20 | ×1,40 | Borde pulido. |
| Superior | 3 | ×1,25 | ×1,45 | ×2,00 | Brillo y detalles grabados. |
| Excepcional | 4 | ×1,50 | ×1,80 | ×3,50 | Aura tenue; el nombre del artesano grabado. |

**Cómo se decide la calidad.** Al terminar una fabricación se calcula un puntaje:

```
puntaje = nivel_profesión × 0,5  +  bono_estación  +  bono_materiales  +  azar(−10 a +10)
```

| Factor | Valores |
|---|---|
| Nivel de profesión (0 a 100) | Cada nivel suma 0,5 puntos (máximo 50). |
| Bono de estación | Estación de la etapa de la receta: +0; de etapa superior: +5 a +10; estación mejorada (ej. yunque con martillo de acero): +5. |
| Bono de materiales | Materiales de calidad Buena o superior: +3 por material de ese nivel (máximo +15). |
| Azar | −10 a +10 por fabricación. |

| Puntaje | Calidad |
|---|---|
| menos de 15 | Rudimentaria |
| 15 a 34 | Común |
| 35 a 54 | Buena |
| 55 a 74 | Superior |
| 75 o más | Excepcional |

Un herrero experimentado (nivel 80, estación mejorada, buenos materiales) casi siempre produce calidad Superior o Excepcional; un principiante, Común o Rudimentaria. Los objetos que no se gastan (muebles, ropa de decoración) también tienen calidad.

**Personalización.** Ropa y banderas se pueden **teñir** (se gasta un tinte al fabricar y se elige el color); las armas y armaduras Excepcionales llevan grabado el nombre de quien las hizo; los muebles se colocan y se pueden rotar.

## 12. Economía y profesiones

### Valor de un objeto

```
valor = ( suma(valor de los materiales)  +  segundos de fabricación × 0,05 )  ×  1,2  ÷  cantidad que produce
```
Las materias primas tienen un valor fijo (por ejemplo Palo 1, Hierro 4, Plata 12, Oro 25). Todo lo demás se calcula de su receta, así que **cuando se cambia un precio o una receta, el valor de lo que depende de ella se actualiza solo**. La **Moneda** vale 1.

### Compra y venta

| Operación | Precio |
|---|---|
| Un comerciante NPC vende al jugador | valor × 1,30 × factor de escasez de la región |
| Un comerciante NPC compra al jugador | valor × 0,50 × factor de demanda |
| Entre jugadores | Libre (cartel, cofre de venta). |
| Calidad | Multiplica el precio según la tabla de la sección 11. |
| Impuesto de mercado | El rey fija un porcentaje (0 a 90 %) que se descuenta de cada venta dentro de su reino; va al tesoro real, igual que el tributo de recolección. |

Los factores de escasez y demanda se calculan por región y suben cuando falta un recurso (por eso viajar y comerciar tiene sentido).

### Ejemplos de valores

| Objeto | Valor (monedas) | Peso (kg) |
|---|---|---|
| Hacha de piedra | 10 | 2.5 |
| Hacha de hierro | 44 | 3 |
| Hacha de acero | 128 | 3 |
| Espada corta | 79 | 1.2 |
| Espada larga | 98 | 1.6 |
| Mandoble | 264 | 3 |
| Cota de malla | 236 | 10 |
| Armadura completa de placas | 1038 | 22 |
| Arco largo | 22 | 1 |
| Ballesta | 62 | 3 |
| Carreta de dos ruedas | 173 | 60 |
| Carreta de carga pesada | 642 | 260 |
| Barril de pólvora | 308 | 10 |
| Catapulta pequeña | 392 | 220 |
| Trebuchet | 1087 | 1200 |
| Ropa de noble | 166 | 1.4 |
| Ganzúa | 19 | 0.1 |
| Pan | 13 | 0.4 |
| Botiquín medieval | 74 | 1 |

### Profesiones

Cada fabricación da experiencia a la profesión de la receta: `experiencia = segundos × etapa`. Con la experiencia se sube de nivel (0 a 100):

| Profesión | Qué fabrica | Recetas |
|---|---|---|
| Herrero | Lingotes, herramientas y armas de metal, piezas, herrajes. | 37 |
| Carpintero | Tablas, mobiliario, carretas, máquinas de madera, estructuras. | 31 |
| Curtidor | Cuero curtido, armaduras de cuero, arneses, bolsas. | 17 |
| Sastre | Telas, ropa civil, capas, gambesones, banderas. | 26 |
| Albañil | Ladrillos, piedra tallada, murallas, torres, hornos. | 5 |
| Agricultor | Cultivos, herramientas de campo, corrales, ganadería. | 11 |
| Cocinero | Comidas, conservas, secado, bebidas. | 7 |
| Alquimista | Pólvora, ungüentos, remedios, proyectiles especiales. | 11 |
| Armero | Armas y armaduras de calidad, máquinas de guerra, munición. | 38 |

| Beneficio por nivel | Efecto |
|---|---|
| Calidad | +0,5 puntos de puntaje por nivel (sección 11). |
| Velocidad | −0,3 % de tiempo de fabricación por nivel (hasta −30 %). |
| Recetas | Algunas recetas piden un nivel mínimo (por ejemplo, armadura de placas pide herrero 40). |
| Enseñanza | Con nivel 50 se pueden enseñar planos a otros jugadores. |

Un jugador puede aprender todas las profesiones, pero la experiencia es de cada una: **especializarse** produce mejores objetos y abre una economía donde los artesanos viven de vender y de recibir encargos. Los NPC artesanos ofrecen servicios (reparar, enseñar planos) por monedas.

## 13. Mochila: tirar, dividir, mover y equipar

**Casilleros.** La mochila tiene **30 casilleros**: los **6 primeros son la barra rápida** (teclas 1 a 6) y los otros 24 la mochila. Mochilas y bolsas del catálogo suman casilleros más adelante. Un casillero guarda un solo tipo de objeto; los apilables llegan hasta su `stack`; las herramientas, armas y armaduras no se apilan.

| Acción | Cómo se hace | Qué pasa | Estado |
|---|---|---|---|
| **Mover** | Arrastrar un casillero sobre otro. | Si el destino está vacío, lo deja ahí. Si tiene el mismo objeto apilable, se suman hasta el máximo del stack. Si tiene otro objeto (o el stack está lleno), se **intercambian**. | ✅ E2 |
| **Dividir** | Clic derecho → «Dividir…». | Un selector de cantidad separa parte del stack en otro casillero. Solo objetos apilables con 2 o más. | ✅ E2 |
| **Tirar** | Clic derecho → «Tirar 1» o «Tirar todo»; tecla Q (tira 1 del casillero activo) o Ctrl+Q (todo); arrastrar el objeto fuera de la mochila. | El objeto cae delante del jugador como objeto suelto y **cualquiera puede recogerlo**; espera 3 segundos antes de poder levantarse (para poder alejarse). Conserva calidad y desgaste. La llave de una casa no se puede tirar. | ✅ E2 |
| **Equipar** | Doble clic o clic derecho → «Equipar» sobre una herramienta o arma; teclas 1 a 6 para la barra rápida. | Una herramienta pasa a la mano y habilita su acción (el hacha tala, el barril se coloca con clic, la ganzúa abre con E). Si estaba en la mochila, se cambia de lugar con el casillero activo. **El barril de pólvora y la ganzúa solo funcionan equipados.** Las prendas se equipan en E9. | ✅ E2 (mano) · ⬜ E9 (cuerpo) |
| **Usar** | Doble clic o clic derecho → «Usar» sobre comida, vendas o remedios. | Se consume 1 y se aplica el efecto. | ⬜ E11 |
| **Mover rápido** | Mayús + clic izquierdo. | Manda el objeto de la barra rápida a la mochila o al revés; con un cofre abierto, entre la mochila y el cofre. | ⬜ pendiente |
| **Fabricar** | Panel «Fabricar» junto a la mochila: elegir receta y apretar el botón. | Verifica materiales, muestra una barra de progreso y entrega el resultado. Los materiales faltantes se ven en rojo. | ✅ E4 (a mano) |

**Reglas.** Sin lugar, lo que se recolecta o fabrica se tira al suelo cerca del jugador (nunca se pierde). Si se acaba lo que tenías en la mano (último barril, ganzúa rota, herramienta rota), el casillero queda vacío y las manos libres; con el mouse o las teclas 1 a 6 se elige otra cosa. Los objetos «de misión» como la llave de una casa no se pueden tirar.

**Equipamiento.** El panel muestra los lugares del cuerpo: cabeza, hombros, torso, manos, cintura, piernas, pies, espalda y escudo. En la etapa E2 solo funciona la **mano** (el casillero activo de la barra rápida); los demás lugares se activan en E9.

**Peso.** Cada objeto tiene peso. Pasado el límite de carga (60 kg base, más con mochila) el jugador se mueve más lento. Se activa en la etapa E3.

## 14. Plan de implementación por etapas y registro de avance

Cada etapa se implementa, se prueba con pruebas automáticas y **se verifica antes de pasar a la siguiente**. Este registro se actualiza a medida que se termina cada una (`tools/catalogo/datos_estado.py`).

| Etapa | Nombre | Estado |
|---|---|---|
| E0 | Diseño y catálogo | ✅ hecho |
| E1 | Datos en Resources + registro + mochila de casilleros | ✅ hecho |
| E2 | Acciones de la mochila: tirar, dividir, mover, equipar | ✅ hecho |
| E3 | Durabilidad y estadísticas de herramientas | ⬜ pendiente |
| E4 | Crafteo a mano | ✅ hecho |
| E5 | Estaciones de trabajo | ⬜ pendiente |
| E6 | Progresión y planos | ⬜ pendiente |
| E7 | Calidad y profesiones | ⬜ pendiente |
| E8 | Armas y armaduras | ⬜ pendiente |
| E9 | Ropa, equipamiento y personalización | ⬜ pendiente |
| E10 | Transporte | ⬜ pendiente |
| E11 | Agricultura, ganadería, cocina y medicina | ⬜ pendiente |
| E12 | Máquinas de guerra y asedio | ⬜ pendiente |
| E13 | Economía y comercio | ⬜ pendiente |

### E0 · Diseño y catálogo — ✅ hecho

**Contenido:** Documento de diseño, catálogo completo (objetos, materiales, recetas, estaciones, etapas), generador de datos y Resources de Godot.

**Cómo se verifica:** El generador valida el catálogo (materiales y estaciones existen, sin ciclos de recetas) y genera los Resources.

### E1 · Datos en Resources + registro + mochila de casilleros — ✅ hecho

**Contenido:** ItemData, RecipeData, StationData y un registro (Items) que los carga. ItemDB pasa a leer del registro. La mochila guarda casilleros reales (objeto, cantidad, calidad, durabilidad) y mantiene la API vieja (add, remove, get_count).

**Cómo se verifica:** tests/crafting_data_test.gd (los .tres cargan, ids únicos, referencias válidas) y tests/inventory_test.gd (apilar, dividir, mover, tirar). Todos los tests viejos siguen pasando.

### E2 · Acciones de la mochila: tirar, dividir, mover, equipar — ✅ hecho

**Contenido:** Interfaz con mouse: arrastrar y soltar, doble clic para equipar, menú contextual (Equipar, Dividir…, Tirar 1, Tirar todo), barra rápida de 6 casilleros con teclas 1 a 6, Q para tirar. Lo que se tira aparece en el suelo y se puede recoger. El barril de pólvora y la ganzúa hay que equiparlos para usarlos.

**Cómo se verifica:** tests/inventory_test.gd (acciones) y tests/inventory_ui_test.gd (la interfaz responde a cada acción).

### E3 · Durabilidad y estadísticas de herramientas — ⬜ pendiente

**Contenido:** Las herramientas se gastan y se rompen. Velocidad, daño y eficiencia salen del objeto equipado (hacha de piedra vs hierro). Reparación.

**Cómo se verifica:** Test de desgaste, ruptura y rendimiento por material.

### E4 · Crafteo a mano — ✅ hecho

**Contenido:** Motor de fabricación (verificar materiales, descontar, tiempo con barra de progreso, entregar). Panel «Fabricar» al lado de la mochila. Fibra vegetal que sueltan los arbustos. 11 recetas sin estación activas: cuerda, hacha de piedra, hacha de mano, pico de piedra, martillo, mazo, garrote, lanza, jabalinas, cerca y cama de paja.

**Cómo se verifica:** tests/crafting_test.gd: fabricar, materiales insuficientes, mochila llena, cancelar.

### E5 · Estaciones de trabajo — ⬜ pendiente

**Contenido:** Fogata, mesa de trabajo, horno de arcilla, banco de carpintero... como piezas del sistema de construcción. El menú de crafteo muestra las recetas de la estación cercana.

**Cómo se verifica:** Test de cercanía de estación y de recetas por estación.

### E6 · Progresión y planos — ⬜ pendiente

**Contenido:** Etapas tecnológicas con hitos, planos que se aprenden (hallazgos, maestros artesanos), recetas bloqueadas.

**Cómo se verifica:** Test de desbloqueo.

### E7 · Calidad y profesiones — ⬜ pendiente

**Contenido:** Cinco calidades, experiencia por profesión, bonificaciones.

**Cómo se verifica:** Test de cálculo de calidad y de experiencia.

### E8 · Armas y armaduras — ⬜ pendiente

**Contenido:** Estadísticas de combate, tipos de daño, penalización de movimiento, escudos. Requiere el sistema de combate.

**Cómo se verifica:** Tests de daño y protección.

### E9 · Ropa, equipamiento y personalización — ⬜ pendiente

**Contenido:** Casilleros de cuerpo, abrigo, estatus social, tintes y colores.

**Cómo se verifica:** Test de equipamiento y abrigo.

### E10 · Transporte — ⬜ pendiente

**Contenido:** Carretas tiradas por caballos, carga, arneses.

**Cómo se verifica:** Test de carga y tracción.

### E11 · Agricultura, ganadería, cocina y medicina — ⬜ pendiente

**Contenido:** Cultivos, corrales, comida, conservas, vendas y remedios.

**Cómo se verifica:** Tests de cultivo y cocina.

### E12 · Máquinas de guerra y asedio — ⬜ pendiente

**Contenido:** Catapultas, trebuchet, ariete, torres. Tripulación de varios jugadores.

**Cómo se verifica:** Tests de montaje y daño a estructuras.

### E13 · Economía y comercio — ⬜ pendiente

**Contenido:** Precios, comerciantes NPC, mercados, impuestos del reino sobre ventas.

**Cómo se verifica:** Tests de precios.

## 15. Decisiones abiertas y cambios

### Decisiones tomadas en este diseño

- Se mantiene el nombre `Hierro` para el mineral (como hoy) y se llama `Lingote de hierro` al metal fundido. Las piezas de construcción de nivel «metal» siguen costando `Hierro`.
- Las herramientas hoy infinitas pasan a ser objetos con durabilidad. Para no cambiar la experiencia, el jugador arranca con hacha, pico y martillo de piedra, y la durabilidad se activa en la etapa E3.
- La fibra vegetal es el recurso nuevo más simple: se saca de arbustos y pasto alto y alcanza para la primera cuerda y las primeras herramientas.
- Las recetas con estación solo se activan cuando esa estación existe como pieza construible (etapa E5).
- El bronce (cobre + estaño) existe como material decorativo y de monedas; no hay edad del bronce separada.

### Decisiones abiertas (a definir con el equipo)

- ¿El jugador empieza con las herramientas de piedra, o de verdad sin nada (la primera hacha se hace con piedra y fibra recolectadas a mano)? Hoy se asume lo primero; cambiarlo es un ajuste del equipo inicial.
- Valores de peso y límite de carga: hay que probarlos jugando.
- Cuánto tarda cada hito de etapa: depende de la distancia entre minas y de cuántos jugadores haya.
- Si los planos se pueden comerciar entre jugadores o solo enseñar.
- Qué parte de la economía (precios NPC) va por región y cuál es global.

### Registro de cambios

| Fecha | Cambio |
|---|---|
| 2026-12-06 | E0: documento y catálogo completo (231 objetos, 201 recetas, 20 estaciones). Generador de datos, Resources de Godot y registro de avance. |
| 2026-12-06 | E1: Resources + registro `Items` + `ItemDB` como fachada. Mochila con 30 casilleros reales (API vieja conservada). |
| 2026-12-06 | E2: arrastrar, dividir, tirar y equipar. Barra rápida de 6 casilleros. Las herramientas dejaron de ser infinitas por defecto: el jugador arranca con hacha, pico y martillo de piedra en la barra. El barril de pólvora y la ganzúa pasan a la mochila y hay que equiparlos. |
| 2026-12-06 | E4: motor de fabricación y panel «Fabricar». Los arbustos sueltan 3 de fibra vegetal. 11 recetas activas. |

