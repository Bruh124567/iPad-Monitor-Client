import socket, struct, time
HDR = struct.Struct('<IBBHIQ')
def rx(s, n):
    b = b''
    while len(b) < n:
        c = s.recv(n - len(b))
        if not c: raise SystemExit('closed')
        b += c
    return b
def tx(s, ch, ty, p): s.sendall(HDR.pack(0x4E4D5049, 1, ch, ty, len(p), 0) + p)
s = None
for _ in range(1200):
    try: s = socket.create_connection(('127.0.0.1', 7878), 1); break
    except OSError: time.sleep(0.5)
s.settimeout(None)
_, _, ch, ty, n, _ = HDR.unpack(rx(s, 20)); ver, w, h, fps, fl = struct.unpack('<IIIHH', rx(s, n))
print('HELLO', w, h, fps, fl)
w, h = w // 4, h // 4
tx(s, 0, 2, struct.pack('<IIIHH', 1, w, h, 30, 7))
tx(s, 1, 1, struct.pack('<III', w, h, w * 4) + bytes([200, 80, 20, 255]) * (w * h))
t0 = time.time(); clicks = 0; held = 0
while True:
    _, _, ch, ty, n, _ = HDR.unpack(rx(s, 20)); p = rx(s, n) if n else b''
    if ch != 3: continue
    if ty == 2:
        assert len(p) == 12
        m = struct.unpack('<hhhhB', p[:9]); print('PTR %.2f' % (time.time() - t0), m)
        if m[4] & 1 and not held: clicks += 1
        held = m[4] & 1
        if clicks == 3 and not held: tx(s, 0, 3, struct.pack('<HH', 6, 0)); print('OFF')
        continue
    cs = [struct.unpack_from('<BBHHH', p, 4 + 8 * i) for i in range(p[0])]
    assert len(p) == 4 + 8 * p[0] and ty == 1
    print('TOUCH %.2f' % (time.time() - t0), [(c[0], c[1], round(c[3] / 65535, 3), round(c[4] / 65535, 3)) for c in cs])
