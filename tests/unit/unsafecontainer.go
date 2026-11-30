package main

import "unsafe"

type node struct {
	kind  int
	label string
}

type base struct{ node }

type name struct {
	base
	text string
}

type call struct {
	base
	args []*node
}

func (n *node) asName() *name { return (*name)(unsafe.Pointer(n)) }
func (n *node) asCall() *call { return (*call)(unsafe.Pointer(n)) }

func newName(text string) *node {
	data := &name{text: text}
	data.kind = 1
	return &data.node
}

func newCall(args ...*node) *node {
	data := &call{args: args}
	data.kind = 2
	return &data.node
}

func main() {
	n := newName("x")
	c := newCall(n, newName("y"))
	println(n.asName().text, c.asCall().args[1].asName().text, len(c.asCall().args))
	n.asName().text = "z"
	println(c.asCall().args[0].asName().text, c.kind)
	a, b := name{text: "q"}, name{text: "q"}
	println(a == b)
}
