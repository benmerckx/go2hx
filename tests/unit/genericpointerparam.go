package main

type symbol struct{ name string }

func checkEachDefined[S ~[]*T, T any](s S, msg string) S {
	for _, value := range s {
		if value == nil {
			panic(msg)
		}
	}
	return s
}

func single[T any](element *T) []*T {
	if element == nil {
		return nil
	}
	return []*T{element}
}

func main() {
	list := checkEachDefined([]*symbol{{"a"}, {"b"}}, "missing")
	println(len(list), list[1].name)
	one := single(&symbol{"c"})
	println(len(one), one[0].name, len(single[symbol](nil)))
	n := 4
	println(*single(&n)[0])
	more()
}

type kind string

type box struct{ n int }

func derefOr[T any](v *T) T {
	if v != nil {
		return *v
	}
	var zero T
	return zero
}

func cast[T any](b *box) *T {
	return any(b).(*T)
}

func more() {
	kinds := []kind{"a"}
	names := []string{"b"}
	println(derefOr(&kinds)[0], derefOr(&names)[0], derefOr[[]kind](nil) == nil)
	println(cast[box](&box{3}).n)
}
