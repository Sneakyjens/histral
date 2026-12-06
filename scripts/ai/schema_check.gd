class_name SchemaCheck
extends RefCounted
## Winziger JSON-Schema-Prüfer. Kennt nur: type, required, properties, items,
## enum, maxLength, minLength, maxItems, minItems. Bewusst kein vollständiger Validator.
## Gibt "" zurück, wenn alles passt, sonst eine kurze Fehlermeldung mit Pfad.


static func validate(value: Variant, schema: Dictionary, path := "$") -> String:
	var schema_type := str(schema.get("type", ""))
	if not schema_type.is_empty() and not _type_matches(value, schema_type):
		return "%s: expected %s" % [path, schema_type]
	if schema.has("enum") and not (value in schema["enum"]):
		return "%s: value not allowed" % path

	if value is String:
		var text: String = value
		if schema.has("maxLength") and text.length() > int(schema["maxLength"]):
			return "%s: longer than %d" % [path, int(schema["maxLength"])]
		if schema.has("minLength") and text.length() < int(schema["minLength"]):
			return "%s: shorter than %d" % [path, int(schema["minLength"])]

	if value is Array:
		var items: Array = value
		if schema.has("maxItems") and items.size() > int(schema["maxItems"]):
			return "%s: more than %d items" % [path, int(schema["maxItems"])]
		if schema.has("minItems") and items.size() < int(schema["minItems"]):
			return "%s: fewer than %d items" % [path, int(schema["minItems"])]
		if schema.has("items"):
			for i in items.size():
				var problem := validate(items[i], schema["items"], "%s[%d]" % [path, i])
				if not problem.is_empty():
					return problem

	if value is Dictionary:
		var object: Dictionary = value
		for key in schema.get("required", []):
			if not object.has(key):
				return "%s: missing '%s'" % [path, key]
		var properties: Dictionary = schema.get("properties", {})
		for key in properties:
			if object.has(key):
				var problem := validate(object[key], properties[key], "%s.%s" % [path, key])
				if not problem.is_empty():
					return problem
	return ""


static func _type_matches(value: Variant, schema_type: String) -> bool:
	match schema_type:
		"object":
			return value is Dictionary
		"array":
			return value is Array
		"string":
			return value is String
		"number":
			return value is float or value is int
		"integer":
			return value is int or (value is float and is_equal_approx(value, round(value)))
		"boolean":
			return value is bool
		"null":
			return value == null
	return true
