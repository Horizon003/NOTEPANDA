// A cover is a composition of independently selectable layers. Keep the
// title in one text box, even when the type wraps onto a second line.
export function titleSlide(index, theme, example, { T, S, I }) {
  const [, ink, accent, tint, family, title, topic] = theme
  const white = '#ffffff'
  const tag = (x = 72, y = 62, color = accent, w = 708) =>
    T(topic.toUpperCase(), x, y, w, 48, 20, color, true, { family: 'Arial' })
  const credit = (x = 72, y = 607, color = accent, w = 700) =>
    T(example.byline, x, y, w, 80, 22, color, false, { family: 'Arial' })
  const headline = (x, y, w, h, size, color = ink, bold = true) =>
    T(title, x, y, w, h, size, color, bold, { family, lineHeight: 1.08 })
  switch (index) {
    case 1:
      tag()
      S(72, 125, 1136, 2, ink)
      headline(69, 196, 693, 315, 106, ink, false)
      // An abstract shelf of individually editable book spines.
      S(842, 237, 58, 307, ink)
      S(910, 187, 67, 357, accent)
      S(984, 273, 42, 271, ink)
      S(1040, 198, 128, 346, accent, 'round')
      S(1060, 219, 88, 88, tint, 'ellipse')
      S(1060, 462, 88, 7, tint)
      S(1060, 482, 88, 7, tint)
      S(72, 545, 1136, 2, ink)
      credit(72, 600, ink)
      return tint
    case 2:
      tag(70, 63, tint)
      S(72, 148, 68, 8, '#84bef7')
      headline(66, 231, 696, 302, 70, white)
      credit(72, 612, tint)
      I(792, 0, 488, 720)
      return ink
    case 3:
      tag(72, 63, tint)
      headline(69, 199, 679, 320, 84, white)
      S(72, 551, 126, 6, '#ffbb8d')
      credit(72, 603, tint)
      I(765, 0, 515, 720)
      return ink
    case 4:
      tag(70, 57)
      S(72, 119, 1136, 3, ink)
      headline(67, 204, 632, 269, 81, ink, false)
      T('A study of recall in small groups', 72, 468, 649, 80, 29, accent)
      I(780, 169, 428, 390)
      S(72, 586, 1136, 2, ink)
      credit(72, 617, ink)
      T('2026', 1038, 615, 170, 42, 25, accent, true, { align: 'right' })
      return white
    case 5:
      tag(70, 62, ink)
      headline(67, 175, 625, 316, 65, ink)
      T('01', 74, 566, 136, 88, 58, accent, true)
      T('Listen closely. Take turns.', 210, 592, 566, 62, 26, ink)
      I(709, 116, 552, 470)
      return tint
    case 6:
      I(0, 0, 548, 720)
      tag(612, 72, ink, 577)
      headline(607, 197, 598, 312, 101, ink, false)
      S(612, 526, 548, 2, ink)
      credit(612, 569, ink, 564)
      return tint
    case 7:
      tag(70, 56, accent)
      headline(70, 156, 663, 323, 84, ink)
      S(72, 542, 118, 10, accent)
      credit(72, 596, ink, 643)
      I(744, 49, 493, 622)
      return tint
    case 8:
      tag(70, 57, '#72dbd7')
      headline(66, 129, 1139, 162, 82, white)
      I(68, 286, 1144, 259)
      S(72, 568, 1136, 2, accent)
      credit(72, 615, tint)
      return ink
    case 9:
      tag(75, 79, accent)
      headline(71, 200, 546, 321, 66)
      credit(75, 581, ink, 558)
      I(648, 65, 569, 586)
      return tint
    case 10:
      tag(74, 49, ink)
      headline(71, 121, 1007, 179, 80, ink, false)
      I(0, 315, 1280, 405)
      S(1114, 65, 86, 86, '#eaad69', 'ellipse')
      return white
    case 11:
      tag(72, 62, accent)
      headline(69, 164, 695, 301, 75, ink)
      credit(72, 610, ink)
      // The skyline is made of separate shapes, including its circular markers.
      for (const [i, h] of [139, 237, 273, 411, 498].entries()) {
        const x = 786 + i * 87,
          y = 638 - h
        S(x, y, 68, h, i % 2 ? ink : accent)
        S(x, y - 81, 68, 68, i % 2 ? accent : ink, 'ellipse')
      }
      return tint
    default:
      tag()
      headline(70, 195, 805, 260, 83)
      credit()
      S(72, 538, 1136, 3, accent)
      return white
  }
}
