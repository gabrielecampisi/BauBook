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

def preview(kind, lang, strings):
    # Default BauBook palette, never real personal data in the launcher picker.
    titlekeys={"deadlines":"widgetDeadlines","therapy":"widgetTherapy","muffin":"widgetMuffin","stats":"widgetStats","quick":"widgetQuick"}
    image=Image.new("RGBA",(560,400 if kind in ("deadlines","therapy") else 340),(0,0,0,0))
    d=ImageDraw.Draw(image); h=image.height
    d.rounded_rectangle((2,2,557,h-3),radius=46,fill=PANEL,outline=WHITE,width=5)
    title=strings[titlekeys[kind]]
    def txt(x,y,t,w,size=28,bold=False,color=INK):
        d.text((x,y),t,font=fit_text(d,t,w,size,bold,minimum=15),fill=color)
    def lines(text,width,size):
        f=font(size,True); out=[]; cur=""
        for word in text.split():
            test=(cur+" "+word).strip()
            if cur and d.textlength(test,font=f)>width:
                out.append(cur);cur=word
            else:cur=test
        return out+[cur] if cur else out
    def button(x0,y0,x1,y1,label):
        d.rounded_rectangle((x0,y0,x1,y1),radius=20,fill=ACCENT)
        d.text(((x0+x1)//2,(y0+y1)//2),label,font=fit_text(d,label,x1-x0-18,24,True,minimum=14),fill=WHITE,anchor="mm")
    if kind=="muffin":
        paste_muffin(image,kind,(18,50,220,260))
        txt(256,27,title,280,34,True)
        d.rounded_rectangle((249,80,535,237),radius=30,fill=SECONDARY)
        ls=lines(strings["widgetMuffinTherapy"],250,22)
        for i,t in enumerate(ls[:5]):txt(263,91+i*27,t,250,22,False)
        button(249,255,535,310,strings["widgetGoTherapy"])
    else:
        txt(27,26,title,423,34,True);paste_muffin(image,kind,(466,10,72,80))
        if kind in ("quick","stats"):
            keys=("widgetEvent","widgetNewTherapy","widgetLogWeight","journalAddNote") if kind=="quick" else ("widgetPetsCount","widgetActiveCount","widgetDueCount","widgetEventsCount")
            for i,key in enumerate(keys):
                x=25+(i%2)*258;y=99+(i//2)*111;bg=SECONDARY if i%2==0 else ACCENT;fg=INK if i%2==0 else WHITE
                d.rounded_rectangle((x,y,x+246,y+101),radius=22,fill=bg)
                if kind=="stats":
                    txt(x+13,y+8,str([3,2,5,12][i]),215,39,True,fg)
                    txt(x+13,y+62,strings[key],220,24,False,fg)
                else:
                    # Simple glyphs, corresponding to the native actions, not another mascot.
                    glyph=["+","Rx","kg","+"][i]
                    d.text((x+123,y+25),glyph,font=font(30,True),fill=fg,anchor="mm")
                    d.text((x+123,y+65),strings[key],font=fit_text(d,strings[key],225,24,True,minimum=16),fill=fg,anchor="mm")
        else:
            if kind=="therapy":
                txt(28,85,"1 / 3 · "+strings["widgetTherapyProgress"],498,25)
                d.rounded_rectangle((28,118,532,129),radius=5,fill=SECONDARY);d.rounded_rectangle((28,118,196,129),radius=5,fill="#328d49")
                rows=[("Luna",strings["msgTerapia"],"08:00",strings["widgetCompleted"],"#DCEFE0","#145A32"),("Max",strings["msgTerapia"],"14:00",strings["widgetScheduled"],"#FFE3BD","#884000"),("Milo",strings["msgTerapia"],"20:00",strings["widgetPlanned"],"#E8E9EB","#343B44")]
            else:
                rows=[("Luna",strings["msgVaccinazione"],"18/12","", "#FFDDDD","#982621"),("Max",strings["msgAntiparassitario"],"21/12","", "#FFE3BD","#884000"),("Milo",strings["msgVisitaVeterinaria"],"28/12","", "#DCEFE0","#145A32")]
            for i,(name,desc,badge,sub,bg,fg) in enumerate(rows):
                y=(135 if kind=="therapy" else 89)+i*(65 if kind=="therapy" else 80)
                d.ellipse((28,y+3,80,y+55),fill=SECONDARY)
                avatar=Image.open(ASSETS/("paw_dog.png" if i==1 else "paw_cat.png")).convert("RGBA")
                avatar.thumbnail((40,40),Image.Resampling.LANCZOS)
                image.alpha_composite(avatar,(35+(40-avatar.width)//2,y+9+(40-avatar.height)//2))
                txt(92,y,name,260,26,True);txt(92,y+29,desc,260,21)
                d.rounded_rectangle((369,y+5,533,y+56),radius=15,fill=bg)
                d.text((451,y+17 if sub else y+30),badge,font=font(21,True),fill=fg,anchor="mm")
                if sub:d.text((451,y+39),sub,font=fit_text(d,sub,151,18,True,minimum=13),fill=fg,anchor="mm")
                if i<2:d.line((27,y+61,533,y+61),fill="#D5CABD",width=1)
            button(28,h-56,532,h-11,strings["widgetAll"])
    directory=RES/("drawable-nodpi" if lang=="en" else f"drawable-{lang}-nodpi")
    directory.mkdir(parents=True,exist_ok=True)
    image.save(directory/f"bau_widget_preview_{kind}.png",optimize=True)
    (directory/"bau_widget_preview_animals.png").unlink(missing_ok=True)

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
    for lang in ("it","en","fr","es","de"):
        strings=json.loads((ROOT/"lib/l10n"/f"app_{lang}.arb").read_text())
        for kind in MASCOTS:
            preview(kind,lang,strings)
    # Actual Flutter captures are optional, since the simulator may be unavailable.
    if "--capture" in __import__("sys").argv:
        flutter = shutil.which("flutter") or str(Path(os.environ.get("FLUTTER_ROOT", Path.home() / "flutter")) / "bin" / "flutter")
        subprocess.run([flutter, "test", "test/widget_preview_render_test.dart", "--dart-define=BAUBOOK_WIDGET_CAPTURE=true", "--dart-define=BAUBOOK_PLUS_PREVIEW=true"], cwd=ROOT, check=True)

if __name__=="__main__":
    main()
