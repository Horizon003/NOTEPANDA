// Editable example copy and illustrative figures for the ten related layouts
// in each presentation. A new slide inherits the project’s chosen theme.
export const examples = [
  {
    byline: 'Project team',
    context: 'A shared goal',
    finding:
      'Start with the change you want people to notice. A concrete example can make the problem easier to understand.',
    response: 'Choose one improvement that can be tested with the people who raised the issue.',
    takeaway: 'Decide what success looks like.',
    measures: [
      ['People reached', '120', '194'],
      ['Monthly sessions', '8', '12'],
      ['Satisfaction', '86%', '91%'],
    ],
    metric: 'Participants by quarter',
    unit: 'people in the final group',
    values: [18, 31, 42, 54],
    steps: ['Collect examples', 'Choose a direction', 'Run a pilot', 'Share findings'],
    ask: 'What should we try first?',
    contact: 'team@example.com',
  },
  {
    byline: 'Campus library  /  Reading room study',
    context: 'Space for reading',
    finding:
      'In the hour between lectures, readers often lose their seats to group discussions. They asked for a place where they could keep their books open.',
    response:
      'Reserve the east bay for quiet reading. Move group work to the rooms beside the entrance.',
    takeaway: 'Review the seating plan after exams.',
    measures: [
      ['Quiet seats', '24', '46'],
      ['Group rooms', '2', '4'],
      ['Open until', '6 pm', '8 pm'],
    ],
    metric: 'Evening visits',
    unit: 'readers on a typical Thursday',
    values: [23, 28, 35, 42],
    steps: ['Map busy hours', 'Mark quiet areas', 'Try new hours', 'Count visits'],
    ask: 'Where do you read best?',
    contact: 'library@example.com',
  },
  {
    byline: 'Operations team  /  September 2026',
    context: 'Time to resolution',
    finding:
      'Customers waited longest when a request moved between two teams. Both teams recorded the same details before passing the issue on.',
    response: 'Give each case one owner and share a single case history across the service desk.',
    takeaway: 'Review repeat requests at the weekly meeting.',
    measures: [
      ['Response time', '7 hours', '3 hours'],
      ['Repeat contacts', '19%', '11%'],
      ['Resolved first time', '61%', '76%'],
    ],
    metric: 'Cases resolved per day',
    unit: 'cases closed in one day',
    values: [48, 62, 73, 89],
    steps: ['Review tickets', 'Assign owners', 'Train staff', 'Check results'],
    ask: 'Approve a second service team?',
    contact: 'operations@example.com',
  },
  {
    byline: 'Study Desk   /   Founders’ presentation',
    context: 'An empty desk, a full room',
    finding:
      'Students walk from room to room looking for a seat. Meanwhile, unused reservations keep desks empty in a building just across campus.',
    response:
      'Show live availability, let students book a desk and release unused reservations after ten minutes.',
    takeaway: 'Invite two more campuses into the pilot.',
    measures: [
      ['Time to find a desk', '18 min', '4 min'],
      ['Unused bookings', '27%', '8%'],
      ['Weekly users', '120', '430'],
    ],
    metric: 'Weekly bookings',
    unit: 'bookings in the final week',
    values: [152, 298, 457, 624],
    steps: ['Recruit libraries', 'Map each floor', 'Test bookings', 'Measure usage'],
    ask: 'Help us open the next 500 desks.',
    contact: 'founders@example.com',
  },
  {
    byline: 'Learning Sciences Group  /  Faculty of Pharmacy',
    context: 'Recall after one week',
    finding:
      'When students explain a concept to a classmate, which details do they remember a week later? We compared two tutorial formats.',
    response:
      'Pairs took turns explaining a case. A second group reviewed the same case individually for the same amount of time.',
    takeaway: 'Repeat the study with a larger cohort.',
    measures: [
      ['Recall score', '63%', '78%'],
      ['Practice attempts', '2', '4'],
      ['Confidence rating', '3 / 5', '4 / 5'],
    ],
    metric: 'Median recall score',
    unit: 'percent recalled in the final test',
    values: [48, 65, 69, 78],
    steps: ['Recruit students', 'Run tutorials', 'Test recall', 'Discuss limits'],
    ask: 'How might prior knowledge affect recall?',
    contact: 'research@example.com',
  },
  {
    byline: 'Learning Lab   /   A class activity',
    context: 'Listen, then explain',
    finding:
      'A good listener can explain a partner’s idea in new words. Try this with a short story about a time you learned something difficult.',
    response:
      'One partner speaks for a minute. The other repeats the main idea and asks a question before they swap roles.',
    takeaway: 'Ask your partner what you missed.',
    measures: [
      ['Students speaking', '12', '24'],
      ['Follow-up questions', '4', '16'],
      ['Time per turn', '3 min', '1 min'],
    ],
    metric: 'Questions from the class',
    unit: 'questions in the final session',
    values: [4, 8, 13, 16],
    steps: ['Choose a story', 'Listen closely', 'Switch roles', 'Share a detail'],
    ask: 'What did your partner teach you?',
    contact: 'learninglab@example.com',
  },
  {
    byline: 'Independent designer based in Karachi',
    context: 'A visual language',
    finding:
      'The brief was a reading festival identity that would work on a bookmark, a poster and a sign viewed from the other end of the street.',
    response:
      'A paper flower became the central motif. Each edition uses a different crop and one additional ink color.',
    takeaway: 'Carry a recognizable motif across formats.',
    measures: [
      ['Print colors', '6', '3'],
      ['Poster formats', '1', '4'],
      ['Printed pieces', '8', '26'],
    ],
    metric: 'Editions in circulation',
    unit: 'pieces in the final collection',
    values: [8, 16, 20, 26],
    steps: ['Collect references', 'Sketch forms', 'Print proofs', 'Install signage'],
    ask: 'Let’s make the next edition.',
    contact: 'maya@example.com',
  },
  {
    byline: 'Community publishing  /  Autumn 2026',
    context: 'Finding a first reader',
    finding:
      'New readers told us that a friend’s recommendation mattered most. They rarely picked a book on the strength of an advert alone.',
    response: 'Pair a one-minute reader story with a free chapter and a link to the nearest library.',
    takeaway: 'Test two stories with first-year readers.',
    measures: [
      ['Visits', '640', '980'],
      ['Sample downloads', '120', '340'],
      ['New readers', '38', '92'],
    ],
    metric: 'New readers by quarter',
    unit: 'new readers in the last quarter',
    values: [38, 51, 73, 92],
    steps: ['Interview readers', 'Record stories', 'Share chapters', 'Check signups'],
    ask: 'Which story would you share?',
    contact: 'readers@example.com',
  },
  {
    byline: 'Campus IT   /   Infrastructure program',
    context: 'Access between lectures',
    finding:
      'Students reported dropped connections as they walked between the lecture hall and the library. The problem peaked just before noon.',
    response:
      'Extend coverage to the courtyard, keep class resources available offline and measure handovers at peak times.',
    takeaway: 'Monitor each building before expanding.',
    measures: [
      ['Coverage', '78%', '97%'],
      ['Interruptions per day', '24', '5'],
      ['Help requests', '17', '4'],
    ],
    metric: 'Buildings connected',
    unit: 'buildings now on the network',
    values: [4, 8, 12, 18],
    steps: ['Map coverage', 'Add access points', 'Test roaming', 'Review uptime'],
    ask: 'Which building should go next?',
    contact: 'campus.it@example.com',
  },
  {
    byline: 'Student Council  /  Facilities committee',
    context: 'A room between classes',
    finding:
      'The lounge is busiest just after midday. Students have a place to sit, but there are few sockets, little shade and nowhere to work quietly.',
    response:
      'Create a shaded rest area by the windows and a row of individual desks beside the power outlets.',
    takeaway: 'Agree the budget before ordering furniture.',
    measures: [
      ['Seats', '26', '44'],
      ['Charging points', '4', '16'],
      ['Quiet desks', '0', '8'],
    ],
    metric: 'Daily lounge visits',
    unit: 'visits on a typical weekday',
    values: [51, 74, 112, 138],
    steps: ['Survey students', 'Plan the room', 'Install desks', 'Count visits'],
    ask: 'Can we open before the autumn term?',
    contact: 'facilities@example.com',
  },
  {
    byline: 'Community programs  /  2026',
    context: 'Reaching nearby schools',
    finding:
      'A regular visit from the same mentor helped students build on the previous workshop. Schools asked us to keep the small-group format.',
    response:
      'We paired each school with two mentors and made time for teachers to suggest the next topic.',
    takeaway: 'Offer another term of small-group visits.',
    measures: [
      ['Partner schools', '8', '14'],
      ['Mentors', '18', '28'],
      ['Workshops', '42', '68'],
    ],
    metric: 'Students reached',
    unit: 'learners attended a workshop',
    values: [112, 218, 349, 465],
    steps: ['Meet teachers', 'Pair mentors', 'Start workshops', 'Share outcomes'],
    ask: 'Join the next round of visits.',
    contact: 'outreach@example.com',
  },
  {
    byline: 'Student insights  /  2026',
    context: 'Attendance patterns',
    finding:
      'Attendance rose when the same class ran twice in a week. Students with long commutes were more likely to choose the later session.',
    response:
      'Keep both time slots and compare repeat visits across departments before adding another session.',
    takeaway: 'Report attendance alongside repeat visits.',
    measures: [
      ['Unique attendees', '84', '156'],
      ['Repeat visits', '36%', '59%'],
      ['Weekly sessions', '4', '8'],
    ],
    metric: 'Attendance by quarter',
    unit: 'individual students attended',
    values: [84, 103, 137, 156],
    steps: ['Clean records', 'Compare groups', 'Test timings', 'Report trends'],
    ask: 'What would explain the remaining gap?',
    contact: 'insights@example.com',
  },
]
