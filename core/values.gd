extends RefCounted
## Fixed point parsing, rounding and formatting. No floating-point arithmetic in journals.

const INVALID = -9223372036854775807
const MAX_Q = 1000000000
const MAX_PRICE = 100000000
const MAX_AMOUNT = 10000000000000
const MONTHS = ["January","February","March","April","May","June","July","August","September","October","November","December"]

static func parse(value, digits = 2, signed_value = false) -> int:
	var s = str(value).strip_edges()
	var negative = signed_value and s.begins_with("-")
	if negative:
		s = s.substr(1)
	var parts = s.split(".", true)
	if parts.size() > 2 or s.is_empty() or s == "." or parts[0].length() > 12:
		return INVALID
	for c in s:
		if c != "." and (c < "0" or c > "9"):
			return INVALID
	var fraction = parts[1] if parts.size() == 2 else ""
	if fraction.length() > digits:
		return INVALID
	return (parts[0] + fraction.rpad(digits, "0")).to_int() * (-1 if negative else 1)

@warning_ignore("integer_division")
static func round_div(n: int, divisor: int) -> int:
	return (1 if n >= 0 else -1) * ((absi(n) + divisor / 2) / divisor)

static func decimal(n: int, places = 2, trim = false, comma = false) -> String:
	var raw = str(absi(n)).lpad(places + 1, "0")
	var whole = raw.left(-places)
	var fraction = raw.right(places)
	if trim:
		fraction = fraction.rstrip("0")
	if comma:
		var i = whole.length() - 3
		while i > 0:
			whole = whole.insert(i, ",")
			i -= 3
	return ("-" if n < 0 else "") + whole + ("" if fraction.is_empty() else "." + fraction)

static func qty(n: int) -> String:
	return decimal(n, 3, true)

static func money(n: int, currency: String) -> String:
	var symbol = {"USD":"$", "EUR":"€", "GBP":"£", "CAD":"CA$", "AUD":"A$", "INR":"₹", "JPY":"¥"}.get(currency, currency + " ")
	return ("−" if n < 0 else "") + symbol + decimal(absi(n), 2, false, true)

static func today() -> String:
	return Time.get_date_string_from_system()

static func date_ok(s) -> bool:
	if not s is String or s.length() != 10 or s[4] != "-" or s[7] != "-":
		return false
	var y = s.left(4).to_int()
	var m = s.substr(5,2).to_int()
	var d = s.right(2).to_int()
	if y < 1900 or y > 9999 or m < 1 or m > 12 or d < 1 or d > 31:
		return false
	var days = [31,29 if y%4==0 and (y%100!=0 or y%400==0) else 28,31,30,31,30,31,31,30,31,30,31]
	return d <= days[m-1] and s == "%04d-%02d-%02d" % [y,m,d]

static func shift(date: String, days: int) -> String:
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(date + "T00:00:00") + days * 86400)

static func month_name(date: String) -> String:
	return MONTHS[date.substr(5,2).to_int()-1] + " " + date.left(4)

static func short_date(date: String) -> String:
	return MONTHS[date.substr(5,2).to_int()-1].left(3) + " " + str(date.right(2).to_int())

static func currency_ok(code: String) -> bool:
	if code.length() != 3:
		return false
	for c in code:
		if c < "A" or c > "Z":
			return false
	return true

static func find(rows: Array, id) -> Dictionary:
	for row in rows:
		if row.id == id:
			return row
	return {}

static func blank() -> Dictionary:
	return {
		"version":1, "next_id":2,
		"settings":{"name":"My business", "currency":"USD", "tax":0, "negative":false,
			"units":["each", "g", "kg", "oz", "lb", "L"], "categories":["Rent","Utilities","Payroll","Marketing","Supplies","Other"],
			"sharing":false, "basis":"Net profit", "pool":10000, "split":5000, "first":1, "second":0},
		"employees":[{"id":1,"name":"Owner","role":"Owner"}],
		"products":[], "moves":[], "sales":[], "returns":[], "expenses":[], "budgets":[]
	}

@warning_ignore("integer_division")
static func portion(amount:int, n:int, total:int) -> int:
	# Split quotient and remainder before multiplying to stay inside 64-bit integers.
	return (amount/total)*n + round_div((amount%total)*n,total)
