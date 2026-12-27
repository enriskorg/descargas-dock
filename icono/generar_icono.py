from PIL import Image, ImageDraw, ImageFilter
import base64
S=1024
def grad(a,b):
    g=Image.new('RGB',(1,S))
    for y in range(S): g.putpixel((0,y),tuple(int(a[i]+(b[i]-a[i])*y/S) for i in range(3)))
    return g.resize((S,S))
m=Image.new('L',(S,S),0); ImageDraw.Draw(m).rounded_rectangle((60,60,964,964),210,fill=255)
im=Image.new('RGBA',(S,S)); im.paste(grad((92,200,255),(20,105,235)),(0,0),m)
d=ImageDraw.Draw(im); w=(255,255,255,255)
d.rounded_rectangle((462,220,562,600),50,fill=w)
d.line([(330,470),(512,650),(694,470)],fill=w,width=100,joint='curve')
for p in [(330,470),(694,470)]: d.ellipse((p[0]-50,p[1]-50,p[0]+50,p[1]+50),fill=w)
d.rounded_rectangle((270,740,754,830),45,fill=w)
im.resize((256,256),Image.LANCZOS).save('Descargas.png')
im.resize((256,256),Image.LANCZOS).save('Descargas.ico',sizes=[(x,x) for x in (16,20,24,32,40,48,64,256)])
b=base64.b64encode(open('Descargas.ico','rb').read()).decode(); open('Descargas.b64','w').write(b); print(len(b))
