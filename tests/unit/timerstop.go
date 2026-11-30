package main

import "time"

func main() {
	t := time.NewTimer(time.Hour)
	println(t.Stop(), t.Stop())
	t.Reset(time.Millisecond)
	<-t.C
	println(t.Stop())
	done := make(chan bool)
	time.AfterFunc(time.Millisecond, func() { done <- true })
	println(<-done)
}
