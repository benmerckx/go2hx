package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ch := make(chan os.Signal, 1)
	signal.Notify(ch, syscall.SIGINT, syscall.SIGTERM)
	println(signal.Ignored(syscall.SIGINT))
	signal.Stop(ch)
	select {
	case <-ch:
		println("signal")
	default:
		println("none")
	}
}
