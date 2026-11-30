package main

import "reflect"

type point struct{ X, Y int }

type ordered[K comparable, V any] struct{ keys []K }

func main() {
	println(reflect.TypeFor[point]().NumField(), reflect.TypeFor[point]().Kind() == reflect.Struct)
	println(reflect.TypeFor[*ordered[string, any]]().Kind() == reflect.Pointer)
	println(reflect.TypeFor[point]() == reflect.TypeOf(point{}))
	println(reflect.TypeFor[[]int]().Elem().Kind() == reflect.Int)
}
