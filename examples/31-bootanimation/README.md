# 31-bootanimation: draw, pack, and check a boot animation

* `frames.c` writes the images (a ring with a light that turns) as PNG files, without a library, and
  `desc.txt`.
* `bootanim.py` and `bootanim.sh` (same options, same output) make the archive and check it:

      make                                    bin/bootanimation.zip, 720x1348 divided by 2
      make SIZE="960 540"                     for another panel: keep its ratio
      ./bootanim.py check bin/bootanimation.zip
      make check                              no device needed

`bootanimation` is silent about errors: a compressed image, a last line without an end of line, or
a part that does not exist give a black screen. The command `check` applies the rules of
`BootAnimation.cpp`.

To see it on a device where partitions can be modified (see ../31-product, which does it):

    adb push bin/bootanimation.zip /product/media/
    adb shell su root "setprop service.bootanim.exit 0; start bootanim"
    adb shell su root setprop service.bootanim.exit 1      # end of the animation
