import sys,struct,os
b=open(sys.argv[1],'rb').read();o=0
while o<len(b):
    f,s=struct.unpack_from('<II',b,o);o+=8
    if s: open('%d.bin'%f,'wb').write(b[o:o+s])
    print(f,s);o+=s
