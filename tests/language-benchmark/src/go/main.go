package main
/*
#cgo LDFLAGS: -framework ApplicationServices
#include <ApplicationServices/ApplicationServices.h>
*/
import "C"
import "fmt"
func main(){ fmt.Println(C.AXIsProcessTrusted() != 0) }
