typedef Json = Map<String, Object?>;

List<T> listOf<T>(Object? json, T Function(Json json) parse) => [
  for (final item in json! as List<Object?>) parse(item! as Json),
];
