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
}
