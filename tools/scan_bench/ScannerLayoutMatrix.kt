package com.hyzen.pharmd

/** Host JVM check: run with ScannerLayoutGeometry.kt, no Android emulator required. */
fun main() {
    val sizes = listOf(280 to 530, 320 to 550, 360 to 640, 390 to 844, 412 to 915,
        640 to 280, 844 to 390, 1024 to 768, 768 to 1024)
    val controls = listOf(ScannerSlot.CLOSE, ScannerSlot.LIGHT, ScannerSlot.MODE, ScannerSlot.SHUTTER, ScannerSlot.DONE)
    var cases = 0
    for ((width, height) in sizes) for (scale in listOf(1f, 2f)) for (pages in listOf(0, 1, 30)) {
        val w = width - if (width > height) 34 else 0
        val h = height - if (width > height) 32 else 48
        val bounds = ScannerLayoutGeometry.calculate(w, h, 1f, scale, pages)
        val visible = bounds.filterValues { it.w > 0 && it.h > 0 }
        val name = "${width}x$height scale=$scale pages=$pages"
        for (slot in controls) {
            val r = bounds.getValue(slot)
            check(r.w >= 48 && r.h >= 48) { "$name $slot under 48dp: $r" }
        }
        check(bounds.getValue(ScannerSlot.PREVIEW).let { it.w > 0 && it.h > 0 }) { "$name empty preview" }
        check((ScannerSlot.STRIP in visible) == (pages > 0)) { "$name thumbnail visibility" }
        for ((slot, r) in visible) {
            check(r.x >= 0 && r.y >= 0 && r.right <= w && r.bottom <= h) { "$name $slot out of bounds" }
            for ((other, q) in visible) if (other != slot) check(!r.overlaps(q)) { "$name $slot overlaps $other" }
        }
        cases++
        println("PASS $name")
    }
    println("$cases/$cases scanner geometry cases passed")
}
