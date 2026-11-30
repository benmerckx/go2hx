package main

import "sync"

type machine struct{ n int }

var pool sync.Pool

func get() *machine {
	m, ok := pool.Get().(*machine)
	if !ok {
		m = &machine{}
	}
	return m
}

func main() {
	m := get()
	m.n = 7
	pool.Put(m)
	println(get().n)
	var x any
	_, ok := x.(*machine)
	println(ok)
}
