extends Node
## Registro de las casas de la aldea: quién las alquila, hasta cuándo y con qué llave.
## TODA la lógica de comprar/alquilar pasa por acá, así más adelante, con servidor, estas funciones
## se vuelven pedidos al servidor sin reescribir las puertas ni los carteles.

signal changed(house_id: int)
signal notice(text: String)
signal intrusion(house_id: int, kind: String, attacker_id: String)   # alguien ataca una puerta ajena

const PRICE := 50              # monedas por período de alquiler
const DAYS := 7                # días de juego que dura cada alquiler
const COIN := "Moneda"
const REPAIR_COST := 20        # troncos para reponer una puerta destruida (es una puerta reforzada)
const REPAIR_ITEM := "Tronco"
const LOCAL_PLAYER := "jugador_1"   # mientras no haya multijugador

var day_night                  # para saber en qué día estamos
var houses: Array = []         # [{"state", "owner", "expires", "door", "sign"}]
var _check_t := 0.0
const ALERT_COOLDOWN := 20.0   # segundos entre avisos de la misma casa


func register(door, sign_post) -> int:
	houses.append({"state": "libre", "owner": "", "expires": 0, "door": door, "sign": sign_post, "renter": null})
	return houses.size() - 1


func player_id(_player) -> String:
	return LOCAL_PLAYER


## Una puerta ajena está siendo atacada. Avisa al dueño (como mucho cada ALERT_COOLDOWN segundos por casa).
## kind: "golpes", "ganzúa" o "explosión". El dueño no se avisa a sí mismo.
func report_intrusion(id: int, kind: String, attacker_id: String) -> void:
	if is_free(id):
		return
	var h: Dictionary = houses[id]
	if attacker_id == String(h["owner"]):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(h.get("last_alert", -1000.0)) < ALERT_COOLDOWN:
		return
	h["last_alert"] = now
	intrusion.emit(id, kind, attacker_id)
	if String(h["owner"]) == LOCAL_PLAYER:    # con servidor, esto le llega al dueño donde esté
		var msg := {"golpes": "¡Están golpeando la puerta de tu casa %d!", "ganzúa": "¡Están forzando la cerradura de tu casa %d!",
			"explosión": "¡Explotó algo en la puerta de tu casa %d!"}
		notice.emit(String(msg.get(kind, "¡Atacan la puerta de tu casa %d!")) % (id + 1))


func key_name(id: int) -> String:
	return "Llave de la casa %d" % (id + 1)


func is_free(id: int) -> bool:
	return houses[id]["state"] == "libre"


func owner_of(id: int) -> String:
	return String(houses[id]["owner"])


func is_owner(id: int, player) -> bool:
	return not is_free(id) and owner_of(id) == player_id(player)


## ¿Tiene la llave de esta casa? (hay que ser el inquilino y llevarla en la mochila)
func has_key(id: int, player) -> bool:
	return is_owner(id, player) and player.inventory.get_count(key_name(id)) > 0


func days_left(id: int) -> int:
	if is_free(id) or day_night == null:
		return 0
	return maxi(0, int(houses[id]["expires"]) - int(day_night.day))


func houses_of(player) -> int:
	var n := 0
	for i in houses.size():
		if is_owner(i, player):
			n += 1
	return n


## Alquila la casa, o renueva el alquiler si ya es tuya. Devuelve "" si salió bien o el motivo si no.
func rent(id: int, player) -> String:
	var h: Dictionary = houses[id]
	if h["state"] != "libre" and not is_owner(id, player):
		return "Esta casa ya está alquilada"
	if h["state"] == "libre" and houses_of(player) >= 1:
		return "Ya tenés una casa alquilada"
	if player.inventory.get_count(COIN) < PRICE:
		return "Te faltan monedas (%d)" % PRICE
	player.inventory.remove(COIN, PRICE)
	if h["state"] == "libre":
		h["state"] = "alquilada"
		h["owner"] = player_id(player)
		h["renter"] = player
		h["expires"] = int(day_night.day) + DAYS
		player.inventory.add(key_name(id))
		(h["door"] as Node).on_rented()
		notice.emit("Alquilaste la casa %d por %d días" % [id + 1, DAYS])
	else:
		h["expires"] = int(h["expires"]) + DAYS
		notice.emit("Alquiler renovado: %d días más" % DAYS)
	changed.emit(id)
	return ""


## El inquilino repone la puerta destruida con troncos.
func repair(id: int, player) -> String:
	if not is_owner(id, player):
		return "No es tu casa"
	var door = houses[id]["door"]
	if not door.broken:
		return "La puerta está entera"
	if player.inventory.get_count(REPAIR_ITEM) < REPAIR_COST:
		return "Necesitás %d %s" % [REPAIR_COST, REPAIR_ITEM]
	player.inventory.remove(REPAIR_ITEM, REPAIR_COST)
	door.repair()
	notice.emit("Puerta repuesta")
	changed.emit(id)
	return ""


## Libera la casa (venció el alquiler).
func release(id: int) -> void:
	var h: Dictionary = houses[id]
	# La llave deja de servir: se la saca de la mochila del inquilino
	var renter = h.get("renter")
	if renter != null and is_instance_valid(renter):
		var n: int = renter.inventory.get_count(key_name(id))
		if n > 0:
			renter.inventory.remove(key_name(id), n)
	h["renter"] = null
	h["state"] = "libre"
	h["owner"] = ""
	h["expires"] = 0
	(h["door"] as Node).on_released()
	changed.emit(id)


func check_expiry() -> void:
	if day_night == null:
		return
	for i in houses.size():
		var h: Dictionary = houses[i]
		if h["state"] != "libre" and int(day_night.day) >= int(h["expires"]):
			release(i)
			notice.emit("Venció el alquiler de la casa %d" % (i + 1))


func _process(delta: float) -> void:
	_check_t += delta
	if _check_t >= 1.0:
		_check_t = 0.0
		check_expiry()
