package main

import "unsafe"

func main() {
	var value any = 4
	p := unsafe.Pointer(&value)
	*(*any)(p) = 7
	if value.(int) != 7 {
		panic("unsafe pointer conversion lost the interface slot")
	}
}
