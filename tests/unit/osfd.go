package main

import "os"

func main() {
	println(os.Stdin.Fd(), os.Stdout.Fd(), os.Stderr.Fd())
}
