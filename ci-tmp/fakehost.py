import re,socket,struct,subprocess,sys,threading,time
udid=sys.argv[1]
def shot(n): subprocess.run(['xcrun','simctl','io',udid,'screenshot',n+'.png'],check=True)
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
    try: s=socket.create_connection(('127.0.0.1',7878),2); c,t,p=recv(s); break
    except (OSError,EOFError): time.sleep(1)
v,w,h,fps,fl=struct.unpack('<IIIHH',p); print('hello',c,t,w,h,fps,bin(fl)); assert fl&24==24
log=[]
def reader():
    try:
        while True:
            c,t,p=recv(s)
            if c==4: log.append(struct.unpack('<BBH',p)[2])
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
for i in range(60): frame(i); pos(i*20,800); time.sleep(.1)
shot('2-video'); print('while streaming',log)
s.sendall(msg(1,3,struct.pack('<I',1))); time.sleep(.6); shot('3-paused')
for i in range(20): frame(i); time.sleep(.1)
shot('4-resumed'); time.sleep(4); shot('6-silent'); print('end',log)
# raw test picture still works
s.sendall(msg(1,1,struct.pack('<III',64,64,256)+bytes([0,160,0,255])*4096)); pos(1280,800); time.sleep(.5); shot('5-raw')
