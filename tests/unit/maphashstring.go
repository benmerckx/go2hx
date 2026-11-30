package main

import "hash/maphash"

func main() {
	seed := maphash.MakeSeed()
	a := maphash.String(seed, "typescript")
	b := maphash.String(seed, "typescript")
	c := maphash.String(seed, "typescripT")
	println(a == b, a != c, maphash.String(seed, "") == maphash.String(seed, ""))
	var h maphash.Hash
	h.SetSeed(seed)
	h.WriteString("typescript")
	println(h.Sum64() == a)
	println(maphash.MakeSeed() != maphash.MakeSeed())
}
