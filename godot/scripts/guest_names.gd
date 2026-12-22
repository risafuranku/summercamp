extends RefCounted

## What the camp's guests are called: Czech names as they are written, in both languages. A
## woman has a woman's surname. The desk's cards and the mail addresses print them plain
## (`plain`), as the machines of 1998 did.

const MEN_QUIET: Array[String] = ["Milan", "Viktor", "Roman", "Daniel", "Petr", "Ondřej", "Adam", "Marek"]
const MEN_PUB: Array[String] = ["Radek", "Kuba", "Jarda", "Lukáš", "Míša", "Boris", "Patrik", "Tomáš"]
const GIRLS: Array[String] = ["Šárka", "Lenka", "Michaela", "Karolína", "Soňa", "Nela", "Bára", "Klára"]
## Tramps go by their settlement nicknames.
const TRAMPS: Array[String] = ["Šedý Vlk", "Kojot", "Bobr", "Rambo", "Šumák", "Vrba", "Dlouhej", "Bizon"]
const PARENTS: Array[String] = ["Jiří", "Pavel", "Martin", "Jana", "Petra", "Ivana", "Josef", "Hana"]
const PENSIONERS: Array[String] = ["Bohumil", "Jaroslava", "Vlasta", "Zdeněk", "Ludmila", "Miroslav", "Božena", "Karel"]
## The women among the first names above (Kuba, Jarda and Míša are men).
const WOMEN: Array[String] = ["Šárka", "Lenka", "Michaela", "Karolína", "Soňa", "Nela", "Bára", "Klára",
	"Jana", "Petra", "Ivana", "Hana", "Jaroslava", "Vlasta", "Ludmila", "Božena"]
## A man's surname and his wife's.
const SURNAMES := {
	"Novák": "Nováková", "Křížek": "Křížková", "Urban": "Urbanová", "Bartoš": "Bartošová", "Král": "Králová",
	"Dvořák": "Dvořáková", "Janda": "Jandová", "Šimek": "Šimková", "Bláha": "Bláhová", "Němec": "Němcová",
}
const PLAIN := {"á": "a", "č": "c", "ď": "d", "é": "e", "ě": "e", "í": "i", "ň": "n", "ó": "o", "ř": "r",
	"š": "s", "ť": "t", "ú": "u", "ů": "u", "ý": "y", "ž": "z"}


static func first_names(archetype: String) -> Array[String]:
	match archetype:
		"drunk": return MEN_PUB
		"cheap_chick": return GIRLS
		"tramp": return TRAMPS
		"family": return PARENTS
		"picker": return PENSIONERS
	return MEN_QUIET


## Somebody of the kind, by two throws of the given dice (a tramp by one).
static func roll(archetype: String, rng: RandomNumberGenerator) -> String:
	var firsts := first_names(archetype)
	var first := firsts[rng.randi_range(0, firsts.size() - 1)]
	if archetype == "tramp":
		return first
	var men := SURNAMES.keys()
	var surname := str(men[rng.randi_range(0, men.size() - 1)])
	return "%s %s" % [first, SURNAMES[surname] if WOMEN.has(first) else surname]


static func is_surname(word: String) -> bool:
	return SURNAMES.has(word) or SURNAMES.values().has(word)


## The same without the marks.
static func plain(text: String) -> String:
	var out := ""
	for c in text:
		var low := c.to_lower()
		var bare := str(PLAIN.get(low, low))
		out += bare if c == low else bare.to_upper()
	return out
