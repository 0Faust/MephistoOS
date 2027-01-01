import numpy as np, OpenEXR, sys
from PIL import Image
def load(f):
    with OpenEXR.File(f, separate_channels=True) as e:
        return {k: v.pixels.astype(np.float32) for p in e.parts for k, v in p.channels.items()}
def rgb(ch, name): return np.stack([ch[[k for k in ch if k.endswith(f"{name}.{c}")][0]] for c in "RGB"], -1)
def lights(f):
    ch = load(f); G = ["sky","sun","set","fill","lamp","crt","pvm","neon","air","fairy"]
    L = {g: rgb(ch, "Combined_" + g) for g in G}
    a = ch[[k for k in ch if k.endswith("Combined.A")][0]]
    idx = ch[[k for k in ch if "Index" in k or "IndexOB" in k][0]]
    return L, a, idx, ch
def tone(x, e=1.5):
    # filmic on the brightness, the colour kept (a channel curve burned lamp light to orange)
    x = np.maximum(x, 0) * e; l = x.max(-1, keepdims=True) + 1e-6
    t = l * (1 + l / 9) / (1 + l); k = np.clip((l - 1.2) / 6, 0, .75)
    y = x / l * t; return np.clip(y * (1 - k) + t * k, 0, 1) ** (1 / 2.2)
STATES = {
 "day":   dict(sky=(.85,.95,1.1), sun=(1.5,1.35,1.1), fill=(.55,.56,.6), crt=(.05,.12,.09), pvm=(.1,.08,.05), fairy=(.25,.25,.25)),
 "sunset":dict(sky=(.75,.45,.5), set=(1.9,.95,.5), fill=(.26,.21,.28), lamp=(.7,.7,.7), crt=(.1,.25,.18), pvm=(.2,.16,.1), neon=(.5,.5,.5), fairy=(.7,.7,.7)),
 "night": dict(sky=(.06,.08,.19), fill=(.035,.035,.065), lamp=(1,1,1), crt=(.2,.55,.38), pvm=(.45,.36,.25), neon=(.9,.9,.9), air=(0,0,0), fairy=(1,1,1)),
 "nolamp":dict(sky=(.08,.11,.25), fill=(.03,.03,.06), crt=(.25,.7,.5), pvm=(.5,.4,.28), neon=(1,1,1), air=(1,1,1), fairy=(1,1,1))}
if __name__ == "__main__":
    L, a, idx, ch = lights(sys.argv[1]); print([k for k in ch][:6], np.unique(idx).astype(int))
    for n in sys.argv[2].split(","):
        x = sum(L[g] * np.array(c, np.float32) for g, c in STATES[n].items())
        sky = {"day": (.45,.68,.9), "sunset": (.85,.5,.45), "night": (.07,.08,.2), "nolamp": (.07,.08,.2)}[n]
        y = tone(x) * 1.0; y = y * (a[..., None] > .5) + np.array(sky) * (a[..., None] <= .5)
        Image.fromarray((y*255).astype(np.uint8)).resize((1920,1080), 0).save(f"v_{n}.png")
