class_name ConsoleSettingValue
extends RefCounted
## The console's setting syntax. The current value supplies the type, and a
## non-empty list of labels makes an integer a choice from that list.

## What `set KEY` can take: its choices, on and off, or nothing to list.
static func choices(cur: Variant, labels: Array) -> Array:
	if not labels.is_empty():
		var out := []
		for l: Variant in labels:
			out.append(String(l).to_lower().replace(" ", "_"))
		return out
	if cur is bool:
		return ["on", "off"]
	return []


## A typed value as the setting's own kind (null: it isn't one).
static func parse(s: String, cur: Variant, labels: Array) -> Variant:
	var t := s.strip_edges().to_lower()
	if cur is bool:
		if t in ["on", "true", "yes", "1"]:
			return true
		if t in ["off", "false", "no", "0"]:
			return false
		return null
	if cur is int:
		if not labels.is_empty():
			var flat := t.replace("_", "").replace(" ", "")
			var hits := []
			for i in labels.size():
				var l := String(labels[i]).to_lower().replace(" ", "")
				if l == flat:
					return i
				if l.begins_with(flat):
					hits.append(i)
			if hits.size() == 1:
				return hits[0]
			if t.is_valid_int() and t.to_int() >= 0 and t.to_int() < labels.size():
				return t.to_int()
			return null
		return t.to_int() if t.is_valid_int() else (null as Variant)
	if cur is float:
		if t.ends_with("%") and t.trim_suffix("%").is_valid_float():
			return t.trim_suffix("%").to_float() / 100.0
		return t.to_float() if t.is_valid_float() else (null as Variant)
	return s.strip_edges()


static func show(v: Variant, labels: Array) -> String:
	if v is int and v >= 0 and v < labels.size():
		return "%s (%d)" % [labels[v], v]
	if v is bool:
		return "on" if v else "off"
	return str(v)
