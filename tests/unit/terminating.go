package main

import "strconv"

type number float64

func (n number) String() string { return strconv.FormatFloat(float64(n), 'g', -1, 64) }

func kind(n int) string {
	switch {
	case n > 0:
		return "positive"
	case n < 0:
		return "negative"
	default:
		panic("zero")
	}
}

func sum(n int) int {
	total := 0
	for i := range n {
		if i == 3 {
			goto skip
		}
		total += i
	skip:
	}
	return total
}

func main() {
	value := number(-2.5)
	println((-value).String(), kind(1), kind(-1), sum(5))
}
