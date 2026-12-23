#!/usr/bin/env python3
"""Send key and mouse events to the desktop's viewer the way a browser viewer does, over its websocket, and
report held keys.

usage: vnc-keys.py PORT STEP...
  STEP is d:HEX (key down, keysym), u:HEX (key up), t:TEXT (type TEXT; "\\n" is Return), or c:X,Y (left click).
Events carry only a keysym, no scancode, as a viewer sends them for keys it has no scancode for (a Mac's
Option, for one). After the steps, while still connected, prints the X keycodes still held and exits 1 if any are.
"""
import base64, ctypes, ctypes.util, os, socket, struct, sys, time

port, steps = int(sys.argv[1]), sys.argv[2:]
s = socket.create_connection(("127.0.0.1", port), timeout=10)
s.sendall(("GET /websockify HTTP/1.1\r\nHost: 127.0.0.1\r\nOrigin: http://127.0.0.1\r\nUpgrade: websocket\r\n"
           "Connection: Upgrade\r\nSec-WebSocket-Key: %s\r\nSec-WebSocket-Version: 13\r\n"
           "Sec-WebSocket-Protocol: binary\r\n\r\n" % base64.b64encode(os.urandom(16)).decode()).encode())
hdr = b""
while b"\r\n\r\n" not in hdr:
    hdr += s.recv(1)
if b" 101 " not in hdr.split(b"\r\n")[0]:
    sys.exit("vnc-keys: no websocket: %r" % hdr.split(b"\r\n")[0])
buf = b""

def rd(n):
    d = b""
    while len(d) < n:
        c = s.recv(n - len(d))
        if not c:
            sys.exit("vnc-keys: connection closed")
        d += c
    return d

def read(n):  # n bytes of the RFB stream (the payloads of the server's websocket frames)
    global buf
    while len(buf) < n:
        _, b1 = rd(2)
        k = b1 & 127
        k = struct.unpack(">H", rd(2))[0] if k == 126 else struct.unpack(">Q", rd(8))[0] if k == 127 else k
        buf += rd(k)
    d, buf = buf[:n], buf[n:]
    return d

def send(data):  # one masked binary frame
    m = os.urandom(4)
    h = bytes([0x82]) + (bytes([0x80 | len(data)]) if len(data) < 126 else bytes([0xFE]) + struct.pack(">H", len(data)))
    s.sendall(h + m + bytes(c ^ m[i % 4] for i, c in enumerate(data)))

def key(down, keysym):
    send(struct.pack(">BBHI", 4, down, 0, keysym))
    time.sleep(0.03)

send(read(12))                                   # protocol version
types = read(read(1)[0])
if 1 not in types:
    sys.exit("vnc-keys: the viewer wants a password (security types %r)" % list(types))
send(b"\x01")
if struct.unpack(">I", read(4))[0] != 0:
    sys.exit("vnc-keys: security handshake failed")
send(b"\x01")                                    # ClientInit: shared
read(20); read(struct.unpack(">I", read(4))[0])  # ServerInit and the desktop name

for step in steps:
    kind, arg = step.split(":", 1)
    if kind == "c":
        px, py = map(int, arg.split(","))
        for mask in (0, 1, 0):                   # move, press, release the left button
            # KasmVNC: U16 button mask and two S16 scroll deltas
            send(struct.pack(">BHHHhh", 5, mask, px, py, 0, 0)); time.sleep(0.1)
    elif kind == "t":
        for ch in arg.replace("\\n", "\n"):
            ks = 0xFF0D if ch == "\n" else ord(ch)
            key(1, ks); key(0, ks)
    else:
        key(1 if kind == "d" else 0, int(arg, 16))
time.sleep(0.5)

x = ctypes.cdll.LoadLibrary(ctypes.util.find_library("X11"))
x.XOpenDisplay.restype = ctypes.c_void_p
d = x.XOpenDisplay(os.environ.get("DISPLAY", ":99").encode())
if not d:
    sys.exit("vnc-keys: cannot open the display")
km = (ctypes.c_char * 32)()
x.XQueryKeymap(ctypes.c_void_p(d), km)
held = [i * 8 + b for i, byte in enumerate(bytes(km)) for b in range(8) if byte >> b & 1]
s.close()
print("held_keycodes=%s" % ",".join(map(str, held)))
sys.exit(1 if held else 0)
