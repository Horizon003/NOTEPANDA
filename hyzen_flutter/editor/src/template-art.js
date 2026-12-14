// Each graphic is one replaceable picture in the document. Titles, diagrams,
// captions and the other slide objects remain native, editable elements.
export function illustration([ink, accent, paper], style = 0) {
  const canvas = document.createElement('canvas')
  canvas.width = 900
  canvas.height = 760
  const g = canvas.getContext('2d')
  const white = '#ffffff'
  function disk(x, y, r, color) {
    g.fillStyle = color
    g.beginPath()
    g.arc(x, y, r, 0, Math.PI * 2)
    g.fill()
  }
  function box(x, y, w, h, color) {
    g.fillStyle = color
    g.fillRect(x, y, w, h)
  }
  function path(d, color) {
    g.fillStyle = color
    g.fill(new Path2D(d))
  }
  function line(d, color, width = 5) {
    g.lineWidth = width
    g.strokeStyle = color
    g.stroke(new Path2D(d))
  }
  function rotate(x, y, angle, callback) {
    g.save()
    g.translate(x, y)
    g.rotate((angle * Math.PI) / 180)
    callback()
    g.restore()
  }
  function arch(x, y, w, h, color) {
    g.beginPath()
    g.moveTo(x, y + h)
    g.lineTo(x, y + w / 2)
    g.arc(x + w / 2, y + w / 2, w / 2, Math.PI, 2 * Math.PI)
    g.lineTo(x + w, y + h)
    g.fillStyle = color
    g.fill()
  }
  function star(x, y, r, color) {
    rotate(x, y, 0, () => {
      g.scale(r / 100, r / 100)
      path('M 0 -100 Q 8 -8 100 0 Q 8 8 0 100 Q -8 8 -100 0 Q -8 -8 0 -100', color)
    })
  }
  box(0, 0, 900, 760, paper)
  switch (style) {
    case 1: {
      // A sunlit reading room with a long row of books.
      const gold = '#dfa764'
      arch(210, 38, 480, 630, accent)
      disk(512, 223, 108, gold)
      path('M210 372 Q358 246 542 358 Q608 420 690 348 V615 H210Z', ink)
      box(447, 38, 6, 601, paper)
      box(210, 290, 480, 6, paper)
      box(0, 632, 900, 128, ink)
      const books = [
        [160, 270, accent],
        [213, 226, gold],
        [266, 315, white],
        [319, 242, paper],
        [372, 292, gold],
      ]
      for (const [x, height, color] of books) {
        box(x, 632 - height, 47, height, color)
        box(x + 6, 642 - height, 35, 6, ink)
        box(x + 6, 653 - height, 35, 2, ink)
        box(x + 6, 608, 35, 5, ink)
      }
      rotate(452, 625, 18, () => {
        box(0, -260, 62, 260, accent)
        box(0, -241, 62, 6, paper)
        box(0, -31, 62, 3, paper)
      })
      box(563, 470, 117, 162, white)
      disk(622, 470, 59, white)
      break
    }
    case 2: {
      // Offset, glazed facades share a common vanishing point.
      box(0, 0, 900, 760, ink)
      for (let i = 0; i < 7; i++) {
        const x = 90 * i + 45,
          y = 50 * i + 54
        const main = i % 2 ? paper : accent
        path('M' + x + ' ' + y + ' L' + (x + 264) + ' ' + (y + 120) + ' V850 H' + x + 'Z', main)
        for (let j = 0; j < 6; j++) {
          const xx = x + 12 + j * 13
          box(xx, y + j * 6 + 18, 3, 800, ink)
        }
      }
      break
    }
    case 3: {
      // A stack of offset exercise books and an open one on top.
      const peach = '#ffbb8d',
        violet = '#ad96f0'
      box(0, 0, 900, 760, paper)
      disk(449, 357, 319, violet)
      disk(449, 357, 261, accent)
      for (const [x, y, color, rotation] of [
        [443, 552, ink, -7],
        [439, 495, accent, 6],
        [453, 444, peach, -3],
      ]) {
        rotate(x, y, rotation, () => {
          box(-219, -13, 438, 78, color)
          box(-202, -4, 411, 53, white)
          box(-183, 24, 392, 3, violet)
          box(-150, 38, 360, 2, paper)
        })
      }
      rotate(447, 346, -5, () => {
        path('M-224 -96 Q-120 -158 0 -81 Q119 -159 224 -96 V105 Q126 60 0 128 Q-113 61 -224 105Z', ink)
        path('M-202 -118 Q-99 -155 0 -77 V109 Q-99 39 -202 76Z', white)
        path('M202 -118 Q99 -155 0 -77 V109 Q99 39 202 76Z', paper)
        for (let n = -86; n < 44; n += 26) {
          line('M-173 ' + n + ' q82 -9 146 34', violet, 4)
          line('M173 ' + n + ' q-82 -9 -146 34', violet, 4)
        }
        path('M88 -122 l32 -6 v118 l-16 -11 -16 17Z', peach)
      })
      star(313, 132, 47, white)
      star(381, 100, 19, white)
      star(622, 167, 28, peach)
      break
    }
    case 4: {
      // Offset ruled pages and a magnified section.
      for (let i = 0; i < 18; i++) {
        box(0, 24 + i * 44, 900, 1, '#c0d0da')
        box(45 + i * 46, 0, 1, 760, '#c0d0da')
      }
      rotate(400, 380, -14, () => {
        box(-188, -264, 376, 528, accent)
      })
      rotate(430, 378, 6, () => {
        box(-187, -264, 374, 528, white)
        box(-141, -210, 226, 18, ink)
        for (let i = 0; i < 10; i++) box(-141, -145 + i * 37, i % 4 === 3 ? 174 : 278, 6, accent)
      })
      rotate(551, 365, -40, () => {
        box(-21, 154, 42, 232, ink)
        disk(0, 0, 171, ink)
        disk(0, 0, 151, paper)
        for (let i = 0; i < 6; i++) box(-80 + i * 29, 66 - i * i * 6, 20, 24 + i * i * 6, accent)
        line('M-86 38 Q-9 33 74 -86', ink, 8)
      })
      break
    }
    case 5: {
      const amber = '#f6bd54'
      disk(337, 388, 226, ink)
      path('M190 497 L115 661 L346 590Z', ink)
      disk(540, 292, 211, amber)
      path('M482 447 L709 551 L665 366Z', amber)
      for (let i = 0; i < 3; i++) disk(453 + 80 * i, 285, 21, ink)
      star(208, 110, 78, accent)
      break
    }
    case 6: {
      box(0, 0, 900, 760, accent)
      rotate(432, 355, 14, () => {
        for (let i = 0; i < 10; i++) {
          g.rotate(Math.PI / 5)
          g.beginPath()
          g.ellipse(0, -207, 86, 176, 0, 0, Math.PI * 2)
          g.fillStyle = i % 2 ? paper : white
          g.fill()
        }
        disk(0, 0, 113, ink)
        star(0, 0, 75, '#f0ba59')
      })
      break
    }
    case 7: {
      const fruit = '#ffad77'
      box(0, 0, 900, 760, ink)
      for (let i = 0; i < 8; i++) disk(731, 366, 642 - i * 77, i % 2 ? ink : accent)
      rotate(406, 351, -13, () => {
        path('M-61 18 L-4 239 H81 L24 18Z', fruit)
        path('M-225 -72 H-67 L190 -215 V215 L-67 72 H-225Z', paper)
        box(-130, -72, 72, 144, accent)
        g.beginPath()
        g.ellipse(190, 0, 98, 215, 0, 0, Math.PI * 2)
        g.fillStyle = white
        g.fill()
        g.beginPath()
        g.ellipse(194, 0, 75, 174, 0, 0, Math.PI * 2)
        g.fillStyle = fruit
        g.fill()
        disk(159, 0, 52, ink)
      })
      star(654, 100, 53, white)
      break
    }
    case 8: {
      box(0, 0, 900, 760, ink)
      const cyan = '#72dbd7'
      for (let i = 1; i < 15; i++) for (let j = 1; j < 13; j++) disk(i * 60, j * 60, 3, accent)
      for (let i = -2; i <= 2; i++) {
        const n = i * 34
        line(
          'M0 ' + (520 + n) + ' H207 L370 ' + (357 + n) + ' H585 L762 ' + (180 + n) + ' H900',
          i === 0 ? white : cyan,
          5,
        )
        disk(207, 520 + n, 7, paper)
        disk(585, 357 + n, 7, paper)
      }
      for (const [x, y] of [
        [280, 446],
        [521, 356],
        [695, 247],
      ]) {
        disk(x, y, 70, cyan)
        disk(x, y, 53, ink)
        disk(x, y, 23, white)
      }
      break
    }
    case 9: {
      const sage = '#38766a',
        sun = '#ea9840'
      box(0, 570, 900, 190, accent)
      arch(236, 35, 428, 535, white)
      arch(254, 52, 392, 518, sun)
      disk(528, 207, 82, white)
      path('M254 376 Q336 197 485 323 T646 309 V570 H254Z', sage)
      box(438, 49, 7, 520, white)
      box(252, 280, 393, 7, white)
      box(184, 421, 538, 145, ink)
      box(201, 405, 232, 124, paper)
      box(440, 405, 252, 124, paper)
      box(184, 511, 538, 62, sun)
      box(184, 553, 538, 53, ink)
      box(196, 604, 15, 57, ink)
      box(693, 604, 15, 57, ink)
      box(130, 441, 74, 160, ink)
      box(691, 441, 73, 160, ink)
      break
    }
    case 10: {
      box(0, 0, 900, 760, ink)
      disk(476, 373, 259, '#eaad69')
      path('M0 370 L248 214 L561 462 L765 280 L900 395 V760 H0Z', paper)
      path('M0 472 L248 302 L561 526 L765 322 L900 469 V760 H0Z', accent)
      path('M0 625 Q140 464 352 530 Q678 647 900 397 V760 H0Z', ink)
      break
    }
    default: {
      for (let i = 0; i < 12; i++) {
        const x = 20 + i * 74,
          dy = 210 * Math.sin(i * 0.49)
        box(x, 335 - dy, 54, 425 + dy, accent)
        disk(x + 27, 335 - dy, 27, accent)
        disk(x + 27, 259 - dy, 13, ink)
      }
    }
  }
  return canvas.toDataURL('image/png')
}
