package main

import "strings"

type ordered[K comparable, V any] struct {
	keys []K
	mp   map[K]V
}

func newOrdered[K comparable, V any]() *ordered[K, V] {
	return &ordered[K, V]{mp: make(map[K]V)}
}

func (m *ordered[K, V]) set(k K, v V) {
	if _, ok := m.mp[k]; !ok {
		m.keys = append(m.keys, k)
	}
	m.mp[k] = v
}

func (m *ordered[K, V]) getOrZero(k K) V { return m.mp[k] }

type option struct{ name string }

func main() {
	names := newOrdered[string, *option]()
	names.set("target", &option{"target"})
	key := strings.ToLower("TARGET")
	println(names.getOrZero(key) != nil, names.getOrZero("missing") == nil)
	counts := newOrdered[string, int]()
	counts.set("a", 1)
	counts.set(strings.Repeat("a", 1), 2)
	println(counts.getOrZero("a"), counts.getOrZero("b"), len(counts.keys))
	byInt := newOrdered[int, string]()
	byInt.set(3, "three")
	println(byInt.getOrZero(3), byInt.getOrZero(4) == "")
}
