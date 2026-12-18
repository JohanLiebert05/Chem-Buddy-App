import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class VirtualLabsPanel extends StatelessWidget {
  const VirtualLabsPanel({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
    children: [
      Text('Virtual labs', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 8),
      const Text(
        'Run a simulated procedure, record what you observe, and use the evidence to answer a question.',
      ),
      const SizedBox(height: 12),
      for (final lab in _Lab.values)
        Card(
          child: ListTile(
            leading: Icon(lab.icon),
            title: Text(lab.title),
            subtitle: Text(lab.summary),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => _LabScreen(lab: lab)),
            ),
          ),
        ),
      const SizedBox(height: 12),
      TextButton.icon(
        icon: const Icon(Icons.open_in_new),
        label: const Text('Explore ChemCollective Virtual Labs'),
        onPressed: () async {
          final opened = await launchUrl(
            Uri.https('chemcollective.org', '/vlabs'),
            mode: LaunchMode.externalApplication,
          );
          if (!opened && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Could not open ChemCollective.')),
            );
          }
        },
      ),
    ],
  );
}

enum _Lab {
  dilution(
    'Make a glucose solution',
    'Prepare a target concentration from a stock solution.',
    Icons.water_drop_outlined,
  ),
  density(
    'Identify an unknown metal',
    'Measure mass and displaced volume to find the density.',
    Icons.scale_outlined,
  ),
  titration(
    'Find the acid concentration',
    'Use a virtual burette to locate the endpoint.',
    Icons.science_outlined,
  );

  const _Lab(this.title, this.summary, this.icon);
  final String title, summary;
  final IconData icon;
}

class _LabScreen extends StatefulWidget {
  const _LabScreen({required this.lab});
  final _Lab lab;

  @override
  State<_LabScreen> createState() => _LabScreenState();
}

class _LabScreenState extends State<_LabScreen> {
  static const _dilutionTrials = [
    (targetC: 0.050, stockC: 0.50, targetV: 100, answerMl: 10),
    (targetC: 0.100, stockC: 0.50, targetV: 100, answerMl: 20),
    (targetC: 0.150, stockC: 0.50, targetV: 100, answerMl: 30),
  ];

  static const _densityTrials = [
    (
      massG: '27.0',
      beforeMl: '40.0',
      afterMl: '50.0',
      displacedMl: '10.0',
      metal: 'Aluminium',
      density: '2.70',
    ),
    (
      massG: '78.7',
      beforeMl: '40.0',
      afterMl: '50.0',
      displacedMl: '10.0',
      metal: 'Iron',
      density: '7.87',
    ),
    (
      massG: '44.8',
      beforeMl: '40.0',
      afterMl: '45.0',
      displacedMl: '5.0',
      metal: 'Copper',
      density: '8.96',
    ),
  ];

  static const _titrationTrials = [
    (
      acidMl: '25.0',
      naohM: '0.100',
      endpointMl: 20,
      answer: '0.080',
      options: ['0.050', '0.080', '0.125'],
    ),
    (
      acidMl: '25.0',
      naohM: '0.100',
      endpointMl: 15,
      answer: '0.060',
      options: ['0.040', '0.060', '0.120'],
    ),
    (
      acidMl: '20.0',
      naohM: '0.100',
      endpointMl: 25,
      answer: '0.125',
      options: ['0.080', '0.100', '0.125'],
    ),
  ];

  int _trial = 0;
  double _stockMl = 0;
  double? _concentration;
  bool _measuredMass = false;
  bool _measuredVolume = false;
  String? _metal;
  int _baseMl = 0;
  String? _feedback;

  void _reset({bool nextSample = false}) => setState(() {
    if (nextSample) _trial++;
    _stockMl = 0;
    _concentration = null;
    _measuredMass = false;
    _measuredVolume = false;
    _metal = null;
    _baseMl = 0;
    _feedback = null;
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.lab.title),
      actions: [
        IconButton(
          tooltip: 'Reset lab',
          icon: const Icon(Icons.restart_alt),
          onPressed: _reset,
        ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Simulation', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 12),
          ...switch (widget.lab) {
            _Lab.dilution => _dilution(),
            _Lab.density => _density(),
            _Lab.titration => _titration(),
          },
          if (_feedback case final feedback?)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Semantics(liveRegion: true, child: Text(feedback)),
              ),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _reset(nextSample: true),
              icon: const Icon(Icons.shuffle),
              label: const Text('Try another sample'),
            ),
          ),
        ],
      ),
    ),
  );

  List<Widget> _dilution() {
    final trial = _dilutionTrials[_trial % _dilutionTrials.length];
    final selectedMl = _stockMl.round();
    return [
      Text(
        'Prepare ${trial.targetV} mL of ${trial.targetC.toStringAsFixed(3)} mol/L glucose '
        'from a ${trial.stockC.toStringAsFixed(2)} mol/L stock. Predict how much stock you need, then try it.',
      ),
      const SizedBox(height: 12),
      Text('Stock solution · $selectedMl mL'),
      Slider(
        value: _stockMl,
        max: trial.targetV.toDouble(),
        divisions: trial.targetV,
        label: '$selectedMl mL',
        semanticFormatterCallback: (value) =>
            '${value.round()} millilitres of stock',
        onChanged: (value) => setState(() {
          _stockMl = value;
          _concentration = null;
          _feedback = null;
        }),
      ),
      FilledButton(
        onPressed: () => setState(() {
          _concentration = trial.stockC * selectedMl / trial.targetV;
          _feedback = selectedMl == trial.answerMl
              ? 'Target reached. The moles of glucose stay constant during dilution. '
                    'C₁V₁ = C₂V₂ gives ${trial.targetC.toStringAsFixed(3)} × ${trial.targetV} ÷ '
                    '${trial.stockC.toStringAsFixed(2)} = ${trial.answerMl} mL of stock.'
              : 'Target is ${trial.targetC.toStringAsFixed(3)} mol/L. '
                    '${selectedMl < trial.answerMl ? 'Use more stock.' : 'Use less stock.'} '
                    'The final volume stays at ${trial.targetV} mL.';
        }),
        child: Text('Top up to ${trial.targetV} mL and mix'),
      ),
      if (_concentration case final concentration?)
        Text(
          'Measured concentration · ${concentration.toStringAsFixed(3)} mol/L',
        ),
    ];
  }

  List<Widget> _density() {
    final trial = _densityTrials[_trial % _densityTrials.length];
    return [
      const Text(
        'A metal sample has lost its label. Use the balance and the measuring cylinder, then match your calculated density to the reference values.',
      ),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: _measuredMass
            ? null
            : () => setState(() => _measuredMass = true),
        child: const Text('Measure mass on the balance'),
      ),
      if (_measuredMass) Text('Balance reading · ${trial.massG} g'),
      OutlinedButton(
        onPressed: _measuredVolume
            ? null
            : () => setState(() => _measuredVolume = true),
        child: const Text('Lower the sample into the cylinder'),
      ),
      if (_measuredVolume)
        Text('Water level · ${trial.beforeMl} mL before, ${trial.afterMl} mL after'),
      if (_measuredMass && _measuredVolume) ...[
        const SizedBox(height: 12),
        const Text('Which metal matches your calculated density?'),
        for (final (metal, density) in [
          ('Aluminium', '2.70'),
          ('Iron', '7.87'),
          ('Copper', '8.96'),
        ])
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: ChoiceChip(
              label: Text('$metal · $density g/cm³'),
              selected: _metal == metal,
              onSelected: (_) => setState(() {
                _metal = metal;
                _feedback = metal == trial.metal
                    ? 'Correct. The sample displaced ${trial.displacedMl} mL, so its density is '
                          '${trial.massG} ÷ ${trial.displacedMl} = ${trial.density} g/cm³, '
                          'which matches ${trial.metal.toLowerCase()}.'
                    : 'Try again. Subtract the starting water level from the final '
                          'level to get the sample volume, then divide mass by volume.';
              }),
            ),
          ),
      ],
    ];
  }

  List<Widget> _titration() {
    final trial = _titrationTrials[_trial % _titrationTrials.length];
    final endpoint = _baseMl == trial.endpointMl;
    final indicator = _baseMl < trial.endpointMl
        ? 'Yellow'
        : (endpoint ? 'Green' : 'Blue');
    return [
      Text(
        'Titrate ${trial.acidMl} mL of hydrochloric acid with ${trial.naohM} mol/L sodium hydroxide. '
        'Stop when the simulated indicator first turns green.',
      ),
      const SizedBox(height: 12),
      Text('NaOH added · ${_baseMl.toStringAsFixed(1)} mL'),
      Text('Indicator · $indicator'),
      Wrap(
        spacing: 8,
        children: [
          for (final amount in [1, 5])
            OutlinedButton(
              onPressed: _baseMl + amount > 35
                  ? null
                  : () => setState(() {
                      _baseMl += amount;
                      _feedback = _baseMl > trial.endpointMl
                          ? 'You passed the endpoint. Reset and add smaller amounts as you approach it.'
                          : null;
                    }),
              child: Text('Add $amount mL'),
            ),
        ],
      ),
      if (endpoint) ...[
        const SizedBox(height: 12),
        const Text(
          'You reached the endpoint. What was the concentration of the acid?',
        ),
        for (final answer in trial.options)
          OutlinedButton(
            onPressed: () => setState(() {
              _feedback = answer == trial.answer
                  ? 'Correct. HCl and NaOH react in a 1:1 ratio. '
                        'The acid concentration is ${trial.naohM} × ${trial.endpointMl}.0 ÷ '
                        '${trial.acidMl} = ${trial.answer} mol/L.'
                  : 'Try again. Calculate the moles of NaOH added, then divide by '
                        'the original acid volume in litres.';
            }),
            child: Text('$answer mol/L'),
          ),
      ],
    ];
  }
}
