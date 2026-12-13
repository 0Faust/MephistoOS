#!/usr/bin/env python3
"""Four isolated Umbriel experiments. All compositor IPC goes through Adapter."""
import argparse
from contextlib import ExitStack
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess as sp
import sys
import tempfile
import time

from PIL import Image, ImageChops

HERE = Path(__file__).resolve().parent


def until(fn, seconds=6):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        value = fn()
        if value:
            return value
        time.sleep(.03)
    raise RuntimeError("Истекло время ожидания: " + fn.__name__)


def stop(proc):
    if proc.poll() is None:
        proc.terminate()
        try:
            proc.wait(3)
        except sp.TimeoutExpired:
            proc.kill()
            proc.wait()


class Adapter:
    def __init__(self, binary, env):
        self.binary = binary
        self.env = env

    def windows(self):
        return json.loads(sp.check_output([self.binary,"windows","--json"],env=self.env,timeout=3))

    def action(self, *args):
        sp.run([self.binary,"msg",*map(str,args)],env=self.env,check=True,timeout=3)


class Stand:
    def __init__(self,binary,env,out,stack):
        self.env, self.out, self.stack = env,out,stack
        self.adapter = Adapter(binary,env)

    def spawn(self, args, name, **extra):
        log = self.stack.enter_context((self.out / (name+".log")).open("wb"))
        proc = sp.Popen(args,env=self.env|extra,stdout=log,stderr=log)
        self.stack.callback(stop,proc)
        return proc

    def terminal(self, kind,color):
        app = "mephisto-probe-"+kind
        proc = self.spawn(["foot","-a",app,"-o","colors-dark.background="+color,
                           "/usr/bin/sleep","240"],kind)
        def mapped():
            if proc.poll() is not None:
                raise RuntimeError("foot завершился: "+kind)
            return next((w for w in self.adapter.windows() if w["app_id"]==app and w["visible"]),None)
        return proc,until(mapped)

    def window(self, wid):
        return next(w for w in self.adapter.windows() if w["id"]==wid)

    def shot(self,name,wid=None):
        path = self.out/(name+".png")
        sp.run(["grim",*(["-T",wid] if wid else []),str(path)],env=self.env,timeout=3,check=True)
        return path


def marker(image):
    return sum(r>170 and g<90 and b>170 for r,g,b in image.convert("RGB").getdata())


def thumbnails(s):
    proc,w = s.terminal("thumb","ff00ff")
    try:
        time.sleep(.4)
        source = s.shot("window-before",w["id"])
        with Image.open(source) as img:
            if marker(img)<200:
                raise RuntimeError("Исходный снимок не содержит тестового окна")
            img.thumbnail((176,110))
            img.save(s.out/"cached-preview.png")
        s.adapter.action("window-minimize",w["id"])
        until(lambda:s.window(w["id"])["minimized"])
        result = {"cached":True}
        try:
            path = s.shot("window-minimized",w["id"])
            with Image.open(path) as img:
                result["live_marker_pixels"] = marker(img)
        except (sp.SubprocessError,OSError) as e:
            result["live_capture_error"] = str(e)
        viewer = s.spawn(["mpv","--no-config","--no-audio","--gpu-context=wayland",
                          "--wayland-app-id=mephisto-probe-preview","--image-display-duration=inf",
                          str(s.out/"cached-preview.png")],"preview")
        until(lambda:any(w["app_id"]=="mephisto-probe-preview" and w["visible"] for w in s.adapter.windows()))
        time.sleep(.35)
        with Image.open(s.shot("switcher-cache")) as img:
            if marker(img)<100:
                raise RuntimeError("Кэшированная миниатюра отсутствует на экране")
        stop(viewer)
        s.adapter.action("window-restore-minimized")
        until(lambda:not s.window(w["id"])["minimized"])
        return result
    finally:
        stop(proc)


def effects(s):
    proc,w = s.terminal("quake","ff00ff")
    try:
        time.sleep(.5)
        before = s.shot("off")
        s.adapter.action("effect-screen-set","quake")
        frames = []
        for i in range(5):
            time.sleep(.08)
            frames.append(s.shot("quake-"+str(i)))
        s.adapter.action("effect-screen-set","off")
        time.sleep(.4)
        after = s.shot("after-quake")
        def box(path):
            with Image.open(path) as img:
                r,g,b=img.convert("RGB").split()
                return ImageChops.multiply(ImageChops.multiply(r.point(lambda x:255*(x>170)),
                       b.point(lambda x:255*(x>170))),g.point(lambda x:255*(x<90))).getbbox()
        base=box(before)
        positions=[box(f) for f in frames]
        if not base or None in positions or len(set(positions))<2 or box(after)!=base:
            raise RuntimeError("Сдвиг маркера или возврат исходной геометрии не подтверждён")
        return {"before":base,"quake":positions,"restored":box(after)}
    finally:
        s.adapter.action("effect-screen-set","off")
        stop(proc)


def drag(s):
    proc,w=s.terminal("throw","22aa44")
    try:
        wid=w["id"]
        s.adapter.action("window-move-to","top_left",20,30,"--window",wid)
        time.sleep(.3)
        samples=[]
        def position(phase):
            win=s.window(wid)
            samples.append((phase,time.monotonic(),win["x"],win["y"]))
        position("start")
        if s.pointer:
            import selectors
            pad = sp.Popen([sys.executable,str(HERE/"gesture.py")],env=s.env,
                           stdout=sp.PIPE,text=True,bufsize=1)
            s.stack.callback(stop,pad)
            try:
                with selectors.DefaultSelector() as events:
                    events.register(pad.stdout,selectors.EVENT_READ)
                    deadline=time.monotonic()+45
                    while time.monotonic()<deadline:
                        if not events.select(.25):
                            continue
                        line=pad.stdout.readline()
                        if not line:
                            raise RuntimeError("Окно ввода закрылось до отпускания кнопки")
                        data=json.loads(line)
                        if data=="release":
                            break
                        dx,dy=data
                        if dx or dy:
                            s.adapter.action("window-move-by",dx,dy,"--window",wid)
                            position("drag")
                    else:
                        raise RuntimeError("За 45 секунд жест не получен")
            finally:
                stop(pad)
        else:
            for step in range(6):
                s.adapter.action("window-move-by",9,3,"--window",wid)
                time.sleep(.035)
                position("drag")
        if len(samples)<3:
            raise RuntimeError("Недостаточно точек для оценки скорости")
        a,b=samples[-3],samples[-1]
        vx,vy=((b[i]-a[i])/(b[1]-a[1]) for i in (2,3))
        for step in range(12):
            dt=.04
            dx,dy=round(vx*dt),round(vy*dt)
            if not (dx or dy):
                break
            s.adapter.action("window-move-by",dx,dy,"--window",wid)
            time.sleep(dt)
            position("throw")
            vx*=.80
            vy*=.80
        s.shot("after-throw")
        if samples[-1][2:]==b[2:] or samples[0][2:]==b[2:]:
            raise RuntimeError("Геометрия окна не подтверждает перенос и инерцию")
        return {"input":"pointer" if s.pointer else "synthetic drag and release","samples":samples}
    finally:
        stop(proc)


def privacy(s):
    results={}
    for kind in ("control","private"):
        video=s.out/(kind+".mkv")
        name="record-"+kind
        rec=s.spawn(["wf-recorder","-D","--no-dmabuf","-c","ffv1","-f",str(video)],name,
                    WAYLAND_DEBUG="client")
        def first_frame():
            if rec.poll() is not None:
                raise RuntimeError("Рекордер завершился до первого кадра")
            with (s.out/(name+".log")).open("rb") as f:
                return any(b"screencopy_frame" in line and b".ready(" in line for line in f)
        until(first_frame)
        proc,w=s.terminal(kind,"ff00ff")
        try:
            time.sleep(.6)
            if not s.window(w["id"])["visible"]:
                raise RuntimeError("Тестовое окно не отображается")
            with Image.open(s.shot("screen-"+kind)) as img:
                on_screen=marker(img)
            try:
                with Image.open(s.shot("direct-"+kind,w["id"])) as img:
                    direct=marker(img)
            except (sp.SubprocessError,OSError) as e:
                direct={"error":str(e)}
            time.sleep(.3)
        finally:
            rec.send_signal(signal.SIGINT)
            rec.wait(6)
            stop(proc)
        if rec.returncode:
            raise RuntimeError("Ошибка записи видео")
        # Decode every recorded frame, including the one that first contains the mapped window.
        pixels=sp.check_output(["ffmpeg","-v","error","-i",str(video),"-vf","scale=64:64",
                "-fps_mode","passthrough","-f","rawvideo","-pix_fmt","rgb24","-"],timeout=15)
        stride=64*64*3
        counts=[marker(Image.frombytes("RGB",(64,64),pixels[i:i+stride]))
                for i in range(0,len(pixels),stride)]
        results[kind]={"frames":len(counts),"marked_frames":sum(v>0 for v in counts),
                       "max_marker":max(counts,default=0),"screen_marker":on_screen,"direct_marker":direct}
    c,p=results["control"],results["private"]
    results["screen_recording_verified"]=(c["marked_frames"]>0 and p["frames"]>1 and p["marked_frames"]==0)
    results["output_grim_verified"]=(c["screen_marker"]>200 and p["screen_marker"]==0)
    results["direct_grim_verified"]=(isinstance(c["direct_marker"],int) and c["direct_marker"]>200
                                      and p["direct_marker"]==0)
    return results


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output",type=Path)
    parser.add_argument("--binary",default="umbriel")
    parser.add_argument("--pointer",action="store_true",help="Использовать мышь в тесте броска")
    args=parser.parse_args()
    binary=shutil.which(args.binary)
    if not binary:
        parser.error("Укажите --binary /путь/к/umbriel")
    os.umask(0o077)
    out=args.output.resolve()
    out.mkdir(parents=True,exist_ok=False)
    parent=Path(os.environ["XDG_RUNTIME_DIR"])/os.environ["WAYLAND_DISPLAY"]
    # Short Unix socket paths; preserve results outside this private runtime.
    root=Path(tempfile.mkdtemp(prefix="mephisto-probe-"))
    env={k:os.environ[k] for k in ("PATH","LANG","LD_LIBRARY_PATH") if k in os.environ}
    for key,name in (("HOME","home"),("XDG_RUNTIME_DIR","run"),("XDG_CONFIG_HOME","config"),
                     ("XDG_STATE_HOME","state"),("XDG_DATA_HOME","data"),("XDG_CACHE_HOME","cache")):
        path=root/name
        path.mkdir(mode=0o700)
        env[key]=str(path)
    env.update(WAYLAND_DISPLAY=str(parent),WLR_BACKENDS="wayland",GDK_BACKEND="wayland")
    report={"binary":binary,"runtime":str(root)}
    with ExitStack() as stack:
        log=stack.enter_context((out/"compositor.log").open("w"))
        compositor=sp.Popen(["dbus-run-session","--",binary,"-c",str(HERE/"config.toml")],
                            env=env,stdout=log,stderr=log,start_new_session=True)
        def end_session():
            try:
                os.killpg(compositor.pid,signal.SIGTERM)
            except ProcessLookupError:
                pass
            compositor.wait(timeout=5)
        stack.callback(end_session)
        def ipc_socket():
            if compositor.poll() is not None:
                raise RuntimeError("Umbriel завершился; см. compositor.log")
            return next((root/"run").glob("umbriel-wayland-*.sock"),None)
        sock=until(ipc_socket,12)
        env.update(UMBRIEL_SOCKET=str(sock),WAYLAND_DISPLAY=sock.name[len("umbriel-"):-len(".sock")])
        s=Stand(binary,env,out,stack)
        s.pointer=args.pointer
        for test in (thumbnails,effects,drag,privacy):
            try:
                report[test.__name__]=test(s)
            except (OSError,RuntimeError,sp.SubprocessError,ValueError,StopIteration) as e:
                report[test.__name__]={"error":str(e)}
            (out/"summary.json").write_text(json.dumps(report,indent=2)+"\n")
    print(out/"summary.json")
    return int(any("error" in report[t] for t in ("thumbnails","effects","drag","privacy"))
               or not all(report["privacy"].get(k) for k in
               ("screen_recording_verified","output_grim_verified","direct_grim_verified")))


if __name__=="__main__":
    sys.exit(main())
