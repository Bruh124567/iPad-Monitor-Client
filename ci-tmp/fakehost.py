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
time.sleep(2)
for n,v in (('1-bright',255),('2-dark',30)):
    s.sendall(msg(1,1,struct.pack('<III',90,130,360)+bytes([v,v,v,255])*90*130)); time.sleep(1)
    s.sendall(msg(1,3,struct.pack('<I',1))); time.sleep(1); shot(n)
