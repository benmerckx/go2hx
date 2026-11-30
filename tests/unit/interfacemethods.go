package main

import "reflect"

type namer interface{ Name() string }

type sizer interface {
	Name() string
	Size() int
}

type file struct{ n string }

func (f *file) Name() string { return f.n }
func (f *file) Size() int    { return len(f.n) }

type label string

func (l label) Name() string { return string(l) }

func main() {
	values := []any{&file{"a.ts"}, label("b"), 3}
	for _, v := range values {
		n, isNamer := v.(namer)
		_, isSizer := v.(sizer)
		name := ""
		if isNamer {
			name = n.Name()
		}
		println(isNamer, isSizer, name)
	}
	t := reflect.TypeOf(&file{})
	println(t.NumMethod())
}
