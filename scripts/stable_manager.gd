extends Node
## Registro de caballos y carretas: quién es dueño de qué, cuánto cuestan y quién puede usarlos.
## Igual que PropertyManager, TODA la lógica de comprar y domar pasa por acá, así más adelante, con servidor,
## estas funciones se vuelven pedidos al servidor sin reescribir los caballos ni las carretas.
##
## Reglas:
## - Caballo salvaje (tamed = false): no se puede montar ni enganchar hasta domarlo (mantener E, ver horse.gd).
##   Al domarlo pasa a ser del que lo domó.
## - Caballo de la aldea (tamed = true, owner_id = ""): lo puede usar cualquiera.
## - Carreta a la venta (for_sale = true): hay que comprarla; al comprarla pasa a ser del comprador.
## - Un caballo o una carreta con dueño solo los usa su dueño.

const COIN := "Moneda"
const LOCAL_PLAYER := "jugador_1"     # mientras no haya multijugador (es el mismo id que usa PropertyManager)


func _ready() -> void:
	add_to_group("stable_manager")


func player_id(_player) -> String:
	return LOCAL_PLAYER


## ¿Puede este jugador montar o enganchar este caballo?
func can_use_horse(horse, player) -> bool:
	if not horse.tamed:
		return false
	return String(horse.owner_id) == "" or String(horse.owner_id) == player_id(player)


## ¿Puede este jugador manejar, cargar o enganchar esta carreta?
func can_use_cart(cart, player) -> bool:
	if cart.for_sale:
		return false
	return String(cart.owner_id) == "" or String(cart.owner_id) == player_id(player)


## El jugador terminó de domar un caballo salvaje: pasa a ser suyo.
func tame(horse, player) -> void:
	horse.tamed = true
	horse.owner_id = player_id(player)
	_say(player, "¡Domaste al caballo! Ahora es tuyo")


## Compra una carreta que está a la venta. Devuelve "" si salió bien o el motivo si no.
func buy_cart(cart, player) -> String:
	if not cart.for_sale:
		return "Esta carreta ya tiene dueño"
	var price: int = int(cart.price)
	if player.inventory.get_count(COIN) < price:
		return "Te faltan monedas (%d)" % price
	player.inventory.remove(COIN, price)
	cart.owner_id = player_id(player)
	cart.for_sale = false
	cart.refresh_sign()
	_say(player, "Compraste la carreta por %d monedas" % price)
	return ""


func _say(player, text: String) -> void:
	if player != null and player.builder != null:
		player.builder.notice.emit(text)
