package main

type box[K comparable] struct {
	key K
}

func makeBox[K comparable](key K) box[K] {
	return box[K]{key: key}
}

func same[K comparable](x, y K) bool {
	return x == y
}

func main() {
	if !same(makeBox(7).key, 7) || same(makeBox(7).key, 8) {
		panic("comparable type parameter lost across a generic return")
	}
}
