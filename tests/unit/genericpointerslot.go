package main

type item struct{ number int }

func (i *item) Number() int { return i.number }

func update[T any](slot **T, value T, next *T) {
	initial := *slot
	*initial = value
	*slot = next
}

func clear[T any](slot **T) { *slot = nil }

func read(callback func(*item) int, value *item) int {
	return callback(value)
}

func main() {
	first := &item{11}
	second := &item{22}
	slot := first
	update(&slot, item{33}, second)
	println(slot == second, read((*item).Number, first), second.number)
	clear(&slot)
	println(slot == nil, first.number)
}
