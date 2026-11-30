package main

import (
	"os"
	"strings"
)

func main() {
	_, ok := os.LookupEnv("GO2HX_TEST_MISSING")
	println(ok)
	os.Setenv("GO2HX_TEST_VALUE", "on")
	v, ok := os.LookupEnv("GO2HX_TEST_VALUE")
	println(v, ok, os.Getenv("GO2HX_TEST_VALUE"))
	found := false
	for _, kv := range os.Environ() {
		if strings.HasPrefix(kv, "GO2HX_TEST_VALUE=") {
			found = true
		}
	}
	println(found)
	os.Unsetenv("GO2HX_TEST_VALUE")
	_, ok = os.LookupEnv("GO2HX_TEST_VALUE")
	println(ok)
}
