package main

type cloneable[T any] interface{ Clone() T }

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
}
