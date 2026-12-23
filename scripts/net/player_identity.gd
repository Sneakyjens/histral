class_name PlayerIdentity
extends RefCounted
## Wer bin ich, über Verbindungen hinweg? Ein Schlüsselpaar statt Konto und Passwort.
## Der Server kennt nur den öffentlichen Teil. Beim Beitreten unterschreibt der Client eine
## Zufallszahl; das Geheimnis verlässt den Rechner nie. Wer die Datei verliert, verliert den Charakter.

const PATH := "user://identity.key"
const BITS := 2048
const MAX_PEM := 700  # ein öffentlicher 2048-Bit-Schlüssel hat rund 450 Zeichen
const PURPOSE := "histral-join-v1|"

var public_pem := ""
var _key: CryptoKey


static func load_or_create(path := PATH) -> PlayerIdentity:
	var me := PlayerIdentity.new()
	me._key = CryptoKey.new()
	var stored := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	if not (stored.begins_with("-----BEGIN") and me._key.load_from_string(stored) == OK):
		if FileAccess.file_exists(path):
			# Unlesbar: nicht überschreiben, vielleicht lässt sich die Datei noch retten
			DirAccess.rename_absolute(path, path + ".broken-%d" % int(Time.get_unix_time_from_system()))
		me._key = Crypto.new().generate_rsa(BITS)
		if me._key.save(path) != OK:
			push_warning("Could not save your character key. This character will be lost when you quit.")
	me.public_pem = me._key.save_to_string(true)
	return me


func sign(nonce: PackedByteArray) -> PackedByteArray:
	return Crypto.new().sign(HashingContext.HASH_SHA256, _digest(nonce), _key)


## Öffentliche Kennung des Charakters: aus dem Schlüssel berechnet, daher nicht wählbar.
static func id_of(pem: String) -> String:
	return "c_" + pem.strip_edges().sha256_text().left(20)


## Der öffentliche Schlüssel in einheitlicher Schreibweise, leer wenn unbrauchbar.
## Ohne das ergäbe ein zusätzliches Leerzeichen einen zweiten Charakter.
static func clean(pem: String) -> String:
	if pem.length() > MAX_PEM or not pem.begins_with("-----BEGIN PUBLIC KEY-----"):
		return ""
	var key := CryptoKey.new()
	return key.save_to_string(true) if key.load_from_string(pem, true) == OK else ""


static func verify(pem: String, nonce: PackedByteArray, signature: PackedByteArray) -> bool:
	var key := CryptoKey.new()
	if signature.is_empty() or signature.size() > 512 or key.load_from_string(pem, true) != OK:
		return false
	return Crypto.new().verify(HashingContext.HASH_SHA256, _digest(nonce), signature, key)


static func _digest(nonce: PackedByteArray) -> PackedByteArray:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(PURPOSE.to_utf8_buffer() + nonce)
	return hashing.finish()
