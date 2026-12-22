enum ItemKind {
  passFail('pass_fail', 'Pass or fail'),
  number('number', 'Number'),
  text('text', 'Text');

  const ItemKind(this.code, this.label);

  final String code;
  final String label;
}
