"""Generate localized Android widget previews; optionally capture the in-app UI."""
import json
import math
import os
import shutil
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "android/app/src/main/res"
ASSETS = ROOT / "assets"
MASCOTS = {
    "deadlines": "promemoria",
    "therapy": "terapie",
    "muffin": "wizard_5",
    "stats": "analisi",
    "quick": "wizard_6",
}
PANEL = "#FBF6EA"
INK = "#542719"
ACCENT = "#176ABB"
SECONDARY = "#DFF2FD"
WHITE = "#FFFFFF"

def font(size, bold=False):
    return ImageFont.truetype(
        str(ASSETS / "fonts" / ("Baloo2-Bold.ttf" if bold else "Baloo2-Regular.ttf")),
        size,
    )

def fit_text(draw, text, width, size, bold=False, minimum=19):
    while size > minimum and draw.textlength(text, font=font(size, bold)) > width:
        size -= 1
    return font(size, bold)

def paste_muffin(image, kind, box):
    art = Image.open(ASSETS / f"muffin_{MASCOTS[kind]}.webp").convert("RGBA")
    art = art.crop(art.getchannel("A").getbbox())
    art.thumbnail((box[2], box[3]), Image.Resampling.LANCZOS)
    image.alpha_composite(art, (int(box[0] + (box[2]-art.width)/2),
                                 int(box[1] + (box[3]-art.height)/2)))

def stitch(draw, box, radius=42):
    x0,y0,x1,y1=box
    pts=[]
    for cx,cy,start in [(x1-radius,y0+radius,-90),(x1-radius,y1-radius,0),
                        (x0+radius,y1-radius,90),(x0+radius,y0+radius,180)]:
        for i in range(31):
            a=math.radians(start+90*i/30)
            pts.append((cx+radius*math.cos(a),cy+radius*math.sin(a)))
    pts.append(pts[0])
    # Draw a continuous dashed rounded path.
    phase=0.0
    for a,b in zip(pts,pts[1:]):
        dx,dy=b[0]-a[0],b[1]-a[1]; n=math.hypot(dx,dy)
        if n==0: continue
        p=0.0
        while p<n:
            on=phase<12
            step=min(n-p,(12 if on else 20)-phase)
            if on:
                draw.line((a[0]+dx*p/n,a[1]+dy*p/n,
                           a[0]+dx*(p+step)/n,a[1]+dy*(p+step)/n),fill=ACCENT,width=3)
            p+=step; phase=(phase+step)%20

def icon(draw, kind, x, y):
    # Same four action concepts as the Android vector icons.
    w=4
    if kind=="weight":
        draw.rounded_rectangle((x,y,x+38,y+38),radius=7,outline=WHITE,width=w)
        draw.arc((x+9,y+6,x+29,y+25),180,360,fill=WHITE,width=w)
        draw.line((x+19,y+16,x+26,y+9),fill=WHITE,width=w)
    elif kind=="meal":
        draw.arc((x,y+3,x+38,y+37),0,180,fill=WHITE,width=w)
        draw.line((x,y+20,x+38,y+20),fill=WHITE,width=w)
        for off in (9,19,29): draw.ellipse((x+off-2,y+8,x+off+2,y+12),fill=WHITE)
    elif kind=="expense":
        draw.text((x+19,y+19),"€",font=font(36,True),fill=WHITE,anchor="mm")
    else:
        draw.rounded_rectangle((x+5,y,x+33,y+38),radius=4,outline=WHITE,width=w)
        for off in (12,22): draw.line((x+12,y+off,x+26,y+off),fill=WHITE,width=w)

def mix(a, b, t):
    from PIL import ImageColor
    aa, bb = ImageColor.getrgb(a), ImageColor.getrgb(b)
    return tuple(round(x+(y-x)*t) for x,y in zip(aa,bb))


def symbol(d, kind, x, y, size, color):
    # A high-contrast, consistent icon system, matching the native vectors.
    def pt(a,b): return (x+a*size/24,y+b*size/24)
    def box(a,b,c,e): return (*pt(a,b),*pt(c,e))
    w=max(2,round(size/12))
    def line(coords):d.line([pt(*p) for p in coords],fill=color,width=w,joint="curve")
    if kind in ("calendar","event"):
        d.rounded_rectangle(box(3,5,21,22),radius=size/8,outline=color,width=w)
        line([(3,10),(21,10)]);line([(8,2),(8,7)]);line([(16,2),(16,7)])
        if kind=="event":line([(12,13),(12,19)]);line([(9,16),(15,16)])
        else:
            for xx in (8,15):d.ellipse(box(xx,14,xx+2,16),fill=color)
    elif kind=="therapy":
        tile=Image.new("RGBA",(size,size),(0,0,0,0));dd=ImageDraw.Draw(tile)
        dd.rounded_rectangle((size*.30,size*.04,size*.70,size*.96),radius=size*.20,outline=color,width=w)
        dd.line((size*.30,size*.50,size*.70,size*.50),fill=color,width=w)
        # rotate the capsule as in the supplied mockup
        tile=tile.rotate(-45,resample=Image.Resampling.BICUBIC,expand=False)
        d._image.alpha_composite(tile,(int(x),int(y)))
    elif kind=="bolt":d.polygon([pt(*p) for p in [(13,1),(3,14),(11,14),(10,23),(21,9),(13,9)]],fill=color)
    elif kind=="stats":
        for i,h in enumerate((8,14,20)):
            d.rounded_rectangle(box(4+i*6,22-h,8+i*6,22),radius=max(1,size/15),fill=color)
    elif kind=="clock":
        d.ellipse(box(2,2,22,22),outline=color,width=w);line([(12,6),(12,12),(17,15)])
    elif kind=="check":
        d.ellipse(box(2,2,22,22),outline=color,width=w);line([(6,12),(10,16),(18,8)])
    elif kind=="alert":
        d.ellipse(box(2,2,22,22),outline=color,width=w);line([(12,6),(12,13)]);d.ellipse(box(11,16,13,18),fill=color)
    elif kind=="pets":
        for xx,yy in [(3,7),(8,3),(15,3),(20,7)]: d.ellipse(box(xx-2,yy,xx+2,yy+5),fill=color)
        d.ellipse(box(6,12,18,22),fill=color)
    elif kind=="weight":
        d.rounded_rectangle(box(2,3,22,22),radius=size/7,outline=color,width=w);d.arc(box(6,5,18,17),180,360,fill=color,width=w);line([(12,11),(15,7)])
    elif kind=="heart":
        d.ellipse(box(2,3,12,13),fill=color);d.ellipse(box(12,3,22,13),fill=color);d.polygon([pt(2,9),pt(22,9),pt(12,22)],fill=color)
    else:
        d.rounded_rectangle(box(4,2,18,22),radius=size/9,outline=color,width=w)
        line([(8,7),(14,7)]);line([(8,12),(14,12)]);line([(8,17),(20,5)])


def preview(kind, lang, strings):
    # Same roles as native and Flutter: baseline palette, example content only.
    titlekeys={"deadlines":"widgetDeadlines","therapy":"widgetTherapy","muffin":"widgetMuffin","stats":"widgetStats","quick":"widgetQuick"}
    h=350 if kind=="muffin" else 440
    image=Image.new("RGBA",(560,h),(0,0,0,0));d=ImageDraw.Draw(image)
    d.rounded_rectangle((2,2,557,h-3),radius=40,fill=PANEL,outline=mix(PANEL,INK,.13),width=2)
    title=strings[titlekeys[kind]]
    def txt(x,y,t,w,size=28,bold=False,color=INK):
        d.text((x,y),str(t),font=fit_text(d,str(t),w,size,bold,minimum=14),fill=color)
    def centered(x,y,t,w,size=25,bold=True,color=INK):
        d.text((x,y),str(t),font=fit_text(d,str(t),w,size,bold,minimum=14),fill=color,anchor="mm")
    def lines(text,width,size):
        f=font(size);out=[];cur=""
        for word in text.split():
            new=(cur+" "+word).strip()
            if cur and d.textlength(new,font=f)>width:out.append(cur);cur=word
            else:cur=new
        return out+[cur] if cur else out
    def button(x0,y0,x1,y1,label,strong=False):
        d.rounded_rectangle((x0,y0,x1,y1),radius=22,fill=ACCENT if strong else SECONDARY)
        centered((x0+x1)//2,(y0+y1)//2,label,x1-x0-42,25,True,WHITE if strong else INK)
        c=WHITE if strong else INK; x=x1-25;y=(y0+y1)//2
        d.line([(x-5,y-6),(x+1,y),(x-5,y+6)],fill=c,width=3)
    if kind=="muffin":
        paste_muffin(image,kind,(6,55,253,291))
        d.rounded_rectangle((260,26,304,70),radius=13,fill=SECONDARY);symbol(d,"heart",269,35,26,ACCENT);txt(315,24,title,215,35,True)
        d.rounded_rectangle((252,84,536,240),radius=42,fill=SECONDARY)
        d.polygon([(256,178),(236,195),(267,200)],fill=SECONDARY)
        ls=lines(strings["widgetMuffinTherapy"],246,25)
        for i,t in enumerate(ls[:5]):centered(394,107+i*27,t,248,25,False)
        button(263,261,535,320,strings["widgetGoTherapy"],True)
    else:
        d.rounded_rectangle((23,20,103,100),radius=23,fill=SECONDARY)
        symbol(d,{"therapy":"therapy","stats":"stats","quick":"bolt","deadlines":"calendar"}[kind],39,36,48,ACCENT)
        txt(118,43,title,335,34,True);paste_muffin(image,kind,(464,22,72,76))
        if kind in ("quick","stats"):
            keys=("widgetEvent","widgetNewTherapy","widgetLogWeight","journalAddNote") if kind=="quick" else ("widgetPetsCount","widgetActiveCount","widgetDueCount","widgetEventsCount")
            icons=("event","therapy","weight","note") if kind=="quick" else ("pets","therapy","clock","calendar")
            for i,key in enumerate(keys):
                x=24+(i%2)*258;y=118+(i//2)*151;bg=(SECONDARY,mix(PANEL,ACCENT,.17),mix(SECONDARY,PANEL,.32),mix(PANEL,ACCENT,.09))[i]
                d.rounded_rectangle((x,y,x+246,y+138),radius=25,fill=bg,outline=mix(PANEL,ACCENT,.15),width=1)
                if kind=="stats":
                    symbol(d,icons[i],x+16,y+39,55,ACCENT)
                    txt(x+85,y+19,[3,2,5,12][i],145,44,True)
                    wordlines=lines(strings[key],148,22)
                    for n,t in enumerate(wordlines[:2]):txt(x+85,y+78+n*24,t,148,22)
                else:
                    symbol(d,icons[i],x+95,y+18,55,ACCENT)
                    for n,t in enumerate(lines(strings[key],218,24)[:2]):centered(x+123,y+90+n*25,t,218,24,True)
        else:
            if kind=="therapy":
                txt(25,110,"1 / 3 · "+strings["widgetTherapyProgress"],510,26)
                d.rounded_rectangle((25,145,535,160),radius=8,fill=SECONDARY);d.rounded_rectangle((25,145,195,160),radius=8,fill=ACCENT)
                rows=[("Luna",strings["msgTerapia"],"08:00",strings["widgetCompleted"],"#DCEFE0","#145A32"),("Max",strings["msgTerapia"],"14:00",strings["widgetScheduled"],"#FFE3BD","#884000"),("Milo",strings["msgTerapia"],"20:00",strings["widgetPlanned"],"#E8E9EB","#343B44")]
            else:
                rows=[("Luna",strings["msgVaccinazione"],"18/12","", "#FFDDDD","#982621"),("Max",strings["msgAntiparassitario"],"21/12","", "#FFE3BD","#884000"),("Milo",strings["msgVisitaVeterinaria"],"28/12","", "#DCEFE0","#145A32")]
            for i,(name,desc,badge,sub,bg,fg) in enumerate(rows):
                y=(170 if kind=="therapy" else 110)+i*(65 if kind=="therapy" else 87)
                ax=119 if kind=="therapy" else 28;side=55 if kind=="therapy" else 67
                d.ellipse((ax,y+4,ax+side,y+4+side),fill=SECONDARY)
                avatar=Image.open(ASSETS/("paw_dog.png" if i==1 else "paw_cat.png")).convert("RGBA");avatar.thumbnail((side-15,side-15),Image.Resampling.LANCZOS)
                image.alpha_composite(avatar,(ax+(side-avatar.width)//2,y+4+(side-avatar.height)//2))
                if kind=="therapy":
                    d.rounded_rectangle((25,y+10,107,y+53),radius=12,fill=bg);centered(66,y+31,badge,76,23,True,fg)
                    txt(185,y+1,name,180,24,True);txt(185,y+29,desc,180,21)
                    symbol(d,"check" if i==0 else "clock",382,y+1,25,fg);txt(412,y+3,sub,121,20,False,fg)
                else:
                    symbol(d,("alert","clock","check")[i],81,y+48,25,fg)
                    txt(115,y+3,name,250,30,True);txt(115,y+36,desc,250,22)
                    d.rounded_rectangle((391,y+14,534,y+64),radius=18,fill=bg);centered(462,y+39,badge,132,27,True,fg)
                if i<2:d.line((25,y+(63 if kind=="therapy" else 83),535,y+(63 if kind=="therapy" else 83)),fill=mix(PANEL,INK,.18),width=1)
            button(25,h-54,535,h-10,strings["widgetAll"])
    directory=RES/("drawable-nodpi" if lang=="en" else f"drawable-{lang}-nodpi");directory.mkdir(parents=True,exist_ok=True)
    image.save(directory/f"bau_widget_preview_{kind}.png",optimize=True)

def main():
    shared=RES/"drawable-nodpi"
    for kind,asset in MASCOTS.items():
        art=Image.open(ASSETS/f"muffin_{asset}.webp").convert("RGBA")
        art = art.crop(art.getchannel("A").getbbox())
        art.thumbnail((256,256),Image.Resampling.LANCZOS)
        art.save(shared/f"bau_widget_muffin_{kind}.webp",lossless=True)
    # Android 12+ can use previewLayout instead of previewImage. Both paths
    # deliberately refer to the same localized, demo-only preview image.
    for kind in MASCOTS:
        (RES / "layout" / f"bau_widget_preview_{kind}.xml").write_text(
            f'''<FrameLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent" android:layout_height="match_parent">
  <ImageView android:layout_width="match_parent" android:layout_height="match_parent"
      android:scaleType="fitCenter" android:src="@drawable/bau_widget_preview_{kind}"
      android:contentDescription="@string/bau_widget_{kind}" />
</FrameLayout>
''', encoding="utf-8")
        # A launcher may briefly show initialLayout before the provider loads.
        # Never show a different mascot or fictional pet data in that state.
        (RES / "layout" / f"bau_widget_initial_{kind}.xml").write_text(
            f'''<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent" android:layout_height="match_parent"
    android:orientation="horizontal" android:gravity="top|center_horizontal"
    android:padding="13dp" android:background="@drawable/bau_widget_loading_panel">
  <TextView android:layout_width="0dp" android:layout_weight="1" android:layout_height="wrap_content"
      android:fontFamily="@font/bau_baloo_bold" android:textSize="16sp" android:textColor="#542719"
      android:text="@string/bau_widget_{kind}" android:maxLines="2" android:ellipsize="end" />
  <ImageView android:layout_width="48dp" android:layout_height="48dp" android:layout_marginStart="3dp"
      android:scaleType="fitCenter" android:src="@drawable/bau_widget_muffin_{kind}"
      android:contentDescription="Muffin" />
</LinearLayout>
''', encoding="utf-8")
    if "--static" in __import__("sys").argv:
        for lang in ("it", "en", "fr", "es", "de"):
            strings=json.loads((ROOT/"lib/l10n"/f"app_{lang}.arb").read_text())
            for kind in MASCOTS: preview(kind,lang,strings)
        return
    flutter = shutil.which("flutter") or str(Path(os.environ.get("FLUTTER_ROOT", Path.home() / "flutter")) / "bin" / "flutter")
    subprocess.run([flutter, "test", "--no-pub", "test/widget_preview_render_test.dart", "--dart-define=BAUBOOK_WIDGET_CAPTURE=true", "--dart-define=BAUBOOK_PLUS_PREVIEW=true"], cwd=ROOT, check=True)

if __name__=="__main__":
    main()
