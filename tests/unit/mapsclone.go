package main

import (
	"maps"
	"strings"
)

type ordered[K comparable, V any] struct{ mp map[K]V }

func (o *ordered[K, V]) clone() *ordered[K, V] { return &ordered[K, V]{maps.Clone(o.mp)} }

func main() {
	a := map[string]int{"x": 1, "y": 2}
	b := maps.Clone(a)
	b["x"] = 10
	println(a["x"], b["x"], len(b))
	o := &ordered[string, int]{map[string]int{"k": 3}}
	c := o.clone()
	c.mp["k"]++
	println(o.mp["k"], c.mp[strings.ToLower("K")], c.mp["missing"])
	var none map[string]int
	println(maps.Clone(none) == nil)
}
