package main

import (
	"net/netip"
	"unique"
)

type detail struct {
	v6   bool
	zone string
}

func main() {
	a := unique.Make(detail{true, "eth0"})
	b := unique.Make(detail{true, "eth0"})
	c := unique.Make(detail{false, ""})
	println(a == b, a == c, a.Value().zone, c.Value().v6)
	println(unique.Make("x") == unique.Make("x"), unique.Make("x") == unique.Make("y"))
	ip := netip.MustParseAddr("192.168.1.2")
	println(ip.Is4(), ip.Is6(), ip.String())
	ip6 := netip.MustParseAddr("fe80::1%eth0")
	println(ip6.Is6(), ip6.Zone())
}
