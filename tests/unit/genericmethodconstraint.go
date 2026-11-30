package main

type named interface{ Name() string }

type info[P any] struct {
	_      [0]P
	method string
}

type hover struct{ uri string }

func (h *hover) Name() string { return "hover:" + h.uri }

type location struct{ uri string }

func (l location) Name() string { return "loc:" + l.uri }

func register[P named](i info[P], value P, fn func(P) string) string {
	return i.method + " " + value.Name() + " " + fn(value)
}

func names[T named](list []T) string {
	out := ""
	for _, item := range list {
		out += item.Name() + ";"
	}
	return out
}

func main() {
	println(register(info[*hover]{method: "a"}, &hover{"x"}, func(h *hover) string { return h.uri }))
	println(register(info[location]{method: "b"}, location{"y"}, func(l location) string { return l.uri }))
	println(names([]location{{"p"}, {"q"}}))
}
