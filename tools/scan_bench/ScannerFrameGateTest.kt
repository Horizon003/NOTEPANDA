package com.hyzen.pharmd

/** Host JVM regression tests. No camera service or Android runtime needed. */
fun main() {
    var tests = 0
    fun test(name: String, block: () -> Unit) { block(); tests++; println("PASS $name") }
    val q = doubleArrayOf(.12,.12,.88,.12,.88,.88,.12,.88)
    val good = ScannerFrameQuality.Reading(ScannerFrameQuality.Issue.NONE, FloatArray(324) { if (it%3==0) 1f else -.5f })
    val different = ScannerFrameQuality.Reading(ScannerFrameQuality.Issue.NONE, FloatArray(324) { -good.fingerprint[it] })
    fun frames(g: ScannerFrameGate, begin: Long, quality: ScannerFrameQuality.Reading = good, auto: Boolean = true): ScannerFrameGate.Decision {
        var r = g.observe(begin,q,quality,auto)
        for (i in 1..9) r = g.observe(begin+100*i,q,quality,auto)
        return r
    }
    test("stable fresh frames enable auto capture only after dwell") {
        val g=ScannerFrameGate()
        for (i in 0..8) check(g.observe(i*100L,q,good,true).state != ScannerFrameGate.State.READY)
        check(g.observe(900,q,good,true).state == ScannerFrameGate.State.READY)
    }
    test("manual mode never auto captures") { check(frames(ScannerFrameGate(),0,auto=false).state != ScannerFrameGate.State.READY) }
    test("slow corner drift cannot accumulate stability") {
        val g=ScannerFrameGate()
        for (i in 0..25) {
            val drift=q.mapIndexed { j,v -> v + if (j%2==0) i*.004 else 0.0 }.toDoubleArray()
            check(g.observe(i*100L,drift,good,true).state != ScannerFrameGate.State.READY)
        }
    }
    test("stale frames reset stability") {
        val g=ScannerFrameGate()
        for (i in 0..7) g.observe(i*100L,q,good,true)
        check(g.observe(1600,q,good,true).state != ScannerFrameGate.State.READY)
    }
    test("missing frames hold outline briefly but cancel dwell") {
        val g=ScannerFrameGate()
        for (i in 0..7) g.observe(i*100L,q,good,true)
        check(g.observe(800,null,null,true).quad != null)
        check(g.observe(900,null,null,true).quad != null)
        check(g.observe(1000,null,null,true).quad == null)
        check(g.observe(1100,q,good,true).state != ScannerFrameGate.State.READY)
    }
    test("duplicate content stays blocked after page leaves frame") {
        val g=ScannerFrameGate(); g.markCaptured(good.fingerprint)
        for (i in 0..5) g.observe(i*100L,null,null,true)
        check(frames(g,600).state == ScannerFrameGate.State.DUPLICATE)
    }
    test("a different page at the same four corners can capture") {
        val g=ScannerFrameGate(); g.markCaptured(good.fingerprint)
        check(frames(g,0,different).state == ScannerFrameGate.State.READY)
    }
    test("quality failures block automatic capture") {
        for (issue in ScannerFrameQuality.Issue.entries.filter { it != ScannerFrameQuality.Issue.NONE }) {
            val g=ScannerFrameGate()
            val bad=ScannerFrameQuality.Reading(issue,good.fingerprint)
            check(frames(g,0,bad).state != ScannerFrameGate.State.READY)
        }
    }
    test("real sampled dark page is flagged") {
        val gray=ScanVision.Gray(320,400,FloatArray(320*400){30f})
        check(ScannerFrameQuality.assess(gray,q).issue == ScannerFrameQuality.Issue.TOO_DARK)
    }
    test("real sampled sharp text page yields a usable signature") {
        val w=320; val h=400
        val gray=ScanVision.Gray(w,h,FloatArray(w*h){ i ->
            val x=i%w; val y=i/w
            if(y%18 in 0..3 && x in 50..268) 35f else 235f
        })
        val reading=ScannerFrameQuality.assess(gray,q)
        check(reading.issue == ScannerFrameQuality.Issue.NONE) { reading.issue }
        check(reading.fingerprint.size == 324 && reading.fingerprint.all { it.isFinite() })
    }
    test("low-frequency blurry texture is flagged") {
        val w=320; val h=400
        val gray=ScanVision.Gray(w,h,FloatArray(w*h){ i -> 140f+(i%w)*.3f })
        check(ScannerFrameQuality.assess(gray,q).issue == ScannerFrameQuality.Issue.TOO_BLURRY)
    }
    test("cropped or distant page is not auto-ready") {
        val gray=ScanVision.Gray(320,400,FloatArray(320*400){230f})
        check(ScannerFrameQuality.assess(gray,doubleArrayOf(0.0,.1,.9,.1,.9,.9,0.0,.9)).issue == ScannerFrameQuality.Issue.FIT_PAGE)
        check(ScannerFrameQuality.assess(gray,doubleArrayOf(.3,.3,.6,.3,.6,.6,.3,.6)).issue == ScannerFrameQuality.Issue.MOVE_CLOSER)
    }
    println("$tests/$tests scanner gate tests passed")
}
