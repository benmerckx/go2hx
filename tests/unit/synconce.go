package main

import (
	"strconv"
	"sync"
)

func main() {
	calls := 0
	value := sync.OnceValue(func() int { calls++; return 42 })
	println(value(), value(), calls)
	pair := sync.OnceValues(func() (string, error) { calls++; return strconv.Itoa(calls), nil })
	a, err := pair()
	b, _ := pair()
	println(a, b, err == nil, calls)
	ran := 0
	once := sync.OnceFunc(func() { ran++ })
	once()
	once()
	println(ran)
	failing := sync.OnceValue(func() int { calls++; panic("boom") })
	for range 2 {
		func() {
			defer func() { println(recover().(string), calls) }()
			failing()
		}()
	}
}
