package main

type cloneable[T any] interface{ Clone() T }

type changer[T any] interface{ change(func(T)) }

type keyed[K comparable, V cloneable[V]] struct {
	key   K
	value V
}

func (k *keyed[K, V]) update() { k.value = k.value.Clone() }

type updater interface{ update() }

type box[T cloneable[T]] struct{ value T }

func (b *box[T]) change(apply func(T)) {
	b.value = b.value.Clone()
	apply(b.value)
}

func newBox[T cloneable[T]](value T) *box[T] {
	return &box[T]{value}
}

type tag string

func (t tag) Clone() tag { return t + "!" }

type store[K comparable, V any] struct{ m map[K]V }

func (s *store[K, V]) loadOrStore(key K, value V) (V, bool) {
	if existing, ok := s.m[key]; ok {
		return existing, true
	}
	s.m[key] = value
	return value, false
}

type entry[K comparable, V cloneable[V]] struct {
	s     *store[K, *entry[K, V]]
	key   K
	value V
}

func (e *entry[K, V]) change() bool {
	got, loaded := e.s.loadOrStore(e.key, e)
	got.value = got.value.Clone()
	return loaded
}

type item struct{ n int }

func (i *item) Clone() *item { return &item{i.n + 1} }

type list []int

func (l list) Clone() list { return append(list{}, l...) }

func main() {
	a := &box[*item]{&item{1}}
	a.change(func(i *item) { i.n *= 10 })
	println(a.value.n)
	original := list{1, 2}
	b := &box[list]{original}
	b.change(func(l list) { l[0] = 9 })
	println(original[0], b.value[0])
	c := newBox(tag("x"))
	c.change(func(t tag) { println(t) })
	s := &store[string, *entry[string, tag]]{map[string]*entry[string, tag]{}}
	e := &entry[string, tag]{s, "k", "v"}
	println(e.change(), e.change(), e.value)
	var ch changer[tag] = c
	ch.change(func(t tag) { println("via interface", t) })
	var u updater = &keyed[int, tag]{1, "k"}
	u.update()
	println(u.(*keyed[int, tag]).value)
	var w updater = &keyed[string, list]{"l", list{5}}
	w.update()
	println(w.(*keyed[string, list]).value[0])
}
