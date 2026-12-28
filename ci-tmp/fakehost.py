T0=0
import re,socket,struct,subprocess,sys,threading,time
udid=sys.argv[1]
def shot(n):
    a=time.time(); subprocess.run(['xcrun','simctl','io',udid,'screenshot',n+'.png'],check=True); print('SHOT %s %.1f-%.1f'%(n,a-T0,time.time()-T0))
def msg(ch,ty,p=b'',pts=0): return struct.pack('<IBBHIQ',0x4E4D5049,1,ch,ty,len(p),pts)+p
def rx(s,n):
    b=b''
    while len(b)<n:
        d=s.recv(n-len(b))
        if not d: raise EOFError
        b+=d
    return b
def recv(s):
    m,v,c,t,l,p=struct.unpack('<IBBHIQ',rx(s,20)); return c,t,rx(s,l)
raw=open('ci-tmp/v.h264','rb').read()
pics=[b'\0\0\0\1\x09'+x for x in raw.split(b'\0\0\0\1\x09')[1:]]
print('pictures',len(pics))
for i in range(60):
    try: s=socket.create_connection(('127.0.0.1',7878),2); s.settimeout(None); c,t,p=recv(s); break
    except (OSError,EOFError): time.sleep(1)
v,w,h,fps,fl=struct.unpack('<IIIHH',p); print('hello',c,t,w,h,fps,bin(fl)); assert fl&24==24
log=[]; T0=time.time()
def reader():
    try:
        while True:
            c,t,p=recv(s)
            if c==4: log.append('%.1f:%d'%(time.time()-T0,struct.unpack('<BBH',p)[2]))
            elif (c,t)==(0,7): log.append('KEYFRAME-REQUEST')
    except Exception as e: log.append(repr(e))
threading.Thread(target=reader,daemon=True).start()
s.sendall(msg(0,2,struct.pack('<IIIHH',1,1280,800,60,31)))
time.sleep(4); shot('1-waiting')
# arrow, 32x32, white with black edge, on a 2560x1600 desktop
px=bytearray()
for y in range(32):
    for x in range(32):
        a=x<=y*0.7 and y<30; e=a and (x==0 or x+1>y*0.7 or y==29)
        px+=bytes([0,0,0,255] if e else [255,255,255,255] if a else [0,0,0,0])
s.sendall(msg(5,2,struct.pack('<IIIii',1,32,32,0,0)+bytes(px)))
def frame(i): s.sendall(msg(1,2,struct.pack('<III',1280,800,int(i%len(pics)==0))+pics[i%len(pics)],i*100000))
def pos(x,y): s.sendall(msg(5,1,struct.pack('<iiIIII',x,y,2560,1600,1,1)))
frame(1); time.sleep(1)       # not a keyframe: must ask for one
print('after non-keyframe',log)
gap=.33
on=threading.Event(); lock=threading.Lock(); sent=0
def stream():
    global sent
    i=0
    while True:
        on.wait()
        with lock:
            if on.is_set(): frame(i); pos(900+i%200,700); sent+=1; i+=1
        time.sleep(gap)
threading.Thread(target=stream,daemon=True).start()
def note(n): print('NOTE %s t=%.1f sent=%d'%(n,time.time()-T0,sent),log[-12:])
ticks=[]
def watch():
    sampled=False
    while True:
        time.sleep(.5)
        t=[float(x.split(':')[0]) for x in log if x[0].isdigit()]
        if t and time.time()-T0-t[-1]>3 and not sampled:
            sampled=True; print('STALL since %.1f'%t[-1])
            subprocess.Popen('sample IPadMonitor 1 -file stall.txt; uptime; ps -Aro %cpu,comm | head -8',shell=True)
threading.Thread(target=watch,daemon=True).start()
def gaps(a):
    t=[a]+[float(x.split(':')[0]) for x in log if x[0].isdigit() and float(x.split(':')[0])>a]+[time.time()-T0]
    return max(y-x for x,y in zip(t,t[1:]))
on.set(); time.sleep(8); on.clear(); time.sleep(1)
for n,(msgd,pic,wait) in enumerate([(1,0,3),(1,0,15),(0,0,15),(1,1,1),(0,1,1),(1,0,15),(1,1,1)]):
    if msgd:
        with lock: s.sendall(msg(1,3,struct.pack('<I',1)))
    if pic: shot('p%d'%n)
    time.sleep(wait); a=time.time()-T0
    on.set(); time.sleep(12); on.clear()
    print('CASE %d paused-msg=%d screenshot=%d wait=%d resumed at %.1f longest gap %.1f'%(n,msgd,pic,wait,a,gaps(a))); time.sleep(1)
time.sleep(60)
