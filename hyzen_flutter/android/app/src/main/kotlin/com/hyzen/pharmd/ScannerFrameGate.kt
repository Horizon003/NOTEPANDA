package com.hyzen.pharmd

import kotlin.math.abs
import kotlin.math.sqrt

/** Platform-independent live quality and capture state; never used to crop the final still. */
internal object ScannerFrameQuality {
    enum class Issue { NONE, TOO_DARK, TOO_BLURRY, MOVE_CLOSER, FIT_PAGE }
    data class Reading(val issue: Issue, val fingerprint: FloatArray)

    /** Sample a small page-relative grid, not the entire camera buffer. */
    fun assess(gray: ScanVision.Gray, quad: DoubleArray): Reading {
        if (gray.w < 8 || gray.h < 8 || !ScanVision.validQuad(quad.toList()))
            return Reading(Issue.FIT_PAGE, FloatArray(0))
        var twiceArea = 0.0
        for (i in 0..3) {
            val j = (i + 1) % 4
            twiceArea += quad[2*i] * quad[2*j+1] - quad[2*j] * quad[2*i+1]
        }
        val issue = when {
            quad.any { it < .012 || it > .988 } -> Issue.FIT_PAGE
            abs(twiceArea) * .5 < .16 -> Issue.MOVE_CLOSER
            else -> Issue.NONE
        }
        if (issue != Issue.NONE) return Reading(issue, FloatArray(0))
        // Map page coordinates through a homography, so a slight change in camera
        // position does not by itself turn the same page into a new signature.
        val pixelQuad = DoubleArray(8) { i -> quad[i] * if (i % 2 == 0) (gray.w - 1) else (gray.h - 1) }
        val m = ScanVision.homography(1.0, 1.0, pixelQuad)
        val n = 18
        val signature = FloatArray(n*n)
        var sum = 0.0
        var squared = 0.0
        var lapSquared = 0.0
        var samples = 0
        for (y in 0 until n) for (x in 0 until n) {
            var cell = 0.0
            // Multiple samples per cell avoid aliasing a single row of text.
            for (dy in 0..2) for (dx in 0..2) {
                val u = .05 + .9 * (x + (dx+.5)/3.0) / n
                val v = .05 + .9 * (y + (dy+.5)/3.0) / n
                val z = m[6]*u + m[7]*v + m[8]
                if (!z.isFinite() || abs(z) < 1e-8) return Reading(Issue.FIT_PAGE, FloatArray(0))
                val px = (m[0]*u + m[1]*v + m[2])/z
                val py = (m[3]*u + m[4]*v + m[5])/z
                if (!px.isFinite() || !py.isFinite()) return Reading(Issue.FIT_PAGE, FloatArray(0))
                val tone = gray.sample(px, py)
                val lap = 4*tone - gray.sample(px-2,py) - gray.sample(px+2,py) - gray.sample(px,py-2) - gray.sample(px,py+2)
                cell += tone; sum += tone; squared += tone*tone; lapSquared += lap*lap; samples++
            }
            signature[y*n+x] = (cell/9.0).toFloat()
        }
        val mean = sum / samples
        val contrast = sqrt((squared/samples - mean*mean).coerceAtLeast(0.0))
        // A blank/very low-detail page is not declared blurred: manual capture
        // remains available, and low-detail auto capture is intentionally cautious.
        val quality = when {
            mean < 65 -> Issue.TOO_DARK
            contrast > 9 && lapSquared/samples < 32 -> Issue.TOO_BLURRY
            else -> Issue.NONE
        }
        // Normalize exposure but avoid amplifying noise on almost blank pages.
        val cellMean = signature.average()
        val cellSpread = sqrt(signature.sumOf { (it-cellMean)*(it-cellMean) } / signature.size).coerceAtLeast(20.0)
        for (i in signature.indices) signature[i] = ((signature[i]-cellMean)/cellSpread).toFloat()
        return Reading(quality, signature)
    }
}

/** Requires several fresh frames stable relative to a fixed anchor, not merely
 * relative to the previous frame (which would allow slow camera drift). */
internal class ScannerFrameGate {
    enum class State { SEARCHING, FIT_PAGE, MOVE_CLOSER, TOO_DARK, TOO_BLURRY, TRACKING, HOLD_STILL, DUPLICATE, READY }
    data class Decision(val state: State, val quad: DoubleArray?, val locked: Boolean)
    private var anchor: DoubleArray? = null
    private var stableSince = 0L
    private var stableFrames = 0
    private var lastAt: Long? = null
    private var shown: DoubleArray? = null
    private var misses = 0
    private var captured: FloatArray? = null

    fun resetTracking() {
        anchor = null; stableSince = 0; stableFrames = 0; lastAt = null; shown = null; misses = 0
    }
    fun markCaptured(fingerprint: FloatArray?) {
        if (fingerprint != null && fingerprint.isNotEmpty()) captured = fingerprint.copyOf()
        resetTracking()
    }
    private fun resetStability() { anchor = null; stableFrames = 0; stableSince = 0 }
    fun observe(at: Long, q: DoubleArray?, quality: ScannerFrameQuality.Reading?, auto: Boolean): Decision {
        val prior = lastAt
        if (prior != null && (at <= prior || at-prior > 550)) resetTracking()
        lastAt = at
        if (q == null || !ScanVision.validQuad(q.toList()) || quality == null) {
            resetStability(); misses++
            if (misses >= 3) shown = null
            return Decision(State.SEARCHING, shown?.copyOf(), false)
        }
        misses = 0
        shown = q.copyOf()
        val bad = when (quality.issue) {
            ScannerFrameQuality.Issue.NONE -> null
            ScannerFrameQuality.Issue.TOO_DARK -> State.TOO_DARK
            ScannerFrameQuality.Issue.TOO_BLURRY -> State.TOO_BLURRY
            ScannerFrameQuality.Issue.MOVE_CLOSER -> State.MOVE_CLOSER
            ScannerFrameQuality.Issue.FIT_PAGE -> State.FIT_PAGE
        }
        if (bad != null) { resetStability(); return Decision(bad, shown, false) }
        val previous = captured
        val fingerprint = quality.fingerprint
        if (auto && previous != null && previous.size == fingerprint.size && fingerprint.isNotEmpty()) {
            val distance = previous.indices.sumOf { abs(previous[it]-fingerprint[it]).toDouble() } / fingerprint.size
            if (distance < .27) { resetStability(); return Decision(State.DUPLICATE, shown, false) }
        }
        val start = anchor
        if (start == null || ScanVision.cornerDistance(start, q) > .022) {
            anchor = q.copyOf(); stableSince = at; stableFrames = 1
        } else stableFrames++
        val elapsed = at-stableSince
        val locked = stableFrames >= 3 && elapsed >= 350
        val ready = auto && stableFrames >= 4 && elapsed >= 850
        return Decision(if (ready) State.READY else if (locked) State.HOLD_STILL else State.TRACKING, shown, locked)
    }
}
