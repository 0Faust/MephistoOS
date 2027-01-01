# The Classic studio

Sources of the Classic skin's live scene (`shell/widgets/ClassicStudio.qml`, `shell/shaders/classic_studio.frag`).
The room is a model rendered at 640x360 with every light apart; the shader adds them up again.

    blender -b --factory-startup -P studio.py -- out room 5000     # also: curtain 1500, tie 1200, cat 2500
    python painting.py look.png                                     # the picture on the wall, to look at (studio.py hangs it)
    python city.py; python sky.py                                   # the city and the clouds outside (bake.py calls them)
    python bake.py out ../../shell/assets/classic ../../shell/widgets/StudioMap.js

Needs Blender 5 and numpy, pillow, scipy, OpenEXR. `comp.py` holds the tone curve the shader repeats.
`studio_still_*.png` are stills of the scene for the lock screen, the palette and the previews.
