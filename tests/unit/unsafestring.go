package main

import "unsafe"

func lower(s string) string {
	b := make([]byte, len(s))
	for i := 0; i < len(s); i++ {
		c := s[i]
		if c >= 'A' && c <= 'Z' {
			c += 'a' - 'A'
		}
		b[i] = c
	}
	return unsafe.String(&b[0], len(b))
}

func main() {
	println(lower("/Users/Ben/Projects/Main.TS"))
	data := []byte("hello world")
	println(unsafe.String(&data[6], 5), len(unsafe.Slice(&data[2], 3)), string(unsafe.Slice(&data[2], 3)))
}
