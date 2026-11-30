package main

type item struct{ count int }
type operation[T any] struct{}

func (o *operation[T]) roundTrip(callback func(*T) *T) (func(*T) *T, bool) {
	return callback, callback != nil
}

func identity[T any](value T) T {
	return value
}

func main() {
	value := &item{5}
	var op operation[item]
	callback, ok := op.roundTrip(func(p *item) *item {
		p.count++
		return p
	})
	result := callback(value)
	println(ok, result == value, result.count)
	callback, ok = op.roundTrip(identity)
	println(ok, callback(value) == value)
	callback, ok = op.roundTrip(nil)
	println(!ok, callback == nil)
}
