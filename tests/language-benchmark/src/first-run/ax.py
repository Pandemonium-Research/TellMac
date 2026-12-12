import ctypes, AppKit
hi = ctypes.cdll.LoadLibrary("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices")
hi.AXIsProcessTrusted.restype = ctypes.c_bool
print(hi.AXIsProcessTrusted())
