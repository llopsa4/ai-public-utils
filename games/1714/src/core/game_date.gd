class_name GameDate
extends RefCounted
## Proleptic Gregorian calendar maths on plain integers, so 1714 dates do not depend on the
## engine's Unix-time functions. A date is a day number (days since 1970-01-01, may be negative).


## Days since 1970-01-01 for a civil date (Howard Hinnant's algorithm).
static func to_days(y: int, m: int, d: int) -> int:
	var yy := y - (1 if m <= 2 else 0)
	var era := (yy if yy >= 0 else yy - 399) / 400
	var yoe := yy - era * 400
	var mp := (m + 9) % 12
	var doy := (153 * mp + 2) / 5 + d - 1
	var doe := yoe * 365 + yoe / 4 - yoe / 100 + doy
	return era * 146097 + doe - 719468


## [year, month, day] for a day number.
static func from_days(days: int) -> Array:
	var z := days + 719468
	var era := (z if z >= 0 else z - 146096) / 146097
	var doe := z - era * 146097
	var yoe := (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
	var y := yoe + era * 400
	var doy := doe - (365 * yoe + yoe / 4 - yoe / 100)
	var mp := (5 * doy + 2) / 153
	var d := doy - (153 * mp + 2) / 5 + 1
	var m := mp + (3 if mp < 10 else -9)
	return [y + (1 if m <= 2 else 0), m, d]


## "YYYY-MM-DD" to a day number, or -1000000000 when the text is not a date.
static func parse(text: String) -> int:
	var p := text.split("-")
	if p.size() != 3 or not (p[0].is_valid_int() and p[1].is_valid_int() and p[2].is_valid_int()):
		return -1000000000
	var m := int(p[1])
	var d := int(p[2])
	if m < 1 or m > 12 or d < 1 or d > 31:
		return -1000000000
	var days := to_days(int(p[0]), m, d)
	return days if from_days(days) == [int(p[0]), m, d] else -1000000000


static func format(days: int) -> String:
	var c := from_days(days)
	return "%04d-%02d-%02d" % [c[0], c[1], c[2]]
