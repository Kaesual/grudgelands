"""Round 91 CAST capture: a real left click on the client's window (an Xvfb display),
through the X server's XTEST extension (libXtst; no extra package): the client punches
what its crosshair points at, a real swing. Usage: python3 -I click.py :DISPLAY [n]"""
import ctypes
import sys
import time

display_name = sys.argv[1].encode()
count = int(sys.argv[2]) if len(sys.argv) > 2 else 1
x11 = ctypes.CDLL("libX11.so.6")
xtst = ctypes.CDLL("libXtst.so.6")
x11.XOpenDisplay.restype = ctypes.c_void_p
x11.XOpenDisplay.argtypes = [ctypes.c_char_p]
xtst.XTestFakeButtonEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]
x11.XFlush.argtypes = [ctypes.c_void_p]
x11.XCloseDisplay.argtypes = [ctypes.c_void_p]
dpy = x11.XOpenDisplay(display_name)
if not dpy:
    sys.exit("click: cannot open display")
for _ in range(count):
    xtst.XTestFakeButtonEvent(dpy, 1, 1, 0)
    x11.XFlush(dpy)
    time.sleep(0.12)
    xtst.XTestFakeButtonEvent(dpy, 1, 0, 0)
    x11.XFlush(dpy)
    time.sleep(0.4)
x11.XCloseDisplay(dpy)
print("click: %d" % count)
