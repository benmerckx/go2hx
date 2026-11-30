package main

import (
	"slices"
	"unsafe"
)

type pattern string

type input interface{ string | pattern }

func size[F float32 | float64](n int) int {
	return n * int(unsafe.Sizeof(F(0)))
}

func join[T input](a, b T) T {
	return a + b
}

func main() {
	println(size[float32](2), size[float64](2))
	defer println(size[float64](1))
	println(join("a", "b"), string(join(pattern("c"), pattern("d"))))
	list := []int{3, 1, 2}
	slices.Sort(list)
	println(list[0], list[1], list[2])
}
