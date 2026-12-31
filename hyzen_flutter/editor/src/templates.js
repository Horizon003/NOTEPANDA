import { illustration } from './template-art.js'
import { titleSlide } from './slide-covers.js'
import { examples } from './slide-copy.js'
export { illustration }
import {
  object,
  textBox,
  shape,
  image,
  coverCrop,
  chart,
  table,
  rich,
  run,
  newSlide,
  ink,
  paper,
} from './model.js'

export const wordTitles = [
  'Blank Document',
  'Professional CV',
  'Modern Resume',
  'Academic Assignment',
  'Academic Report',
  'Research Document',
  'Business Letter',
  'Cover Letter',
  'Meeting Notes',
  'Project Proposal',
  'Professional Report',
  'Simple Invoice',
  'Personal Notes',
]
export const slideTitles = [
  'Blank Presentation',
  'Modern Minimal',
  'Corporate Business',
  'Startup Pitch Deck',
  'Academic Presentation',
  'Educational Presentation',
  'Creative Portfolio',
  'Marketing Presentation',
  'Technology Presentation',
  'Project Presentation',
  'Professional Report',
  'Data Presentation',
  'NotePanda Notebook',
]
export const layouts = [
  'Title slide',
  'Section divider',
  'Text and image',
  'Two columns',
  'Image focus',
  'Comparison',
  'Data and chart',
  'Timeline',
  'Summary',
  'Closing',
  'Blank',
]
export function wordTemplate(index) {
  const themes = [
    ['#25242b', '#5c5680', '#f3f2fa'],
    ['#163C37', '#24635b', '#e5f2ed'],
    ['#362b59', '#7651bb', '#eee7fb'],
    ['#232532', '#355579', '#e9eef6'],
    ['#243754', '#325b8d', '#e2ebf7'],
    ['#20332d', '#347565', '#e7f3ef'],
    ['#263646', '#36649a', '#e7eef7'],
    ['#402e33', '#934e48', '#ffeddf'],
    ['#483967', '#6e528e', '#f2edfa'],
    ['#173f42', '#086d6c', '#e0f1f0'],
    ['#293957', '#475c8b', '#eaf0f9'],
    ['#173d34', '#266456', '#e9f4ed'],
    ['#383045', '#7c4666', '#f8ebf1'],
  ]
  const colors = themes[index]
  const [navy, accent, tint] = colors
  const family = [1, 3, 5, 7].includes(index) ? 'Georgia' : 'Arial'
  const content = [],
    objects = [],
    assets = {}
  const style = (size, color = ink, font = family) => ({
    type: 'textStyle',
    attrs: { fontSize: size + 'px', color, fontFamily: font },
  })
  function line(text, size = 17, color = ink, attrs = {}, bold = false, font = family) {
    content.push({
      type: 'paragraph',
      attrs,
      content: text ? [run(text, [style(size, color, font), ...(bold ? [{ type: 'bold' }] : [])])] : [],
    })
  }
  function heading(text, level = 2, size = 23) {
    content.push({
      type: 'heading',
      attrs: { level, role: level === 1 ? 'title' : 'heading2', after: 10 },
      content: [run(text, [style(size, level === 1 ? navy : accent), { type: 'bold' }])],
    })
  }
  function title(text, size = 44) {
    heading(text, 1, size)
  }
  function overline(text) {
    line(text.toUpperCase(), 14, accent, { after: 10 }, true, 'Arial')
  }
  function rule() {
    content.push({ type: 'horizontalRule' })
  }
  function list(items) {
    content.push({
      type: 'bulletList',
      content: items.map((text) => ({
        type: 'listItem',
        content: [{ type: 'paragraph', content: [run(text, [style(17)])] }],
      })),
    })
  }
  function grid(rows) {
    content.push({
      type: 'table',
      content: rows.map((row, i) => ({
        type: 'tableRow',
        content: row.map((text) => ({
          type: i === 0 ? 'tableHeader' : 'tableCell',
          attrs: { fill: i === 0 ? tint : '#ffffff', border: '#cdd1d8' },
          content: [
            {
              type: 'paragraph',
              content: [
                run(text, [
                  style(15, i === 0 ? navy : ink, 'Arial'),
                  ...(i === 0 ? [{ type: 'bold' }] : []),
                ]),
              ],
            },
          ],
        })),
      })),
    })
  }
  let header = '',
    footer = '',
    numbers = false,
    margin = 76
  switch (index) {
    case 0:
      line('')
      break
    case 1:
      title('Nadia Karim', 48)
      overline('Clinical pharmacist  /  Lahore, Pakistan')
      line('nadia@example.com   ·   +92 300 000 0000   ·   English and Urdu', 15)
      rule()
      heading('Professional profile')
      line(
        'Hospital pharmacist with four years of experience supporting patient education, medication reviews and multidisciplinary ward rounds.',
      )
      heading('Clinical experience')
      line('Clinical pharmacist   ·   City Teaching Hospital', 18, navy, { after: 4 }, true)
      line('2023 – Present', 14, accent)
      list([
        'Coordinated medication reviews for two inpatient wards.',
        'Developed a discharge checklist with nursing colleagues.',
      ])
      line('Resident pharmacist   ·   Community Health Centre', 18, navy, { after: 4 }, true)
      line('2022 – 2023', 14, accent)
      list([
        'Prepared patient education materials in Urdu and English.',
        'Led weekly reviews of the team’s follow-up records.',
      ])
      heading('Education and registration')
      line('Doctor of Pharmacy (Pharm.D)   ·   2022')
      line('Registered pharmacist   ·   Punjab Pharmacy Council')
      heading('Professional development')
      line('Patient communication, clinical audit and evidence review')
      footer = 'Nadia Karim    /    Clinical pharmacist'
      break
    case 2:
      overline('Research & operations')
      title('Amina Shah', 54)
      line('Operations associate   /   amina@example.com', 18, accent)
      rule()
      heading('Selected achievements')
      list([
        'Reduced appointment delays by improving the weekly handover.',
        'Coordinated six student clinics with a team of twelve volunteers.',
      ])
      line(
        'Prepared a single timetable for three departments. The team could see available rooms and faculty assignments at a glance.',
      )
      heading('Work history')
      line('Research assistant   ·   2024 – Present', 19, navy, {}, true)
      line('Maintained study records and prepared monthly reviews for the research team.')
      line('Program intern   ·   2023 – 2024', 19, navy, {}, true)
      line('Organized workshops and built a reusable registration process.')
      heading('Education')
      line('BSc, Health Sciences    /    2023')
      heading('Skills')
      line('Data analysis    ·    Facilitation    ·    English and Urdu')
      heading('Selected project')
      line('Clinic attendance dashboard', 19, navy, { after: 4 }, true)
      line(
        'Combined weekly attendance logs into a report for the student services office. The team uses it to plan opening hours.',
      )
      footer = 'Amina Shah    /    amina@example.com'
      break
    case 3:
      overline('Department of Pharmacy    /    Assignment 04')
      title('The role of clinical communication', 42)
      line('Submitted by Ayesha Ahmed     ·     Roll no. 042')
      line('Course  /  Pharmacy Practice     ·     14 October 2026', 16, accent)
      rule()
      heading('Introduction')
      line(
        'A clear explanation gives patients the confidence to take part in decisions about their care. This assignment examines three ways to make everyday consultations easier to understand.',
      )
      heading('Discussion')
      line(
        'Open questions help identify what a person already knows. Plain language and a brief recap support recall after the conversation.',
      )
      line(
        'In one classroom exercise, a student described the next step in her own words. Her partner noticed an ambiguity, asked a follow-up question and revised the explanation.',
      )
      heading('Reflection')
      line(
        'The example shows how a short pause can give someone the opportunity to point out a misunderstanding.',
      )
      heading('Conclusion')
      line('An effective consultation ends with a shared understanding of the next step.')
      heading('References')
      line('Add sources in the citation style required by your course.')
      numbers = true
      break
    case 4:
      header = 'PHARMACY PRACTICE     /     FIELD REPORT'
      numbers = true
      title('Community pharmacy access')
      line('A field report by the second professional year cohort', 20, accent)
      rule()
      heading('Executive summary')
      line(
        'Our class compared the opening hours of three neighborhood pharmacies and recorded which services were available at weekends.',
      )
      heading('Method')
      line(
        'Two students visited each site and copied the hours displayed at the entrance. A second pair checked the entries against the site records.',
      )
      heading('Observations')
      grid([
        ['Site', 'Weekday hours', 'Weekend hours'],
        ['North', '08 – 20', '09 – 17'],
        ['Central', '09 – 21', '09 – 20'],
        ['West', '08 – 18', 'Closed'],
      ])
      heading('Interpretation')
      line(
        'The western site was the only one closed all weekend. Central offered three hours more weekend coverage than North.',
      )
      heading('Limitations')
      line(
        'The three sites were within walking distance of campus. A larger sample would help assess whether this pattern extends beyond the study area.',
      )
      footer = 'Field observations    /    Example data'
      break
    case 5:
      header = 'WORKING PAPER     /     EDUCATION'
      numbers = true
      title('How students plan independent study', 38)
      line('S. Khan, R. Aziz   ·   Faculty of Pharmacy', 17, accent)
      rule()
      heading('Abstract')
      line(
        'This exploratory study asks how students distribute independent study time across a teaching week. The proposed diary method captures short sessions that retrospective interviews may miss.',
      )
      line('Keywords    study diary, learning, time management', 15, accent)
      heading('1. Research question')
      line('When do students plan to study, and how often do those plans change?')
      heading('2. Method')
      line(
        'Participants record planned and actual study sessions for seven days. Responses are summarized by day and subject.',
      )
      grid([
        ['Diary entry', 'Planned', 'Actual'],
        ['Morning review', '30 min', '20 min'],
        ['Study group', '45 min', '50 min'],
      ])
      heading('3. Results and limitations')
      line(
        'For these two example entries, group study lasted slightly longer than planned. Self-reported times may miss interruptions and short breaks.',
      )
      footer = 'Independent study    /    Sample diary entries'
      break
    case 6:
    case 7: {
      const cover = index === 7
      title(cover ? 'Hira Mahmood' : 'Northside Education Trust', 36)
      line(
        cover
          ? 'hira@example.com   /   Karachi'
          : '12 College Road   /   Lahore   /   office@example.com',
        16,
        accent,
      )
      rule()
      line('12 September 2026', 16, accent)
      line(cover ? 'Hiring Committee, Central Hospital' : 'The Director, Student Services')
      heading(cover ? 'Application for the graduate trainee role' : 'Request for a joint study workshop')
      line(cover ? 'Dear Hiring Committee,' : 'Dear Director,')
      line(
        cover
          ? 'I am applying for the graduate trainee position. My final-year placement showed me how much a careful handover can improve a busy clinical team’s day.'
          : 'I am writing to propose a practical workshop on study planning for first-year students. Our tutors can lead a small group session during the first week of term.',
      )
      line(
        cover
          ? 'I organized a weekly learning review with fellow trainees and maintained a shared case log. I would welcome the opportunity to bring that attention to detail to your department.'
          : 'We would appreciate access to a seminar room and a projector. Please let us know whether Tuesday or Thursday afternoon would suit your team.',
      )
      line(
        cover
          ? 'During a departmental audit I checked the records for missing entries, contacted the relevant teams and prepared a summary for my supervisor. I am particularly interested in the learning rounds described in your training program.'
          : 'Each student would leave with a plan for the coming week and a classmate to check in with. Our team can provide printed worksheets and collect a short evaluation at the end.',
      )
      line(
        cover
          ? 'I have enclosed my CV and can attend an interview on any weekday afternoon.'
          : 'I would be happy to send a session outline ahead of our meeting.',
      )
      line('Thank you for your time and consideration.')
      line('Yours sincerely,', 17, navy, { after: 26 })
      line(cover ? 'Hira Mahmood' : 'Omar Ali', 19, navy, {}, true)
      break
    }
    case 8:
      overline('Team meeting     /     18 September 2026')
      title('Rotation planning')
      line('Facilitator   Sara     ·     Notes   Ali     ·     35 minutes', 16, accent)
      rule()
      heading('Agenda')
      list(['Confirm placements and mentor availability.', 'Agree on the first feedback session.'])
      heading('Decisions')
      line(
        'Groups will rotate every two weeks. Students will submit a short reflection before each review.',
      )
      heading('Action items')
      grid([
        ['Task', 'Owner', 'Due'],
        ['Publish roster', 'Sara', '20 Sep'],
        ['Book rooms', 'Ali', '22 Sep'],
        ['Contact tutors', 'Maya', '23 Sep'],
      ])
      heading('Open question')
      line(
        'Can two mentors cover the same afternoon session? Sara will check with the faculty office before Friday.',
      )
      heading('Next meeting')
      line('25 September at 10 am, Room 12')
      footer = 'Student rotations    /    Minutes for circulation'
      break
    case 9:
      overline('Project proposal     /     Learning support')
      title('Peer study circles', 48)
      line('Prepared for the Student Council by the Learning Team', 18, accent)
      rule()
      heading('The opportunity')
      line(
        'First-year students want a regular time to ask questions in a small group. A weekly peer session can offer that space with a modest budget.',
      )
      heading('How it works')
      list([
        'Recruit six senior mentors.',
        'Run one forty-minute session per week for six weeks.',
        'Review attendance and anonymous feedback.',
      ])
      heading('Delivery plan')
      grid([
        ['Phase', 'Timing', 'Owner'],
        ['Recruitment', 'Week 1', 'Council'],
        ['Sessions', 'Weeks 2–7', 'Mentors'],
        ['Evaluation', 'Week 8', 'Research lead'],
      ])
      heading('How we’ll measure progress')
      line(
        'Compare attendance in the first and final weeks. Ask each group which topic they now feel confident explaining to a classmate.',
      )
      heading('Approval requested')
      line('Two seminar rooms and a print budget of Rs 4,000.')
      break
    case 10:
      header = 'LEARNING SERVICES    /    QUARTERLY REVIEW'
      numbers = true
      assets.cover = illustration(colors, 1)
      objects.push(image('cover', 540, 99, 167, 141, { page: 0 }))
      overline('Q3    /    2026')
      title('Service review', 39)
      line('Student support team', 18, accent, { after: 56 })
      rule()
      heading('Highlights')
      line(
        'The team extended evening support and increased the number of appointments completed each month.',
      )
      grid([
        ['Measure', 'Previous', 'Current'],
        ['Appointments', '162', '194'],
        ['Workshops', '8', '12'],
        ['Satisfaction', '86%', '91%'],
      ])
      heading('What changed')
      line(
        'The team added a second evening session and moved the sign-up desk closer to the library. Students booked 32 more appointments than last quarter.',
      )
      heading('Priorities for next quarter')
      list([
        'Run an extra drop-in session on Mondays.',
        'Track response times each week.',
        'Review student feedback before the term ends.',
      ])
      break
    case 11:
      overline('Studio North    /    Accounts')
      title('Invoice', 52)
      line('INV-026     ·     Issued 01 Oct 2026     ·     Due 15 Oct 2026', 16, accent)
      rule()
      heading('Bill to')
      line('Central College   /   Student Services')
      grid([
        ['Description', 'Quantity', 'Rate (Rs)', 'Total (Rs)'],
        ['Workshop', '2', '8,000', '16,000'],
        ['Handouts', '50', '40', '2,000'],
        ['Planning', '1', '4,000', '4,000'],
      ])
      line('Subtotal      Rs 22,000', 16, ink, { textAlign: 'right', before: 14, after: 6 })
      line('Amount paid      Rs 0', 16, ink, { textAlign: 'right', after: 12 })
      line('Amount due      Rs 22,000', 24, navy, { textAlign: 'right', after: 32 }, true)
      heading('Payment details')
      line('Please include invoice number INV-026 with your transfer.')
      line('For questions, contact accounts@example.com.', 16, accent)
      footer = 'Studio North     /     Workshop facilitation and learning materials'
      break
    case 12:
      overline('Personal notebook    /    Week 03')
      title('Study notes', 48)
      line('Pharmacy practice   ·   Wednesday', 18, accent)
      rule()
      heading('What I learned')
      line('Explaining a concept in my own words helps me spot gaps in my understanding.')
      heading('Questions for class')
      list([
        'How can we compare the two approaches?',
        'Which example would work in a community setting?',
      ])
      heading('In my own words')
      line(
        'Pair up with a classmate. Explain one point from memory and ask them to describe what they heard. Write down the part that needed a second explanation.',
      )
      heading('My next session')
      grid([
        ['Topic', 'Action'],
        ['Communication', 'Review lecture 3'],
        ['Research', 'Update reading list'],
      ])
      heading('One thing to revisit')
      line('Find a shorter example for the first part of the group discussion.')
      footer = 'Personal notes'
      numbers = true
      break
    default:
      throw Error('Unknown document template.')
  }
  return {
    version: 1,
    kind: 'word',
    doc: { type: 'doc', content },
    assets,
    objects,
    page: { size: 'A4', landscape: false, margin, background: paper, header, footer, numbers },
    styles: [],
  }
}

// Each theme has a subject, a type pairing and a coherent three-color palette.
export const themes = [
  [
    'Blank Presentation',
    '#292635',
    '#685398',
    '#ece8f7',
    'Arial',
    'Project overview',
    'Topic',
    'A clear objective',
    'Next steps',
  ],
  [
    'Modern Minimal',
    '#1c332d',
    '#2c735e',
    '#e3eee6',
    'Georgia',
    'The quiet library',
    'Study spaces',
    'Uninterrupted time',
    'A shared reading room',
  ],
  [
    'Corporate Business',
    '#182c48',
    '#295da3',
    '#e6eef9',
    'Arial',
    'Quarterly business review',
    'Operations  /  Q3',
    'Service quality',
    'Investing in support',
  ],
  [
    'Startup Pitch Deck',
    '#352850',
    '#6951bc',
    '#efe9ff',
    'Outfit',
    'A desk for every learner',
    'Study desk  /  Seed round',
    'The scheduling gap',
    'One place to book',
  ],
  [
    'Academic Presentation',
    '#273950',
    '#39658a',
    '#edf2f6',
    'Georgia',
    'How students learn',
    'Faculty seminar',
    'Research question',
    'Study design',
  ],
  [
    'Educational Presentation',
    '#143e39',
    '#21836e',
    '#dcf1e7',
    'Poppins',
    'Working together in class',
    'Learning lab',
    'Active listening',
    'Pair practice',
  ],
  [
    'Creative Portfolio',
    '#421d2b',
    '#bc4553',
    '#fde7df',
    'Georgia',
    'Selected work',
    'Maya Khan   /   2026',
    'Visual identity',
    'Editorial design',
  ],
  [
    'Marketing Presentation',
    '#382842',
    '#a24073',
    '#fae3ee',
    'Outfit',
    'Reaching new readers',
    'Autumn campaign',
    'The audience',
    'A familiar message',
  ],
  [
    'Technology Presentation',
    '#142c38',
    '#15718a',
    '#dff3f9',
    'Arial',
    'Connected campuses',
    'Technology roadmap',
    'Local access',
    'A reliable platform',
  ],
  [
    'Project Presentation',
    '#3b3021',
    '#945428',
    '#faecd9',
    'Outfit',
    'A better student lounge',
    'Project plan',
    'Student needs',
    'Our response',
  ],
  [
    'Professional Report',
    '#26384a',
    '#476080',
    '#e7edf4',
    'Georgia',
    'Annual impact report',
    'Outreach  /  2026',
    'Our commitments',
    'Progress in practice',
  ],
  [
    'Data Presentation',
    '#252249',
    '#554baf',
    '#eceafa',
    'Poppins',
    'Participation in numbers',
    'Insights  /  2026',
    'Reading the data',
    'From trends to action',
  ],
  ['NotePanda Notebook', '#20201E', '#242421', '#FFDA53', 'Outfit',
    'Study notebook', 'NotePanda', 'Key ideas', 'Next steps'],
]
export function layoutFor(themeIndex, index, asset = 'cover', ratio = '16:9') {
  const [, base, accent, tint, family, title, topic, idea, answer] = themes[themeIndex]
  const notebook = themeIndex === 12
  const sample = examples[notebook ? 4 : themeIndex]
  const items = []
  const T = (t, x, y, w, h, size = 32, color = base, bold = false, opts = {}) =>
    items.push(textBox(t, x, y, w, h, { fontSize: size, color, bold, family, ...opts }))
  const S = (x, y, w, h, color, style = 'rect') => items.push(shape(style, x, y, w, h, color))
  const I = (x, y, w, h) => items.push(image(asset, x, y, w, h, { crop: coverCrop(900, 760, w, h) }))
  function label(t = topic, color = accent) {
    T(t.toUpperCase(), 72, 54, 1124, 40, 19, color, true, { family: 'Arial' })
  }
  function caption(t) {
    T(t, 74, 626, 1100, 50, 19, accent, false, { family: 'Arial' })
  }
  let bg = paper
  switch (index) {
    case 0:
      if (notebook) {
        bg = tint
        S(72, 66, 312, 60, base)
        T('NOTEPANDA   /   STUDY', 92, 80, 280, 36, 23, tint, true)
        T('Study notebook', 68, 220, 1100, 145, 106, base, true)
        T('Concepts, evidence and reflection', 76, 390, 1040, 85, 46)
        S(76, 570, 1128, 4, base)
        T('Your name   /   Course   /   Date', 76, 604, 1000, 60, 28)
      } else bg = titleSlide(themeIndex, themes[themeIndex], sample, { T, S, I })
      break
    case 1:
      bg = accent
      T('01', 72, 72, 400, 170, 105, tint, true)
      S(72, 305, 1130, 2, tint)
      T(idea, 72, 370, 1100, 178, 74, paper, true)
      T(topic, 74, 602, 1100, 48, 24, tint)
      break
    case 2:
      label()
      T(idea, 72, 144, 554, 172, 54, base, true)
      T(sample.finding, 72, 330, 530, 315, 25, base, false, { lineHeight: 1.35 })
      I(666, 86, 542, 550)
      break
    case 3:
      bg = tint
      label()
      T(sample.context, 72, 123, 1150, 121, 54, base, true)
      for (const [i, heading] of [idea, answer].entries()) {
        const x = 72 + i * 582
        S(x, 283, 525, 3, accent)
        T(heading, x, 318, 515, 110, 37, base, true)
        T(i ? sample.response : sample.finding, x, 421, 518, 242, 23, base, false, { lineHeight: 1.35 })
      }
      break
    case 4:
      bg = base
      I(0, 0, 1280, 510)
      T(answer, 72, 565, 1120, 106, 53, paper, true)
      break
    case 5:
      label()
      T('Before and after', 72, 112, 1150, 110, 60, base, true)
      items.push(
        table([['What we track', 'Before', 'After'], ...sample.measures], 72, 258, 1135, 326, {
          header: base,
          fontSize: 25,
          fill: paper,
        }),
      )
      caption('Source   /   Team review, illustrative figures')
      break
    case 6:
      label()
      T(sample.metric, 72, 115, 1120, 100, 57, base, true)
      items.push(
        chart(72, 253, 734, 354, {
          values: [...sample.values],
          labels: ['Q1', 'Q2', 'Q3', 'Q4'],
          fill: accent,
        }),
      )
      T(String(sample.values[3]), 862, 281, 340, 148, 107, base, true)
      T(sample.unit, 866, 438, 332, 158, 28, accent)
      caption('Source   /   Program records, example data')
      break
    case 7:
      bg = tint
      label()
      T('The next twelve weeks', 72, 114, 1115, 116, 57, base, true)
      S(90, 337, 1080, 4, accent)
      for (const [i, step] of ['Prepare', 'Build', 'Pilot', 'Review'].entries()) {
        const x = 80 + i * 287
        S(x, 322, 34, 34, base, 'ellipse')
        T('Week ' + (i * 3 + 1), x, 256, 258, 50, 23, accent, true)
        T(step, x, 402, 266, 82, 38, base, true)
        T(sample.steps[i], x, 497, 250, 128, 24, base)
      }
      break
    case 8:
      label()
      T('Three takeaways', 72, 111, 1156, 112, 60, base, true)
      for (const [i, text] of [idea, answer, sample.takeaway].entries()) {
        const y = 257 + i * 122
        S(72, y, 1132, 2, tint)
        T('0' + (i + 1), 72, y + 26, 122, 65, 34, accent, true)
        T(text, 220, y + 22, 957, 90, 33, base)
      }
      break
    case 9:
      bg = base
      label(topic, tint)
      T('Thank you', 70, 220, 1100, 167, 106, paper, true)
      T(sample.ask, 75, 410, 1095, 134, 38, tint)
      T(sample.contact, 75, 607, 1095, 59, 24, paper)
      break
  }
  if (notebook && index !== 10) {
    // These locked shapes also survive PPTX and PDF export.
    const top = index === 0 ? 720 : 36
    if (index) items.unshift(shape('rect', 0, 0, 1280, top, tint, {locked:true}))
    const grid = []
    for (let x = 32; x < 1280; x += 48)
      grid.push(shape('rect', x, 0, 1, top, '#EDC843', {locked:true}))
    for (let y = 16; y < top; y += 48)
      grid.push(shape('rect', 0, y, 1280, 1, '#EDC843', {locked:true}))
    items.splice(index ? 1 : 0, 0, ...grid)
  }
  const slide = newSlide(bg, items, layouts[index])
  if (themeIndex && index !== 10)
    slide.notes = [
      sample.byline,
      sample.context,
      sample.finding,
      sample.response,
      answer,
      'Replace the example figures with your own before presenting.',
      'Explain the main change in the chart and its source.',
      sample.steps.join(' · '),
      sample.takeaway,
      sample.ask,
    ][index]
  if (ratio !== '16:9') resizeSlide(slide, 720, ratio === '4:3' ? 960 : 1280)
  return slide
}
export function resizeSlide(slide, oldHeight, height) {
  // Preserve object sizes when the content still fits. Repeated switches
  // between widescreen and standard must not progressively shrink a layout.
  if (!slide.objects.length) return
  const start = Math.min(...slide.objects.map((item) => item.y))
  const end = Math.max(...slide.objects.map((item) => item.y + item.h))
  const scale = Math.min(1, height / (end - start || 1))
  const offset = Math.min(
    height - end * scale,
    Math.max(-start * scale, (height - oldHeight * scale) / 2),
  )
  for (const item of slide.objects) {
    item.x = 640 + (item.x - 640) * scale
    item.y = item.y * scale + offset
    item.w *= scale
    item.h *= scale
    if (item.fontSize) item.fontSize *= scale
    if (item.strokeWidth) item.strokeWidth *= scale
    if (scale < 1 && item.doc) {
      const adjust = (node) => {
        for (const mark of node.marks || []) {
          const size = mark.attrs?.fontSize
          if (size?.endsWith('px')) mark.attrs.fontSize = parseFloat(size) * scale + 'px'
        }
        if (node.attrs?.size) node.attrs.size *= scale
        for (const child of node.content || []) adjust(child)
      }
      adjust(item.doc)
    }
  }
}
export function deckTemplate(index, previewOnly = false) {
  return {
    version: 1,
    kind: 'slides',
    theme: index,
    ratio: '16:9',
    assets:
      index && (!previewOnly || ![1, 11].includes(index))
        ? { cover: illustration(themes[index].slice(1, 4), index) }
        : {},
    slides: index
      ? Array.from({ length: previewOnly ? 1 : 10 }, (_, i) => layoutFor(index, i))
      : [newSlide()],
  }
}
