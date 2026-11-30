package main

import (
	"os"
	"path/filepath"
	"strings"
)

func main() {
	dir, _ := os.MkdirTemp("", "go2hx")
	nested := filepath.Join(dir, "a", "b", "c")
	println(os.MkdirAll(nested, 0o777) == nil)
	info, err := os.Stat(nested)
	println(err == nil && info.IsDir())
	_, err = os.Stat(filepath.Join(dir, "missing"))
	println(os.IsNotExist(err), os.IsNotExist(nil))
	home, err := os.UserHomeDir()
	println(err == nil, home != "")
	cache, err := os.UserCacheDir()
	println(err == nil, strings.HasPrefix(cache, "/"))
	os.RemoveAll(dir)
}
