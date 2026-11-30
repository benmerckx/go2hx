package main

import "github.com/zeebo/xxh3"

func main() {
	data := make([]byte, 5000)
	for i := range data {
		data[i] = byte(i*131 + i>>3)
	}
	lengths := []int{1023, 1024, 1025, 1088, 2048, 2049, 4999}
	for n := 0; n <= 300; n++ {
		lengths = append(lengths, n)
	}
	for _, n := range lengths {
		h := xxh3.Hash128(data[:n])
		s := xxh3.HashString128(string(data[:n]))
		println(n, h.Hi, h.Lo, s == h)
	}
}
