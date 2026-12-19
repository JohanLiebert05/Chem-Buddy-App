import '../models/inorganic_study.dart';

part 'inorganic_curriculum_part1.dart';
part 'inorganic_curriculum_part2.dart';

const inorganicChapters = <String>[
  'Atomic Structure & Periodicity',
  'Chemical Bonding & VSEPR',
  'Acids, Bases & Non-Aqueous Solvents',
  'Redox, Latimer & Frost Diagrams',
  'Solid State & Symmetry Basics',
  'Coordination Chemistry Foundations',
  'Crystal Field & Ligand Field Theory',
  'Electronic Spectra & Magnetism',
  'Inorganic Reaction Mechanisms',
  'Organometallics & Catalysis',
  'Clusters, Main-Group & Bioinorganic',
  'Inorganic Spectroscopy & MSc Reasoning',
];

const inorganicReading = <(String, String)>[
  ('Miessler, Fischer & Tarr — Inorganic Chemistry', 'https://openstax.org/details/books/chemistry-2e'),
  ('NPTEL Coordination & Organometallic Chemistry', 'https://nptel.ac.in/courses/104105041'),
  ('NPTEL Symmetry & Group Theory', 'https://nptel.ac.in/courses/104106075'),
  ('ChemLibreTexts Inorganic Chemistry', 'https://chem.libretexts.org/Bookshelves/Inorganic_Chemistry'),
];

InorganicQuestion _iq(
  String prompt,
  String correct,
  String wrong1,
  String wrong2,
  String why,
) => InorganicQuestion(prompt, [correct, wrong1, wrong2], 0, why);

InorganicQuestion _imix(InorganicQuestion q, String salt) {
  var seed = salt.codeUnits.fold(11, (s, v) => (s * 31 + v) % 65521);
  final order = [0, 1, 2];
  for (var i = 2; i > 0; i--) {
    seed = (seed * 25173 + 13849) % 65521;
    final j = seed % (i + 1);
    final tmp = order[i];
    order[i] = order[j];
    order[j] = tmp;
  }
  return InorganicQuestion(
    q.prompt,
    order.map((i) => q.options[i]).toList(),
    order.indexOf(q.answer),
    q.explanation,
  );
}

InorganicLesson _il(
  int chapter,
  String title,
  String hook,
  String simple,
  String reasoning,
  String advanced,
  String example,
  String formula,
  String diagram,
  String examTip,
  List<InorganicQuestion> questions,
) => InorganicLesson(
  number: 0,
  chapter: inorganicChapters[chapter - 1],
  title: title,
  hook: hook,
  simple: simple,
  reasoning: reasoning,
  advanced: advanced,
  example: example,
  formula: formula,
  diagram: diagram,
  examTip: examTip,
  questions: [
    for (var i = 0; i < questions.length; i++) _imix(questions[i], '$title:$i'),
  ],
);

/// Full 60-level Basics-to-MSc Inorganic Chemistry curriculum (offline).
final List<InorganicLesson> inorganicLessons = List<InorganicLesson>.unmodifiable(
  [..._inorganicPart1, ..._inorganicPart2].indexed.map((e) {
    final s = e.$2;
    return InorganicLesson(
      number: e.$1 + 1,
      chapter: s.chapter,
      title: s.title,
      hook: s.hook,
      simple: s.simple,
      reasoning: s.reasoning,
      advanced: s.advanced,
      example: s.example,
      formula: s.formula,
      diagram: s.diagram,
      questions: s.questions,
      examTip: s.examTip,
    );
  }),
);
