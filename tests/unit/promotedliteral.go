package main

type config struct {
	name    string
	verbose bool
}

type hosts struct {
	host  string
	trace *int
}

type inner struct{ depth int }

type middle struct {
	inner
	label string
}

type options struct {
	config
	hosts
	middle
	extra int
}

func main() {
	n := 7
	o := options{name: "tsc", host: "local", trace: &n, extra: 3, depth: 2, label: "m"}
	println(o.name, o.verbose, o.host, *o.trace, o.extra, o.depth, o.label)
	p := &options{config: config{name: "direct"}, host: "h"}
	println(p.name, p.host, p.trace == nil)
}
