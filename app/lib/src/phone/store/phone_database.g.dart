// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'phone_database.dart';

// ignore_for_file: type=lint
class $SavedProfilesTable extends SavedProfiles
    with TableInfo<$SavedProfilesTable, SavedProfile> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SavedProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _displayNameMeta = const VerificationMeta(
    'displayName',
  );
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
    'display_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<Role, String> role =
      GeneratedColumn<String>(
        'role',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Role>($SavedProfilesTable.$converterrole);
  @override
  List<GeneratedColumn> get $columns => [id, displayName, role];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'saved_profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<SavedProfile> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(
        _displayNameMeta,
        displayName.isAcceptableOrUnknown(
          data['display_name']!,
          _displayNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_displayNameMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SavedProfile map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SavedProfile(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      displayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_name'],
      )!,
      role: $SavedProfilesTable.$converterrole.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}role'],
        )!,
      ),
    );
  }

  @override
  $SavedProfilesTable createAlias(String alias) {
    return $SavedProfilesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<Role, String, String> $converterrole =
      const EnumNameConverter<Role>(Role.values);
}

class SavedProfile extends DataClass implements Insertable<SavedProfile> {
  final String id;
  final String displayName;
  final Role role;
  const SavedProfile({
    required this.id,
    required this.displayName,
    required this.role,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['display_name'] = Variable<String>(displayName);
    {
      map['role'] = Variable<String>(
        $SavedProfilesTable.$converterrole.toSql(role),
      );
    }
    return map;
  }

  SavedProfilesCompanion toCompanion(bool nullToAbsent) {
    return SavedProfilesCompanion(
      id: Value(id),
      displayName: Value(displayName),
      role: Value(role),
    );
  }

  factory SavedProfile.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SavedProfile(
      id: serializer.fromJson<String>(json['id']),
      displayName: serializer.fromJson<String>(json['displayName']),
      role: $SavedProfilesTable.$converterrole.fromJson(
        serializer.fromJson<String>(json['role']),
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'displayName': serializer.toJson<String>(displayName),
      'role': serializer.toJson<String>(
        $SavedProfilesTable.$converterrole.toJson(role),
      ),
    };
  }

  SavedProfile copyWith({String? id, String? displayName, Role? role}) =>
      SavedProfile(
        id: id ?? this.id,
        displayName: displayName ?? this.displayName,
        role: role ?? this.role,
      );
  SavedProfile copyWithCompanion(SavedProfilesCompanion data) {
    return SavedProfile(
      id: data.id.present ? data.id.value : this.id,
      displayName: data.displayName.present
          ? data.displayName.value
          : this.displayName,
      role: data.role.present ? data.role.value : this.role,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SavedProfile(')
          ..write('id: $id, ')
          ..write('displayName: $displayName, ')
          ..write('role: $role')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, displayName, role);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SavedProfile &&
          other.id == this.id &&
          other.displayName == this.displayName &&
          other.role == this.role);
}

class SavedProfilesCompanion extends UpdateCompanion<SavedProfile> {
  final Value<String> id;
  final Value<String> displayName;
  final Value<Role> role;
  final Value<int> rowid;
  const SavedProfilesCompanion({
    this.id = const Value.absent(),
    this.displayName = const Value.absent(),
    this.role = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SavedProfilesCompanion.insert({
    required String id,
    required String displayName,
    required Role role,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       displayName = Value(displayName),
       role = Value(role);
  static Insertable<SavedProfile> custom({
    Expression<String>? id,
    Expression<String>? displayName,
    Expression<String>? role,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (displayName != null) 'display_name': displayName,
      if (role != null) 'role': role,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SavedProfilesCompanion copyWith({
    Value<String>? id,
    Value<String>? displayName,
    Value<Role>? role,
    Value<int>? rowid,
  }) {
    return SavedProfilesCompanion(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(
        $SavedProfilesTable.$converterrole.toSql(role.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SavedProfilesCompanion(')
          ..write('id: $id, ')
          ..write('displayName: $displayName, ')
          ..write('role: $role, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SitesTable extends Sites with TableInfo<$SitesTable, Site> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SitesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _addressMeta = const VerificationMeta(
    'address',
  );
  @override
  late final GeneratedColumn<String> address = GeneratedColumn<String>(
    'address',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, address];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sites';
  @override
  VerificationContext validateIntegrity(
    Insertable<Site> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('address')) {
      context.handle(
        _addressMeta,
        address.isAcceptableOrUnknown(data['address']!, _addressMeta),
      );
    } else if (isInserting) {
      context.missing(_addressMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Site map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Site(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      address: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}address'],
      )!,
    );
  }

  @override
  $SitesTable createAlias(String alias) {
    return $SitesTable(attachedDatabase, alias);
  }
}

class Site extends DataClass implements Insertable<Site> {
  final String id;
  final String name;
  final String address;
  const Site({required this.id, required this.name, required this.address});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['address'] = Variable<String>(address);
    return map;
  }

  SitesCompanion toCompanion(bool nullToAbsent) {
    return SitesCompanion(
      id: Value(id),
      name: Value(name),
      address: Value(address),
    );
  }

  factory Site.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Site(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      address: serializer.fromJson<String>(json['address']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'address': serializer.toJson<String>(address),
    };
  }

  Site copyWith({String? id, String? name, String? address}) => Site(
    id: id ?? this.id,
    name: name ?? this.name,
    address: address ?? this.address,
  );
  Site copyWithCompanion(SitesCompanion data) {
    return Site(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      address: data.address.present ? data.address.value : this.address,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Site(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('address: $address')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, address);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Site &&
          other.id == this.id &&
          other.name == this.name &&
          other.address == this.address);
}

class SitesCompanion extends UpdateCompanion<Site> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> address;
  final Value<int> rowid;
  const SitesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.address = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SitesCompanion.insert({
    required String id,
    required String name,
    required String address,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       address = Value(address);
  static Insertable<Site> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? address,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (address != null) 'address': address,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SitesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? address,
    Value<int>? rowid,
  }) {
    return SitesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      address: address ?? this.address,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (address.present) {
      map['address'] = Variable<String>(address.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SitesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('address: $address, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EquipmentTableTable extends EquipmentTable
    with TableInfo<$EquipmentTableTable, Equipment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EquipmentTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _siteIdMeta = const VerificationMeta('siteId');
  @override
  late final GeneratedColumn<String> siteId = GeneratedColumn<String>(
    'site_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES sites (id)',
    ),
  );
  static const VerificationMeta _checklistIdMeta = const VerificationMeta(
    'checklistId',
  );
  @override
  late final GeneratedColumn<String> checklistId = GeneratedColumn<String>(
    'checklist_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _availableMeta = const VerificationMeta(
    'available',
  );
  @override
  late final GeneratedColumn<bool> available = GeneratedColumn<bool>(
    'available',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("available" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    code,
    name,
    siteId,
    checklistId,
    available,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'equipment';
  @override
  VerificationContext validateIntegrity(
    Insertable<Equipment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('site_id')) {
      context.handle(
        _siteIdMeta,
        siteId.isAcceptableOrUnknown(data['site_id']!, _siteIdMeta),
      );
    } else if (isInserting) {
      context.missing(_siteIdMeta);
    }
    if (data.containsKey('checklist_id')) {
      context.handle(
        _checklistIdMeta,
        checklistId.isAcceptableOrUnknown(
          data['checklist_id']!,
          _checklistIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_checklistIdMeta);
    }
    if (data.containsKey('available')) {
      context.handle(
        _availableMeta,
        available.isAcceptableOrUnknown(data['available']!, _availableMeta),
      );
    } else if (isInserting) {
      context.missing(_availableMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Equipment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Equipment(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      siteId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}site_id'],
      )!,
      checklistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}checklist_id'],
      )!,
      available: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}available'],
      )!,
    );
  }

  @override
  $EquipmentTableTable createAlias(String alias) {
    return $EquipmentTableTable(attachedDatabase, alias);
  }
}

class Equipment extends DataClass implements Insertable<Equipment> {
  final String id;
  final String code;
  final String name;
  final String siteId;
  final String checklistId;
  final bool available;
  const Equipment({
    required this.id,
    required this.code,
    required this.name,
    required this.siteId,
    required this.checklistId,
    required this.available,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['code'] = Variable<String>(code);
    map['name'] = Variable<String>(name);
    map['site_id'] = Variable<String>(siteId);
    map['checklist_id'] = Variable<String>(checklistId);
    map['available'] = Variable<bool>(available);
    return map;
  }

  EquipmentTableCompanion toCompanion(bool nullToAbsent) {
    return EquipmentTableCompanion(
      id: Value(id),
      code: Value(code),
      name: Value(name),
      siteId: Value(siteId),
      checklistId: Value(checklistId),
      available: Value(available),
    );
  }

  factory Equipment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Equipment(
      id: serializer.fromJson<String>(json['id']),
      code: serializer.fromJson<String>(json['code']),
      name: serializer.fromJson<String>(json['name']),
      siteId: serializer.fromJson<String>(json['siteId']),
      checklistId: serializer.fromJson<String>(json['checklistId']),
      available: serializer.fromJson<bool>(json['available']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'code': serializer.toJson<String>(code),
      'name': serializer.toJson<String>(name),
      'siteId': serializer.toJson<String>(siteId),
      'checklistId': serializer.toJson<String>(checklistId),
      'available': serializer.toJson<bool>(available),
    };
  }

  Equipment copyWith({
    String? id,
    String? code,
    String? name,
    String? siteId,
    String? checklistId,
    bool? available,
  }) => Equipment(
    id: id ?? this.id,
    code: code ?? this.code,
    name: name ?? this.name,
    siteId: siteId ?? this.siteId,
    checklistId: checklistId ?? this.checklistId,
    available: available ?? this.available,
  );
  Equipment copyWithCompanion(EquipmentTableCompanion data) {
    return Equipment(
      id: data.id.present ? data.id.value : this.id,
      code: data.code.present ? data.code.value : this.code,
      name: data.name.present ? data.name.value : this.name,
      siteId: data.siteId.present ? data.siteId.value : this.siteId,
      checklistId: data.checklistId.present
          ? data.checklistId.value
          : this.checklistId,
      available: data.available.present ? data.available.value : this.available,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Equipment(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('siteId: $siteId, ')
          ..write('checklistId: $checklistId, ')
          ..write('available: $available')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, code, name, siteId, checklistId, available);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Equipment &&
          other.id == this.id &&
          other.code == this.code &&
          other.name == this.name &&
          other.siteId == this.siteId &&
          other.checklistId == this.checklistId &&
          other.available == this.available);
}

class EquipmentTableCompanion extends UpdateCompanion<Equipment> {
  final Value<String> id;
  final Value<String> code;
  final Value<String> name;
  final Value<String> siteId;
  final Value<String> checklistId;
  final Value<bool> available;
  final Value<int> rowid;
  const EquipmentTableCompanion({
    this.id = const Value.absent(),
    this.code = const Value.absent(),
    this.name = const Value.absent(),
    this.siteId = const Value.absent(),
    this.checklistId = const Value.absent(),
    this.available = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EquipmentTableCompanion.insert({
    required String id,
    required String code,
    required String name,
    required String siteId,
    required String checklistId,
    required bool available,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       code = Value(code),
       name = Value(name),
       siteId = Value(siteId),
       checklistId = Value(checklistId),
       available = Value(available);
  static Insertable<Equipment> custom({
    Expression<String>? id,
    Expression<String>? code,
    Expression<String>? name,
    Expression<String>? siteId,
    Expression<String>? checklistId,
    Expression<bool>? available,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (code != null) 'code': code,
      if (name != null) 'name': name,
      if (siteId != null) 'site_id': siteId,
      if (checklistId != null) 'checklist_id': checklistId,
      if (available != null) 'available': available,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EquipmentTableCompanion copyWith({
    Value<String>? id,
    Value<String>? code,
    Value<String>? name,
    Value<String>? siteId,
    Value<String>? checklistId,
    Value<bool>? available,
    Value<int>? rowid,
  }) {
    return EquipmentTableCompanion(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      siteId: siteId ?? this.siteId,
      checklistId: checklistId ?? this.checklistId,
      available: available ?? this.available,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (siteId.present) {
      map['site_id'] = Variable<String>(siteId.value);
    }
    if (checklistId.present) {
      map['checklist_id'] = Variable<String>(checklistId.value);
    }
    if (available.present) {
      map['available'] = Variable<bool>(available.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EquipmentTableCompanion(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('siteId: $siteId, ')
          ..write('checklistId: $checklistId, ')
          ..write('available: $available, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ChecklistVersionsTable extends ChecklistVersions
    with TableInfo<$ChecklistVersionsTable, ChecklistVersion> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChecklistVersionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _checklistIdMeta = const VerificationMeta(
    'checklistId',
  );
  @override
  late final GeneratedColumn<String> checklistId = GeneratedColumn<String>(
    'checklist_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _numberMeta = const VerificationMeta('number');
  @override
  late final GeneratedColumn<int> number = GeneratedColumn<int>(
    'number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currentMeta = const VerificationMeta(
    'current',
  );
  @override
  late final GeneratedColumn<bool> current = GeneratedColumn<bool>(
    'current',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("current" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    checklistId,
    name,
    number,
    current,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'checklist_versions';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChecklistVersion> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('checklist_id')) {
      context.handle(
        _checklistIdMeta,
        checklistId.isAcceptableOrUnknown(
          data['checklist_id']!,
          _checklistIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_checklistIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('number')) {
      context.handle(
        _numberMeta,
        number.isAcceptableOrUnknown(data['number']!, _numberMeta),
      );
    } else if (isInserting) {
      context.missing(_numberMeta);
    }
    if (data.containsKey('current')) {
      context.handle(
        _currentMeta,
        current.isAcceptableOrUnknown(data['current']!, _currentMeta),
      );
    } else if (isInserting) {
      context.missing(_currentMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ChecklistVersion map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChecklistVersion(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      checklistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}checklist_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      number: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}number'],
      )!,
      current: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}current'],
      )!,
    );
  }

  @override
  $ChecklistVersionsTable createAlias(String alias) {
    return $ChecklistVersionsTable(attachedDatabase, alias);
  }
}

class ChecklistVersion extends DataClass
    implements Insertable<ChecklistVersion> {
  final String id;
  final String checklistId;
  final String name;
  final int number;
  final bool current;
  const ChecklistVersion({
    required this.id,
    required this.checklistId,
    required this.name,
    required this.number,
    required this.current,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['checklist_id'] = Variable<String>(checklistId);
    map['name'] = Variable<String>(name);
    map['number'] = Variable<int>(number);
    map['current'] = Variable<bool>(current);
    return map;
  }

  ChecklistVersionsCompanion toCompanion(bool nullToAbsent) {
    return ChecklistVersionsCompanion(
      id: Value(id),
      checklistId: Value(checklistId),
      name: Value(name),
      number: Value(number),
      current: Value(current),
    );
  }

  factory ChecklistVersion.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChecklistVersion(
      id: serializer.fromJson<String>(json['id']),
      checklistId: serializer.fromJson<String>(json['checklistId']),
      name: serializer.fromJson<String>(json['name']),
      number: serializer.fromJson<int>(json['number']),
      current: serializer.fromJson<bool>(json['current']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'checklistId': serializer.toJson<String>(checklistId),
      'name': serializer.toJson<String>(name),
      'number': serializer.toJson<int>(number),
      'current': serializer.toJson<bool>(current),
    };
  }

  ChecklistVersion copyWith({
    String? id,
    String? checklistId,
    String? name,
    int? number,
    bool? current,
  }) => ChecklistVersion(
    id: id ?? this.id,
    checklistId: checklistId ?? this.checklistId,
    name: name ?? this.name,
    number: number ?? this.number,
    current: current ?? this.current,
  );
  ChecklistVersion copyWithCompanion(ChecklistVersionsCompanion data) {
    return ChecklistVersion(
      id: data.id.present ? data.id.value : this.id,
      checklistId: data.checklistId.present
          ? data.checklistId.value
          : this.checklistId,
      name: data.name.present ? data.name.value : this.name,
      number: data.number.present ? data.number.value : this.number,
      current: data.current.present ? data.current.value : this.current,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChecklistVersion(')
          ..write('id: $id, ')
          ..write('checklistId: $checklistId, ')
          ..write('name: $name, ')
          ..write('number: $number, ')
          ..write('current: $current')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, checklistId, name, number, current);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChecklistVersion &&
          other.id == this.id &&
          other.checklistId == this.checklistId &&
          other.name == this.name &&
          other.number == this.number &&
          other.current == this.current);
}

class ChecklistVersionsCompanion extends UpdateCompanion<ChecklistVersion> {
  final Value<String> id;
  final Value<String> checklistId;
  final Value<String> name;
  final Value<int> number;
  final Value<bool> current;
  final Value<int> rowid;
  const ChecklistVersionsCompanion({
    this.id = const Value.absent(),
    this.checklistId = const Value.absent(),
    this.name = const Value.absent(),
    this.number = const Value.absent(),
    this.current = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChecklistVersionsCompanion.insert({
    required String id,
    required String checklistId,
    required String name,
    required int number,
    required bool current,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       checklistId = Value(checklistId),
       name = Value(name),
       number = Value(number),
       current = Value(current);
  static Insertable<ChecklistVersion> custom({
    Expression<String>? id,
    Expression<String>? checklistId,
    Expression<String>? name,
    Expression<int>? number,
    Expression<bool>? current,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (checklistId != null) 'checklist_id': checklistId,
      if (name != null) 'name': name,
      if (number != null) 'number': number,
      if (current != null) 'current': current,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChecklistVersionsCompanion copyWith({
    Value<String>? id,
    Value<String>? checklistId,
    Value<String>? name,
    Value<int>? number,
    Value<bool>? current,
    Value<int>? rowid,
  }) {
    return ChecklistVersionsCompanion(
      id: id ?? this.id,
      checklistId: checklistId ?? this.checklistId,
      name: name ?? this.name,
      number: number ?? this.number,
      current: current ?? this.current,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (checklistId.present) {
      map['checklist_id'] = Variable<String>(checklistId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (number.present) {
      map['number'] = Variable<int>(number.value);
    }
    if (current.present) {
      map['current'] = Variable<bool>(current.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChecklistVersionsCompanion(')
          ..write('id: $id, ')
          ..write('checklistId: $checklistId, ')
          ..write('name: $name, ')
          ..write('number: $number, ')
          ..write('current: $current, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ChecklistItemsTable extends ChecklistItems
    with TableInfo<$ChecklistItemsTable, ChecklistItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChecklistItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionIdMeta = const VerificationMeta(
    'versionId',
  );
  @override
  late final GeneratedColumn<String> versionId = GeneratedColumn<String>(
    'version_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES checklist_versions (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _promptMeta = const VerificationMeta('prompt');
  @override
  late final GeneratedColumn<String> prompt = GeneratedColumn<String>(
    'prompt',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ItemKind, String> kind =
      GeneratedColumn<String>(
        'kind',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ItemKind>($ChecklistItemsTable.$converterkind);
  static const VerificationMeta _requiredMeta = const VerificationMeta(
    'required',
  );
  @override
  late final GeneratedColumn<bool> required = GeneratedColumn<bool>(
    'required',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("required" IN (0, 1))',
    ),
  );
  static const VerificationMeta _minimumMeta = const VerificationMeta(
    'minimum',
  );
  @override
  late final GeneratedColumn<double> minimum = GeneratedColumn<double>(
    'minimum',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _maximumMeta = const VerificationMeta(
    'maximum',
  );
  @override
  late final GeneratedColumn<double> maximum = GeneratedColumn<double>(
    'maximum',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _photoOnFailureMeta = const VerificationMeta(
    'photoOnFailure',
  );
  @override
  late final GeneratedColumn<bool> photoOnFailure = GeneratedColumn<bool>(
    'photo_on_failure',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("photo_on_failure" IN (0, 1))',
    ),
  );
  static const VerificationMeta _criticalMeta = const VerificationMeta(
    'critical',
  );
  @override
  late final GeneratedColumn<bool> critical = GeneratedColumn<bool>(
    'critical',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("critical" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    versionId,
    position,
    prompt,
    kind,
    required,
    minimum,
    maximum,
    unit,
    photoOnFailure,
    critical,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'checklist_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChecklistItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('version_id')) {
      context.handle(
        _versionIdMeta,
        versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_versionIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('prompt')) {
      context.handle(
        _promptMeta,
        prompt.isAcceptableOrUnknown(data['prompt']!, _promptMeta),
      );
    } else if (isInserting) {
      context.missing(_promptMeta);
    }
    if (data.containsKey('required')) {
      context.handle(
        _requiredMeta,
        required.isAcceptableOrUnknown(data['required']!, _requiredMeta),
      );
    } else if (isInserting) {
      context.missing(_requiredMeta);
    }
    if (data.containsKey('minimum')) {
      context.handle(
        _minimumMeta,
        minimum.isAcceptableOrUnknown(data['minimum']!, _minimumMeta),
      );
    }
    if (data.containsKey('maximum')) {
      context.handle(
        _maximumMeta,
        maximum.isAcceptableOrUnknown(data['maximum']!, _maximumMeta),
      );
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    }
    if (data.containsKey('photo_on_failure')) {
      context.handle(
        _photoOnFailureMeta,
        photoOnFailure.isAcceptableOrUnknown(
          data['photo_on_failure']!,
          _photoOnFailureMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_photoOnFailureMeta);
    }
    if (data.containsKey('critical')) {
      context.handle(
        _criticalMeta,
        critical.isAcceptableOrUnknown(data['critical']!, _criticalMeta),
      );
    } else if (isInserting) {
      context.missing(_criticalMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ChecklistItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChecklistItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      versionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}version_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      prompt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}prompt'],
      )!,
      kind: $ChecklistItemsTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kind'],
        )!,
      ),
      required: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}required'],
      )!,
      minimum: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}minimum'],
      ),
      maximum: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}maximum'],
      ),
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      ),
      photoOnFailure: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}photo_on_failure'],
      )!,
      critical: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}critical'],
      )!,
    );
  }

  @override
  $ChecklistItemsTable createAlias(String alias) {
    return $ChecklistItemsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ItemKind, String, String> $converterkind =
      const EnumNameConverter<ItemKind>(ItemKind.values);
}

class ChecklistItem extends DataClass implements Insertable<ChecklistItem> {
  final String id;
  final String versionId;
  final int position;
  final String prompt;
  final ItemKind kind;
  final bool required;
  final double? minimum;
  final double? maximum;
  final String? unit;
  final bool photoOnFailure;
  final bool critical;
  const ChecklistItem({
    required this.id,
    required this.versionId,
    required this.position,
    required this.prompt,
    required this.kind,
    required this.required,
    this.minimum,
    this.maximum,
    this.unit,
    required this.photoOnFailure,
    required this.critical,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['version_id'] = Variable<String>(versionId);
    map['position'] = Variable<int>(position);
    map['prompt'] = Variable<String>(prompt);
    {
      map['kind'] = Variable<String>(
        $ChecklistItemsTable.$converterkind.toSql(kind),
      );
    }
    map['required'] = Variable<bool>(required);
    if (!nullToAbsent || minimum != null) {
      map['minimum'] = Variable<double>(minimum);
    }
    if (!nullToAbsent || maximum != null) {
      map['maximum'] = Variable<double>(maximum);
    }
    if (!nullToAbsent || unit != null) {
      map['unit'] = Variable<String>(unit);
    }
    map['photo_on_failure'] = Variable<bool>(photoOnFailure);
    map['critical'] = Variable<bool>(critical);
    return map;
  }

  ChecklistItemsCompanion toCompanion(bool nullToAbsent) {
    return ChecklistItemsCompanion(
      id: Value(id),
      versionId: Value(versionId),
      position: Value(position),
      prompt: Value(prompt),
      kind: Value(kind),
      required: Value(required),
      minimum: minimum == null && nullToAbsent
          ? const Value.absent()
          : Value(minimum),
      maximum: maximum == null && nullToAbsent
          ? const Value.absent()
          : Value(maximum),
      unit: unit == null && nullToAbsent ? const Value.absent() : Value(unit),
      photoOnFailure: Value(photoOnFailure),
      critical: Value(critical),
    );
  }

  factory ChecklistItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChecklistItem(
      id: serializer.fromJson<String>(json['id']),
      versionId: serializer.fromJson<String>(json['versionId']),
      position: serializer.fromJson<int>(json['position']),
      prompt: serializer.fromJson<String>(json['prompt']),
      kind: $ChecklistItemsTable.$converterkind.fromJson(
        serializer.fromJson<String>(json['kind']),
      ),
      required: serializer.fromJson<bool>(json['required']),
      minimum: serializer.fromJson<double?>(json['minimum']),
      maximum: serializer.fromJson<double?>(json['maximum']),
      unit: serializer.fromJson<String?>(json['unit']),
      photoOnFailure: serializer.fromJson<bool>(json['photoOnFailure']),
      critical: serializer.fromJson<bool>(json['critical']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'versionId': serializer.toJson<String>(versionId),
      'position': serializer.toJson<int>(position),
      'prompt': serializer.toJson<String>(prompt),
      'kind': serializer.toJson<String>(
        $ChecklistItemsTable.$converterkind.toJson(kind),
      ),
      'required': serializer.toJson<bool>(required),
      'minimum': serializer.toJson<double?>(minimum),
      'maximum': serializer.toJson<double?>(maximum),
      'unit': serializer.toJson<String?>(unit),
      'photoOnFailure': serializer.toJson<bool>(photoOnFailure),
      'critical': serializer.toJson<bool>(critical),
    };
  }

  ChecklistItem copyWith({
    String? id,
    String? versionId,
    int? position,
    String? prompt,
    ItemKind? kind,
    bool? required,
    Value<double?> minimum = const Value.absent(),
    Value<double?> maximum = const Value.absent(),
    Value<String?> unit = const Value.absent(),
    bool? photoOnFailure,
    bool? critical,
  }) => ChecklistItem(
    id: id ?? this.id,
    versionId: versionId ?? this.versionId,
    position: position ?? this.position,
    prompt: prompt ?? this.prompt,
    kind: kind ?? this.kind,
    required: required ?? this.required,
    minimum: minimum.present ? minimum.value : this.minimum,
    maximum: maximum.present ? maximum.value : this.maximum,
    unit: unit.present ? unit.value : this.unit,
    photoOnFailure: photoOnFailure ?? this.photoOnFailure,
    critical: critical ?? this.critical,
  );
  ChecklistItem copyWithCompanion(ChecklistItemsCompanion data) {
    return ChecklistItem(
      id: data.id.present ? data.id.value : this.id,
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      position: data.position.present ? data.position.value : this.position,
      prompt: data.prompt.present ? data.prompt.value : this.prompt,
      kind: data.kind.present ? data.kind.value : this.kind,
      required: data.required.present ? data.required.value : this.required,
      minimum: data.minimum.present ? data.minimum.value : this.minimum,
      maximum: data.maximum.present ? data.maximum.value : this.maximum,
      unit: data.unit.present ? data.unit.value : this.unit,
      photoOnFailure: data.photoOnFailure.present
          ? data.photoOnFailure.value
          : this.photoOnFailure,
      critical: data.critical.present ? data.critical.value : this.critical,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChecklistItem(')
          ..write('id: $id, ')
          ..write('versionId: $versionId, ')
          ..write('position: $position, ')
          ..write('prompt: $prompt, ')
          ..write('kind: $kind, ')
          ..write('required: $required, ')
          ..write('minimum: $minimum, ')
          ..write('maximum: $maximum, ')
          ..write('unit: $unit, ')
          ..write('photoOnFailure: $photoOnFailure, ')
          ..write('critical: $critical')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    versionId,
    position,
    prompt,
    kind,
    required,
    minimum,
    maximum,
    unit,
    photoOnFailure,
    critical,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChecklistItem &&
          other.id == this.id &&
          other.versionId == this.versionId &&
          other.position == this.position &&
          other.prompt == this.prompt &&
          other.kind == this.kind &&
          other.required == this.required &&
          other.minimum == this.minimum &&
          other.maximum == this.maximum &&
          other.unit == this.unit &&
          other.photoOnFailure == this.photoOnFailure &&
          other.critical == this.critical);
}

class ChecklistItemsCompanion extends UpdateCompanion<ChecklistItem> {
  final Value<String> id;
  final Value<String> versionId;
  final Value<int> position;
  final Value<String> prompt;
  final Value<ItemKind> kind;
  final Value<bool> required;
  final Value<double?> minimum;
  final Value<double?> maximum;
  final Value<String?> unit;
  final Value<bool> photoOnFailure;
  final Value<bool> critical;
  final Value<int> rowid;
  const ChecklistItemsCompanion({
    this.id = const Value.absent(),
    this.versionId = const Value.absent(),
    this.position = const Value.absent(),
    this.prompt = const Value.absent(),
    this.kind = const Value.absent(),
    this.required = const Value.absent(),
    this.minimum = const Value.absent(),
    this.maximum = const Value.absent(),
    this.unit = const Value.absent(),
    this.photoOnFailure = const Value.absent(),
    this.critical = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChecklistItemsCompanion.insert({
    required String id,
    required String versionId,
    required int position,
    required String prompt,
    required ItemKind kind,
    required bool required,
    this.minimum = const Value.absent(),
    this.maximum = const Value.absent(),
    this.unit = const Value.absent(),
    required bool photoOnFailure,
    required bool critical,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       versionId = Value(versionId),
       position = Value(position),
       prompt = Value(prompt),
       kind = Value(kind),
       required = Value(required),
       photoOnFailure = Value(photoOnFailure),
       critical = Value(critical);
  static Insertable<ChecklistItem> custom({
    Expression<String>? id,
    Expression<String>? versionId,
    Expression<int>? position,
    Expression<String>? prompt,
    Expression<String>? kind,
    Expression<bool>? required,
    Expression<double>? minimum,
    Expression<double>? maximum,
    Expression<String>? unit,
    Expression<bool>? photoOnFailure,
    Expression<bool>? critical,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (versionId != null) 'version_id': versionId,
      if (position != null) 'position': position,
      if (prompt != null) 'prompt': prompt,
      if (kind != null) 'kind': kind,
      if (required != null) 'required': required,
      if (minimum != null) 'minimum': minimum,
      if (maximum != null) 'maximum': maximum,
      if (unit != null) 'unit': unit,
      if (photoOnFailure != null) 'photo_on_failure': photoOnFailure,
      if (critical != null) 'critical': critical,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChecklistItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? versionId,
    Value<int>? position,
    Value<String>? prompt,
    Value<ItemKind>? kind,
    Value<bool>? required,
    Value<double?>? minimum,
    Value<double?>? maximum,
    Value<String?>? unit,
    Value<bool>? photoOnFailure,
    Value<bool>? critical,
    Value<int>? rowid,
  }) {
    return ChecklistItemsCompanion(
      id: id ?? this.id,
      versionId: versionId ?? this.versionId,
      position: position ?? this.position,
      prompt: prompt ?? this.prompt,
      kind: kind ?? this.kind,
      required: required ?? this.required,
      minimum: minimum ?? this.minimum,
      maximum: maximum ?? this.maximum,
      unit: unit ?? this.unit,
      photoOnFailure: photoOnFailure ?? this.photoOnFailure,
      critical: critical ?? this.critical,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (versionId.present) {
      map['version_id'] = Variable<String>(versionId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (prompt.present) {
      map['prompt'] = Variable<String>(prompt.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(
        $ChecklistItemsTable.$converterkind.toSql(kind.value),
      );
    }
    if (required.present) {
      map['required'] = Variable<bool>(required.value);
    }
    if (minimum.present) {
      map['minimum'] = Variable<double>(minimum.value);
    }
    if (maximum.present) {
      map['maximum'] = Variable<double>(maximum.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (photoOnFailure.present) {
      map['photo_on_failure'] = Variable<bool>(photoOnFailure.value);
    }
    if (critical.present) {
      map['critical'] = Variable<bool>(critical.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChecklistItemsCompanion(')
          ..write('id: $id, ')
          ..write('versionId: $versionId, ')
          ..write('position: $position, ')
          ..write('prompt: $prompt, ')
          ..write('kind: $kind, ')
          ..write('required: $required, ')
          ..write('minimum: $minimum, ')
          ..write('maximum: $maximum, ')
          ..write('unit: $unit, ')
          ..write('photoOnFailure: $photoOnFailure, ')
          ..write('critical: $critical, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AssignmentsTable extends Assignments
    with TableInfo<$AssignmentsTable, Assignment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AssignmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _equipmentIdMeta = const VerificationMeta(
    'equipmentId',
  );
  @override
  late final GeneratedColumn<String> equipmentId = GeneratedColumn<String>(
    'equipment_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES equipment (id)',
    ),
  );
  static const VerificationMeta _technicianIdMeta = const VerificationMeta(
    'technicianId',
  );
  @override
  late final GeneratedColumn<String> technicianId = GeneratedColumn<String>(
    'technician_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dueOnMeta = const VerificationMeta('dueOn');
  @override
  late final GeneratedColumn<String> dueOn = GeneratedColumn<String>(
    'due_on',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _correctionOfMeta = const VerificationMeta(
    'correctionOf',
  );
  @override
  late final GeneratedColumn<String> correctionOf = GeneratedColumn<String>(
    'correction_of',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    equipmentId,
    technicianId,
    dueOn,
    correctionOf,
    reason,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'assignments';
  @override
  VerificationContext validateIntegrity(
    Insertable<Assignment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('equipment_id')) {
      context.handle(
        _equipmentIdMeta,
        equipmentId.isAcceptableOrUnknown(
          data['equipment_id']!,
          _equipmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_equipmentIdMeta);
    }
    if (data.containsKey('technician_id')) {
      context.handle(
        _technicianIdMeta,
        technicianId.isAcceptableOrUnknown(
          data['technician_id']!,
          _technicianIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_technicianIdMeta);
    }
    if (data.containsKey('due_on')) {
      context.handle(
        _dueOnMeta,
        dueOn.isAcceptableOrUnknown(data['due_on']!, _dueOnMeta),
      );
    } else if (isInserting) {
      context.missing(_dueOnMeta);
    }
    if (data.containsKey('correction_of')) {
      context.handle(
        _correctionOfMeta,
        correctionOf.isAcceptableOrUnknown(
          data['correction_of']!,
          _correctionOfMeta,
        ),
      );
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Assignment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Assignment(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      equipmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}equipment_id'],
      )!,
      technicianId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}technician_id'],
      )!,
      dueOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}due_on'],
      )!,
      correctionOf: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}correction_of'],
      ),
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      ),
    );
  }

  @override
  $AssignmentsTable createAlias(String alias) {
    return $AssignmentsTable(attachedDatabase, alias);
  }
}

class Assignment extends DataClass implements Insertable<Assignment> {
  final String id;
  final String equipmentId;
  final String technicianId;
  final String dueOn;
  final String? correctionOf;
  final String? reason;
  const Assignment({
    required this.id,
    required this.equipmentId,
    required this.technicianId,
    required this.dueOn,
    this.correctionOf,
    this.reason,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['equipment_id'] = Variable<String>(equipmentId);
    map['technician_id'] = Variable<String>(technicianId);
    map['due_on'] = Variable<String>(dueOn);
    if (!nullToAbsent || correctionOf != null) {
      map['correction_of'] = Variable<String>(correctionOf);
    }
    if (!nullToAbsent || reason != null) {
      map['reason'] = Variable<String>(reason);
    }
    return map;
  }

  AssignmentsCompanion toCompanion(bool nullToAbsent) {
    return AssignmentsCompanion(
      id: Value(id),
      equipmentId: Value(equipmentId),
      technicianId: Value(technicianId),
      dueOn: Value(dueOn),
      correctionOf: correctionOf == null && nullToAbsent
          ? const Value.absent()
          : Value(correctionOf),
      reason: reason == null && nullToAbsent
          ? const Value.absent()
          : Value(reason),
    );
  }

  factory Assignment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Assignment(
      id: serializer.fromJson<String>(json['id']),
      equipmentId: serializer.fromJson<String>(json['equipmentId']),
      technicianId: serializer.fromJson<String>(json['technicianId']),
      dueOn: serializer.fromJson<String>(json['dueOn']),
      correctionOf: serializer.fromJson<String?>(json['correctionOf']),
      reason: serializer.fromJson<String?>(json['reason']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'equipmentId': serializer.toJson<String>(equipmentId),
      'technicianId': serializer.toJson<String>(technicianId),
      'dueOn': serializer.toJson<String>(dueOn),
      'correctionOf': serializer.toJson<String?>(correctionOf),
      'reason': serializer.toJson<String?>(reason),
    };
  }

  Assignment copyWith({
    String? id,
    String? equipmentId,
    String? technicianId,
    String? dueOn,
    Value<String?> correctionOf = const Value.absent(),
    Value<String?> reason = const Value.absent(),
  }) => Assignment(
    id: id ?? this.id,
    equipmentId: equipmentId ?? this.equipmentId,
    technicianId: technicianId ?? this.technicianId,
    dueOn: dueOn ?? this.dueOn,
    correctionOf: correctionOf.present ? correctionOf.value : this.correctionOf,
    reason: reason.present ? reason.value : this.reason,
  );
  Assignment copyWithCompanion(AssignmentsCompanion data) {
    return Assignment(
      id: data.id.present ? data.id.value : this.id,
      equipmentId: data.equipmentId.present
          ? data.equipmentId.value
          : this.equipmentId,
      technicianId: data.technicianId.present
          ? data.technicianId.value
          : this.technicianId,
      dueOn: data.dueOn.present ? data.dueOn.value : this.dueOn,
      correctionOf: data.correctionOf.present
          ? data.correctionOf.value
          : this.correctionOf,
      reason: data.reason.present ? data.reason.value : this.reason,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Assignment(')
          ..write('id: $id, ')
          ..write('equipmentId: $equipmentId, ')
          ..write('technicianId: $technicianId, ')
          ..write('dueOn: $dueOn, ')
          ..write('correctionOf: $correctionOf, ')
          ..write('reason: $reason')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, equipmentId, technicianId, dueOn, correctionOf, reason);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Assignment &&
          other.id == this.id &&
          other.equipmentId == this.equipmentId &&
          other.technicianId == this.technicianId &&
          other.dueOn == this.dueOn &&
          other.correctionOf == this.correctionOf &&
          other.reason == this.reason);
}

class AssignmentsCompanion extends UpdateCompanion<Assignment> {
  final Value<String> id;
  final Value<String> equipmentId;
  final Value<String> technicianId;
  final Value<String> dueOn;
  final Value<String?> correctionOf;
  final Value<String?> reason;
  final Value<int> rowid;
  const AssignmentsCompanion({
    this.id = const Value.absent(),
    this.equipmentId = const Value.absent(),
    this.technicianId = const Value.absent(),
    this.dueOn = const Value.absent(),
    this.correctionOf = const Value.absent(),
    this.reason = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AssignmentsCompanion.insert({
    required String id,
    required String equipmentId,
    required String technicianId,
    required String dueOn,
    this.correctionOf = const Value.absent(),
    this.reason = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       equipmentId = Value(equipmentId),
       technicianId = Value(technicianId),
       dueOn = Value(dueOn);
  static Insertable<Assignment> custom({
    Expression<String>? id,
    Expression<String>? equipmentId,
    Expression<String>? technicianId,
    Expression<String>? dueOn,
    Expression<String>? correctionOf,
    Expression<String>? reason,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (equipmentId != null) 'equipment_id': equipmentId,
      if (technicianId != null) 'technician_id': technicianId,
      if (dueOn != null) 'due_on': dueOn,
      if (correctionOf != null) 'correction_of': correctionOf,
      if (reason != null) 'reason': reason,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AssignmentsCompanion copyWith({
    Value<String>? id,
    Value<String>? equipmentId,
    Value<String>? technicianId,
    Value<String>? dueOn,
    Value<String?>? correctionOf,
    Value<String?>? reason,
    Value<int>? rowid,
  }) {
    return AssignmentsCompanion(
      id: id ?? this.id,
      equipmentId: equipmentId ?? this.equipmentId,
      technicianId: technicianId ?? this.technicianId,
      dueOn: dueOn ?? this.dueOn,
      correctionOf: correctionOf ?? this.correctionOf,
      reason: reason ?? this.reason,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (equipmentId.present) {
      map['equipment_id'] = Variable<String>(equipmentId.value);
    }
    if (technicianId.present) {
      map['technician_id'] = Variable<String>(technicianId.value);
    }
    if (dueOn.present) {
      map['due_on'] = Variable<String>(dueOn.value);
    }
    if (correctionOf.present) {
      map['correction_of'] = Variable<String>(correctionOf.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AssignmentsCompanion(')
          ..write('id: $id, ')
          ..write('equipmentId: $equipmentId, ')
          ..write('technicianId: $technicianId, ')
          ..write('dueOn: $dueOn, ')
          ..write('correctionOf: $correctionOf, ')
          ..write('reason: $reason, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InspectionsTable extends Inspections
    with TableInfo<$InspectionsTable, Inspection> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InspectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _technicianIdMeta = const VerificationMeta(
    'technicianId',
  );
  @override
  late final GeneratedColumn<String> technicianId = GeneratedColumn<String>(
    'technician_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _equipmentIdMeta = const VerificationMeta(
    'equipmentId',
  );
  @override
  late final GeneratedColumn<String> equipmentId = GeneratedColumn<String>(
    'equipment_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES equipment (id)',
    ),
  );
  static const VerificationMeta _versionIdMeta = const VerificationMeta(
    'versionId',
  );
  @override
  late final GeneratedColumn<String> versionId = GeneratedColumn<String>(
    'version_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES checklist_versions (id)',
    ),
  );
  static const VerificationMeta _assignmentIdMeta = const VerificationMeta(
    'assignmentId',
  );
  @override
  late final GeneratedColumn<String> assignmentId = GeneratedColumn<String>(
    'assignment_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _finishedAtMeta = const VerificationMeta(
    'finishedAt',
  );
  @override
  late final GeneratedColumn<DateTime> finishedAt = GeneratedColumn<DateTime>(
    'finished_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<InspectionResult?, String>
  result = GeneratedColumn<String>(
    'result',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  ).withConverter<InspectionResult?>($InspectionsTable.$converterresultn);
  @override
  late final GeneratedColumnWithTypeConverter<Delivery, String> delivery =
      GeneratedColumn<String>(
        'delivery',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('waiting'),
      ).withConverter<Delivery>($InspectionsTable.$converterdelivery);
  static const VerificationMeta _documentMeta = const VerificationMeta(
    'document',
  );
  @override
  late final GeneratedColumn<Uint8List> document = GeneratedColumn<Uint8List>(
    'document',
    aliasedName,
    true,
    type: DriftSqlType.blob,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _refusalMeta = const VerificationMeta(
    'refusal',
  );
  @override
  late final GeneratedColumn<String> refusal = GeneratedColumn<String>(
    'refusal',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sentAtMeta = const VerificationMeta('sentAt');
  @override
  late final GeneratedColumn<DateTime> sentAt = GeneratedColumn<DateTime>(
    'sent_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _signerNameMeta = const VerificationMeta(
    'signerName',
  );
  @override
  late final GeneratedColumn<String> signerName = GeneratedColumn<String>(
    'signer_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _signatureAbsenceMeta = const VerificationMeta(
    'signatureAbsence',
  );
  @override
  late final GeneratedColumn<String> signatureAbsence = GeneratedColumn<String>(
    'signature_absence',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sealMeta = const VerificationMeta('seal');
  @override
  late final GeneratedColumn<Uint8List> seal = GeneratedColumn<Uint8List>(
    'seal',
    aliasedName,
    true,
    type: DriftSqlType.blob,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deviceKeyMeta = const VerificationMeta(
    'deviceKey',
  );
  @override
  late final GeneratedColumn<Uint8List> deviceKey = GeneratedColumn<Uint8List>(
    'device_key',
    aliasedName,
    true,
    type: DriftSqlType.blob,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _correctionOfMeta = const VerificationMeta(
    'correctionOf',
  );
  @override
  late final GeneratedColumn<String> correctionOf = GeneratedColumn<String>(
    'correction_of',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _returnReasonMeta = const VerificationMeta(
    'returnReason',
  );
  @override
  late final GeneratedColumn<String> returnReason = GeneratedColumn<String>(
    'return_reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    technicianId,
    equipmentId,
    versionId,
    assignmentId,
    startedAt,
    finishedAt,
    result,
    delivery,
    document,
    refusal,
    sentAt,
    signerName,
    signatureAbsence,
    seal,
    deviceKey,
    correctionOf,
    returnReason,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'inspections';
  @override
  VerificationContext validateIntegrity(
    Insertable<Inspection> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('technician_id')) {
      context.handle(
        _technicianIdMeta,
        technicianId.isAcceptableOrUnknown(
          data['technician_id']!,
          _technicianIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_technicianIdMeta);
    }
    if (data.containsKey('equipment_id')) {
      context.handle(
        _equipmentIdMeta,
        equipmentId.isAcceptableOrUnknown(
          data['equipment_id']!,
          _equipmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_equipmentIdMeta);
    }
    if (data.containsKey('version_id')) {
      context.handle(
        _versionIdMeta,
        versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_versionIdMeta);
    }
    if (data.containsKey('assignment_id')) {
      context.handle(
        _assignmentIdMeta,
        assignmentId.isAcceptableOrUnknown(
          data['assignment_id']!,
          _assignmentIdMeta,
        ),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('finished_at')) {
      context.handle(
        _finishedAtMeta,
        finishedAt.isAcceptableOrUnknown(data['finished_at']!, _finishedAtMeta),
      );
    }
    if (data.containsKey('document')) {
      context.handle(
        _documentMeta,
        document.isAcceptableOrUnknown(data['document']!, _documentMeta),
      );
    }
    if (data.containsKey('refusal')) {
      context.handle(
        _refusalMeta,
        refusal.isAcceptableOrUnknown(data['refusal']!, _refusalMeta),
      );
    }
    if (data.containsKey('sent_at')) {
      context.handle(
        _sentAtMeta,
        sentAt.isAcceptableOrUnknown(data['sent_at']!, _sentAtMeta),
      );
    }
    if (data.containsKey('signer_name')) {
      context.handle(
        _signerNameMeta,
        signerName.isAcceptableOrUnknown(data['signer_name']!, _signerNameMeta),
      );
    }
    if (data.containsKey('signature_absence')) {
      context.handle(
        _signatureAbsenceMeta,
        signatureAbsence.isAcceptableOrUnknown(
          data['signature_absence']!,
          _signatureAbsenceMeta,
        ),
      );
    }
    if (data.containsKey('seal')) {
      context.handle(
        _sealMeta,
        seal.isAcceptableOrUnknown(data['seal']!, _sealMeta),
      );
    }
    if (data.containsKey('device_key')) {
      context.handle(
        _deviceKeyMeta,
        deviceKey.isAcceptableOrUnknown(data['device_key']!, _deviceKeyMeta),
      );
    }
    if (data.containsKey('correction_of')) {
      context.handle(
        _correctionOfMeta,
        correctionOf.isAcceptableOrUnknown(
          data['correction_of']!,
          _correctionOfMeta,
        ),
      );
    }
    if (data.containsKey('return_reason')) {
      context.handle(
        _returnReasonMeta,
        returnReason.isAcceptableOrUnknown(
          data['return_reason']!,
          _returnReasonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Inspection map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Inspection(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      technicianId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}technician_id'],
      )!,
      equipmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}equipment_id'],
      )!,
      versionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}version_id'],
      )!,
      assignmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}assignment_id'],
      ),
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      finishedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}finished_at'],
      ),
      result: $InspectionsTable.$converterresultn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}result'],
        ),
      ),
      delivery: $InspectionsTable.$converterdelivery.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}delivery'],
        )!,
      ),
      document: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}document'],
      ),
      refusal: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}refusal'],
      ),
      sentAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}sent_at'],
      ),
      signerName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}signer_name'],
      ),
      signatureAbsence: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}signature_absence'],
      ),
      seal: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}seal'],
      ),
      deviceKey: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}device_key'],
      ),
      correctionOf: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}correction_of'],
      ),
      returnReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}return_reason'],
      ),
    );
  }

  @override
  $InspectionsTable createAlias(String alias) {
    return $InspectionsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<InspectionResult, String, String> $converterresult =
      const EnumNameConverter<InspectionResult>(InspectionResult.values);
  static JsonTypeConverter2<InspectionResult?, String?, String?>
  $converterresultn = JsonTypeConverter2.asNullable($converterresult);
  static JsonTypeConverter2<Delivery, String, String> $converterdelivery =
      const EnumNameConverter<Delivery>(Delivery.values);
}

class Inspection extends DataClass implements Insertable<Inspection> {
  final String id;
  final String technicianId;
  final String equipmentId;
  final String versionId;
  final String? assignmentId;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final InspectionResult? result;
  final Delivery delivery;
  final Uint8List? document;
  final String? refusal;
  final DateTime? sentAt;
  final String? signerName;
  final String? signatureAbsence;
  final Uint8List? seal;
  final Uint8List? deviceKey;
  final String? correctionOf;

  /// Stays with the draft when the correction is cancelled.
  final String? returnReason;
  const Inspection({
    required this.id,
    required this.technicianId,
    required this.equipmentId,
    required this.versionId,
    this.assignmentId,
    required this.startedAt,
    this.finishedAt,
    this.result,
    required this.delivery,
    this.document,
    this.refusal,
    this.sentAt,
    this.signerName,
    this.signatureAbsence,
    this.seal,
    this.deviceKey,
    this.correctionOf,
    this.returnReason,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['technician_id'] = Variable<String>(technicianId);
    map['equipment_id'] = Variable<String>(equipmentId);
    map['version_id'] = Variable<String>(versionId);
    if (!nullToAbsent || assignmentId != null) {
      map['assignment_id'] = Variable<String>(assignmentId);
    }
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || finishedAt != null) {
      map['finished_at'] = Variable<DateTime>(finishedAt);
    }
    if (!nullToAbsent || result != null) {
      map['result'] = Variable<String>(
        $InspectionsTable.$converterresultn.toSql(result),
      );
    }
    {
      map['delivery'] = Variable<String>(
        $InspectionsTable.$converterdelivery.toSql(delivery),
      );
    }
    if (!nullToAbsent || document != null) {
      map['document'] = Variable<Uint8List>(document);
    }
    if (!nullToAbsent || refusal != null) {
      map['refusal'] = Variable<String>(refusal);
    }
    if (!nullToAbsent || sentAt != null) {
      map['sent_at'] = Variable<DateTime>(sentAt);
    }
    if (!nullToAbsent || signerName != null) {
      map['signer_name'] = Variable<String>(signerName);
    }
    if (!nullToAbsent || signatureAbsence != null) {
      map['signature_absence'] = Variable<String>(signatureAbsence);
    }
    if (!nullToAbsent || seal != null) {
      map['seal'] = Variable<Uint8List>(seal);
    }
    if (!nullToAbsent || deviceKey != null) {
      map['device_key'] = Variable<Uint8List>(deviceKey);
    }
    if (!nullToAbsent || correctionOf != null) {
      map['correction_of'] = Variable<String>(correctionOf);
    }
    if (!nullToAbsent || returnReason != null) {
      map['return_reason'] = Variable<String>(returnReason);
    }
    return map;
  }

  InspectionsCompanion toCompanion(bool nullToAbsent) {
    return InspectionsCompanion(
      id: Value(id),
      technicianId: Value(technicianId),
      equipmentId: Value(equipmentId),
      versionId: Value(versionId),
      assignmentId: assignmentId == null && nullToAbsent
          ? const Value.absent()
          : Value(assignmentId),
      startedAt: Value(startedAt),
      finishedAt: finishedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(finishedAt),
      result: result == null && nullToAbsent
          ? const Value.absent()
          : Value(result),
      delivery: Value(delivery),
      document: document == null && nullToAbsent
          ? const Value.absent()
          : Value(document),
      refusal: refusal == null && nullToAbsent
          ? const Value.absent()
          : Value(refusal),
      sentAt: sentAt == null && nullToAbsent
          ? const Value.absent()
          : Value(sentAt),
      signerName: signerName == null && nullToAbsent
          ? const Value.absent()
          : Value(signerName),
      signatureAbsence: signatureAbsence == null && nullToAbsent
          ? const Value.absent()
          : Value(signatureAbsence),
      seal: seal == null && nullToAbsent ? const Value.absent() : Value(seal),
      deviceKey: deviceKey == null && nullToAbsent
          ? const Value.absent()
          : Value(deviceKey),
      correctionOf: correctionOf == null && nullToAbsent
          ? const Value.absent()
          : Value(correctionOf),
      returnReason: returnReason == null && nullToAbsent
          ? const Value.absent()
          : Value(returnReason),
    );
  }

  factory Inspection.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Inspection(
      id: serializer.fromJson<String>(json['id']),
      technicianId: serializer.fromJson<String>(json['technicianId']),
      equipmentId: serializer.fromJson<String>(json['equipmentId']),
      versionId: serializer.fromJson<String>(json['versionId']),
      assignmentId: serializer.fromJson<String?>(json['assignmentId']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      finishedAt: serializer.fromJson<DateTime?>(json['finishedAt']),
      result: $InspectionsTable.$converterresultn.fromJson(
        serializer.fromJson<String?>(json['result']),
      ),
      delivery: $InspectionsTable.$converterdelivery.fromJson(
        serializer.fromJson<String>(json['delivery']),
      ),
      document: serializer.fromJson<Uint8List?>(json['document']),
      refusal: serializer.fromJson<String?>(json['refusal']),
      sentAt: serializer.fromJson<DateTime?>(json['sentAt']),
      signerName: serializer.fromJson<String?>(json['signerName']),
      signatureAbsence: serializer.fromJson<String?>(json['signatureAbsence']),
      seal: serializer.fromJson<Uint8List?>(json['seal']),
      deviceKey: serializer.fromJson<Uint8List?>(json['deviceKey']),
      correctionOf: serializer.fromJson<String?>(json['correctionOf']),
      returnReason: serializer.fromJson<String?>(json['returnReason']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'technicianId': serializer.toJson<String>(technicianId),
      'equipmentId': serializer.toJson<String>(equipmentId),
      'versionId': serializer.toJson<String>(versionId),
      'assignmentId': serializer.toJson<String?>(assignmentId),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'finishedAt': serializer.toJson<DateTime?>(finishedAt),
      'result': serializer.toJson<String?>(
        $InspectionsTable.$converterresultn.toJson(result),
      ),
      'delivery': serializer.toJson<String>(
        $InspectionsTable.$converterdelivery.toJson(delivery),
      ),
      'document': serializer.toJson<Uint8List?>(document),
      'refusal': serializer.toJson<String?>(refusal),
      'sentAt': serializer.toJson<DateTime?>(sentAt),
      'signerName': serializer.toJson<String?>(signerName),
      'signatureAbsence': serializer.toJson<String?>(signatureAbsence),
      'seal': serializer.toJson<Uint8List?>(seal),
      'deviceKey': serializer.toJson<Uint8List?>(deviceKey),
      'correctionOf': serializer.toJson<String?>(correctionOf),
      'returnReason': serializer.toJson<String?>(returnReason),
    };
  }

  Inspection copyWith({
    String? id,
    String? technicianId,
    String? equipmentId,
    String? versionId,
    Value<String?> assignmentId = const Value.absent(),
    DateTime? startedAt,
    Value<DateTime?> finishedAt = const Value.absent(),
    Value<InspectionResult?> result = const Value.absent(),
    Delivery? delivery,
    Value<Uint8List?> document = const Value.absent(),
    Value<String?> refusal = const Value.absent(),
    Value<DateTime?> sentAt = const Value.absent(),
    Value<String?> signerName = const Value.absent(),
    Value<String?> signatureAbsence = const Value.absent(),
    Value<Uint8List?> seal = const Value.absent(),
    Value<Uint8List?> deviceKey = const Value.absent(),
    Value<String?> correctionOf = const Value.absent(),
    Value<String?> returnReason = const Value.absent(),
  }) => Inspection(
    id: id ?? this.id,
    technicianId: technicianId ?? this.technicianId,
    equipmentId: equipmentId ?? this.equipmentId,
    versionId: versionId ?? this.versionId,
    assignmentId: assignmentId.present ? assignmentId.value : this.assignmentId,
    startedAt: startedAt ?? this.startedAt,
    finishedAt: finishedAt.present ? finishedAt.value : this.finishedAt,
    result: result.present ? result.value : this.result,
    delivery: delivery ?? this.delivery,
    document: document.present ? document.value : this.document,
    refusal: refusal.present ? refusal.value : this.refusal,
    sentAt: sentAt.present ? sentAt.value : this.sentAt,
    signerName: signerName.present ? signerName.value : this.signerName,
    signatureAbsence: signatureAbsence.present
        ? signatureAbsence.value
        : this.signatureAbsence,
    seal: seal.present ? seal.value : this.seal,
    deviceKey: deviceKey.present ? deviceKey.value : this.deviceKey,
    correctionOf: correctionOf.present ? correctionOf.value : this.correctionOf,
    returnReason: returnReason.present ? returnReason.value : this.returnReason,
  );
  Inspection copyWithCompanion(InspectionsCompanion data) {
    return Inspection(
      id: data.id.present ? data.id.value : this.id,
      technicianId: data.technicianId.present
          ? data.technicianId.value
          : this.technicianId,
      equipmentId: data.equipmentId.present
          ? data.equipmentId.value
          : this.equipmentId,
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      assignmentId: data.assignmentId.present
          ? data.assignmentId.value
          : this.assignmentId,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      finishedAt: data.finishedAt.present
          ? data.finishedAt.value
          : this.finishedAt,
      result: data.result.present ? data.result.value : this.result,
      delivery: data.delivery.present ? data.delivery.value : this.delivery,
      document: data.document.present ? data.document.value : this.document,
      refusal: data.refusal.present ? data.refusal.value : this.refusal,
      sentAt: data.sentAt.present ? data.sentAt.value : this.sentAt,
      signerName: data.signerName.present
          ? data.signerName.value
          : this.signerName,
      signatureAbsence: data.signatureAbsence.present
          ? data.signatureAbsence.value
          : this.signatureAbsence,
      seal: data.seal.present ? data.seal.value : this.seal,
      deviceKey: data.deviceKey.present ? data.deviceKey.value : this.deviceKey,
      correctionOf: data.correctionOf.present
          ? data.correctionOf.value
          : this.correctionOf,
      returnReason: data.returnReason.present
          ? data.returnReason.value
          : this.returnReason,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Inspection(')
          ..write('id: $id, ')
          ..write('technicianId: $technicianId, ')
          ..write('equipmentId: $equipmentId, ')
          ..write('versionId: $versionId, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('result: $result, ')
          ..write('delivery: $delivery, ')
          ..write('document: $document, ')
          ..write('refusal: $refusal, ')
          ..write('sentAt: $sentAt, ')
          ..write('signerName: $signerName, ')
          ..write('signatureAbsence: $signatureAbsence, ')
          ..write('seal: $seal, ')
          ..write('deviceKey: $deviceKey, ')
          ..write('correctionOf: $correctionOf, ')
          ..write('returnReason: $returnReason')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    technicianId,
    equipmentId,
    versionId,
    assignmentId,
    startedAt,
    finishedAt,
    result,
    delivery,
    $driftBlobEquality.hash(document),
    refusal,
    sentAt,
    signerName,
    signatureAbsence,
    $driftBlobEquality.hash(seal),
    $driftBlobEquality.hash(deviceKey),
    correctionOf,
    returnReason,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Inspection &&
          other.id == this.id &&
          other.technicianId == this.technicianId &&
          other.equipmentId == this.equipmentId &&
          other.versionId == this.versionId &&
          other.assignmentId == this.assignmentId &&
          other.startedAt == this.startedAt &&
          other.finishedAt == this.finishedAt &&
          other.result == this.result &&
          other.delivery == this.delivery &&
          $driftBlobEquality.equals(other.document, this.document) &&
          other.refusal == this.refusal &&
          other.sentAt == this.sentAt &&
          other.signerName == this.signerName &&
          other.signatureAbsence == this.signatureAbsence &&
          $driftBlobEquality.equals(other.seal, this.seal) &&
          $driftBlobEquality.equals(other.deviceKey, this.deviceKey) &&
          other.correctionOf == this.correctionOf &&
          other.returnReason == this.returnReason);
}

class InspectionsCompanion extends UpdateCompanion<Inspection> {
  final Value<String> id;
  final Value<String> technicianId;
  final Value<String> equipmentId;
  final Value<String> versionId;
  final Value<String?> assignmentId;
  final Value<DateTime> startedAt;
  final Value<DateTime?> finishedAt;
  final Value<InspectionResult?> result;
  final Value<Delivery> delivery;
  final Value<Uint8List?> document;
  final Value<String?> refusal;
  final Value<DateTime?> sentAt;
  final Value<String?> signerName;
  final Value<String?> signatureAbsence;
  final Value<Uint8List?> seal;
  final Value<Uint8List?> deviceKey;
  final Value<String?> correctionOf;
  final Value<String?> returnReason;
  final Value<int> rowid;
  const InspectionsCompanion({
    this.id = const Value.absent(),
    this.technicianId = const Value.absent(),
    this.equipmentId = const Value.absent(),
    this.versionId = const Value.absent(),
    this.assignmentId = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.result = const Value.absent(),
    this.delivery = const Value.absent(),
    this.document = const Value.absent(),
    this.refusal = const Value.absent(),
    this.sentAt = const Value.absent(),
    this.signerName = const Value.absent(),
    this.signatureAbsence = const Value.absent(),
    this.seal = const Value.absent(),
    this.deviceKey = const Value.absent(),
    this.correctionOf = const Value.absent(),
    this.returnReason = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InspectionsCompanion.insert({
    required String id,
    required String technicianId,
    required String equipmentId,
    required String versionId,
    this.assignmentId = const Value.absent(),
    required DateTime startedAt,
    this.finishedAt = const Value.absent(),
    this.result = const Value.absent(),
    this.delivery = const Value.absent(),
    this.document = const Value.absent(),
    this.refusal = const Value.absent(),
    this.sentAt = const Value.absent(),
    this.signerName = const Value.absent(),
    this.signatureAbsence = const Value.absent(),
    this.seal = const Value.absent(),
    this.deviceKey = const Value.absent(),
    this.correctionOf = const Value.absent(),
    this.returnReason = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       technicianId = Value(technicianId),
       equipmentId = Value(equipmentId),
       versionId = Value(versionId),
       startedAt = Value(startedAt);
  static Insertable<Inspection> custom({
    Expression<String>? id,
    Expression<String>? technicianId,
    Expression<String>? equipmentId,
    Expression<String>? versionId,
    Expression<String>? assignmentId,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? finishedAt,
    Expression<String>? result,
    Expression<String>? delivery,
    Expression<Uint8List>? document,
    Expression<String>? refusal,
    Expression<DateTime>? sentAt,
    Expression<String>? signerName,
    Expression<String>? signatureAbsence,
    Expression<Uint8List>? seal,
    Expression<Uint8List>? deviceKey,
    Expression<String>? correctionOf,
    Expression<String>? returnReason,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (technicianId != null) 'technician_id': technicianId,
      if (equipmentId != null) 'equipment_id': equipmentId,
      if (versionId != null) 'version_id': versionId,
      if (assignmentId != null) 'assignment_id': assignmentId,
      if (startedAt != null) 'started_at': startedAt,
      if (finishedAt != null) 'finished_at': finishedAt,
      if (result != null) 'result': result,
      if (delivery != null) 'delivery': delivery,
      if (document != null) 'document': document,
      if (refusal != null) 'refusal': refusal,
      if (sentAt != null) 'sent_at': sentAt,
      if (signerName != null) 'signer_name': signerName,
      if (signatureAbsence != null) 'signature_absence': signatureAbsence,
      if (seal != null) 'seal': seal,
      if (deviceKey != null) 'device_key': deviceKey,
      if (correctionOf != null) 'correction_of': correctionOf,
      if (returnReason != null) 'return_reason': returnReason,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InspectionsCompanion copyWith({
    Value<String>? id,
    Value<String>? technicianId,
    Value<String>? equipmentId,
    Value<String>? versionId,
    Value<String?>? assignmentId,
    Value<DateTime>? startedAt,
    Value<DateTime?>? finishedAt,
    Value<InspectionResult?>? result,
    Value<Delivery>? delivery,
    Value<Uint8List?>? document,
    Value<String?>? refusal,
    Value<DateTime?>? sentAt,
    Value<String?>? signerName,
    Value<String?>? signatureAbsence,
    Value<Uint8List?>? seal,
    Value<Uint8List?>? deviceKey,
    Value<String?>? correctionOf,
    Value<String?>? returnReason,
    Value<int>? rowid,
  }) {
    return InspectionsCompanion(
      id: id ?? this.id,
      technicianId: technicianId ?? this.technicianId,
      equipmentId: equipmentId ?? this.equipmentId,
      versionId: versionId ?? this.versionId,
      assignmentId: assignmentId ?? this.assignmentId,
      startedAt: startedAt ?? this.startedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      result: result ?? this.result,
      delivery: delivery ?? this.delivery,
      document: document ?? this.document,
      refusal: refusal ?? this.refusal,
      sentAt: sentAt ?? this.sentAt,
      signerName: signerName ?? this.signerName,
      signatureAbsence: signatureAbsence ?? this.signatureAbsence,
      seal: seal ?? this.seal,
      deviceKey: deviceKey ?? this.deviceKey,
      correctionOf: correctionOf ?? this.correctionOf,
      returnReason: returnReason ?? this.returnReason,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (technicianId.present) {
      map['technician_id'] = Variable<String>(technicianId.value);
    }
    if (equipmentId.present) {
      map['equipment_id'] = Variable<String>(equipmentId.value);
    }
    if (versionId.present) {
      map['version_id'] = Variable<String>(versionId.value);
    }
    if (assignmentId.present) {
      map['assignment_id'] = Variable<String>(assignmentId.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (finishedAt.present) {
      map['finished_at'] = Variable<DateTime>(finishedAt.value);
    }
    if (result.present) {
      map['result'] = Variable<String>(
        $InspectionsTable.$converterresultn.toSql(result.value),
      );
    }
    if (delivery.present) {
      map['delivery'] = Variable<String>(
        $InspectionsTable.$converterdelivery.toSql(delivery.value),
      );
    }
    if (document.present) {
      map['document'] = Variable<Uint8List>(document.value);
    }
    if (refusal.present) {
      map['refusal'] = Variable<String>(refusal.value);
    }
    if (sentAt.present) {
      map['sent_at'] = Variable<DateTime>(sentAt.value);
    }
    if (signerName.present) {
      map['signer_name'] = Variable<String>(signerName.value);
    }
    if (signatureAbsence.present) {
      map['signature_absence'] = Variable<String>(signatureAbsence.value);
    }
    if (seal.present) {
      map['seal'] = Variable<Uint8List>(seal.value);
    }
    if (deviceKey.present) {
      map['device_key'] = Variable<Uint8List>(deviceKey.value);
    }
    if (correctionOf.present) {
      map['correction_of'] = Variable<String>(correctionOf.value);
    }
    if (returnReason.present) {
      map['return_reason'] = Variable<String>(returnReason.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InspectionsCompanion(')
          ..write('id: $id, ')
          ..write('technicianId: $technicianId, ')
          ..write('equipmentId: $equipmentId, ')
          ..write('versionId: $versionId, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('result: $result, ')
          ..write('delivery: $delivery, ')
          ..write('document: $document, ')
          ..write('refusal: $refusal, ')
          ..write('sentAt: $sentAt, ')
          ..write('signerName: $signerName, ')
          ..write('signatureAbsence: $signatureAbsence, ')
          ..write('seal: $seal, ')
          ..write('deviceKey: $deviceKey, ')
          ..write('correctionOf: $correctionOf, ')
          ..write('returnReason: $returnReason, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AnswersTable extends Answers with TableInfo<$AnswersTable, Answer> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AnswersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _inspectionIdMeta = const VerificationMeta(
    'inspectionId',
  );
  @override
  late final GeneratedColumn<String> inspectionId = GeneratedColumn<String>(
    'inspection_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES inspections (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES checklist_items (id)',
    ),
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _notApplicableMeta = const VerificationMeta(
    'notApplicable',
  );
  @override
  late final GeneratedColumn<bool> notApplicable = GeneratedColumn<bool>(
    'not_applicable',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("not_applicable" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    inspectionId,
    itemId,
    value,
    note,
    notApplicable,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'answers';
  @override
  VerificationContext validateIntegrity(
    Insertable<Answer> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('inspection_id')) {
      context.handle(
        _inspectionIdMeta,
        inspectionId.isAcceptableOrUnknown(
          data['inspection_id']!,
          _inspectionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_inspectionIdMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('not_applicable')) {
      context.handle(
        _notApplicableMeta,
        notApplicable.isAcceptableOrUnknown(
          data['not_applicable']!,
          _notApplicableMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {inspectionId, itemId};
  @override
  Answer map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Answer(
      inspectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}inspection_id'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      notApplicable: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}not_applicable'],
      )!,
    );
  }

  @override
  $AnswersTable createAlias(String alias) {
    return $AnswersTable(attachedDatabase, alias);
  }
}

class Answer extends DataClass implements Insertable<Answer> {
  final String inspectionId;
  final String itemId;
  final String value;
  final String note;
  final bool notApplicable;
  const Answer({
    required this.inspectionId,
    required this.itemId,
    required this.value,
    required this.note,
    required this.notApplicable,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['inspection_id'] = Variable<String>(inspectionId);
    map['item_id'] = Variable<String>(itemId);
    map['value'] = Variable<String>(value);
    map['note'] = Variable<String>(note);
    map['not_applicable'] = Variable<bool>(notApplicable);
    return map;
  }

  AnswersCompanion toCompanion(bool nullToAbsent) {
    return AnswersCompanion(
      inspectionId: Value(inspectionId),
      itemId: Value(itemId),
      value: Value(value),
      note: Value(note),
      notApplicable: Value(notApplicable),
    );
  }

  factory Answer.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Answer(
      inspectionId: serializer.fromJson<String>(json['inspectionId']),
      itemId: serializer.fromJson<String>(json['itemId']),
      value: serializer.fromJson<String>(json['value']),
      note: serializer.fromJson<String>(json['note']),
      notApplicable: serializer.fromJson<bool>(json['notApplicable']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'inspectionId': serializer.toJson<String>(inspectionId),
      'itemId': serializer.toJson<String>(itemId),
      'value': serializer.toJson<String>(value),
      'note': serializer.toJson<String>(note),
      'notApplicable': serializer.toJson<bool>(notApplicable),
    };
  }

  Answer copyWith({
    String? inspectionId,
    String? itemId,
    String? value,
    String? note,
    bool? notApplicable,
  }) => Answer(
    inspectionId: inspectionId ?? this.inspectionId,
    itemId: itemId ?? this.itemId,
    value: value ?? this.value,
    note: note ?? this.note,
    notApplicable: notApplicable ?? this.notApplicable,
  );
  Answer copyWithCompanion(AnswersCompanion data) {
    return Answer(
      inspectionId: data.inspectionId.present
          ? data.inspectionId.value
          : this.inspectionId,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      value: data.value.present ? data.value.value : this.value,
      note: data.note.present ? data.note.value : this.note,
      notApplicable: data.notApplicable.present
          ? data.notApplicable.value
          : this.notApplicable,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Answer(')
          ..write('inspectionId: $inspectionId, ')
          ..write('itemId: $itemId, ')
          ..write('value: $value, ')
          ..write('note: $note, ')
          ..write('notApplicable: $notApplicable')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(inspectionId, itemId, value, note, notApplicable);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Answer &&
          other.inspectionId == this.inspectionId &&
          other.itemId == this.itemId &&
          other.value == this.value &&
          other.note == this.note &&
          other.notApplicable == this.notApplicable);
}

class AnswersCompanion extends UpdateCompanion<Answer> {
  final Value<String> inspectionId;
  final Value<String> itemId;
  final Value<String> value;
  final Value<String> note;
  final Value<bool> notApplicable;
  final Value<int> rowid;
  const AnswersCompanion({
    this.inspectionId = const Value.absent(),
    this.itemId = const Value.absent(),
    this.value = const Value.absent(),
    this.note = const Value.absent(),
    this.notApplicable = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AnswersCompanion.insert({
    required String inspectionId,
    required String itemId,
    this.value = const Value.absent(),
    this.note = const Value.absent(),
    this.notApplicable = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : inspectionId = Value(inspectionId),
       itemId = Value(itemId);
  static Insertable<Answer> custom({
    Expression<String>? inspectionId,
    Expression<String>? itemId,
    Expression<String>? value,
    Expression<String>? note,
    Expression<bool>? notApplicable,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (inspectionId != null) 'inspection_id': inspectionId,
      if (itemId != null) 'item_id': itemId,
      if (value != null) 'value': value,
      if (note != null) 'note': note,
      if (notApplicable != null) 'not_applicable': notApplicable,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AnswersCompanion copyWith({
    Value<String>? inspectionId,
    Value<String>? itemId,
    Value<String>? value,
    Value<String>? note,
    Value<bool>? notApplicable,
    Value<int>? rowid,
  }) {
    return AnswersCompanion(
      inspectionId: inspectionId ?? this.inspectionId,
      itemId: itemId ?? this.itemId,
      value: value ?? this.value,
      note: note ?? this.note,
      notApplicable: notApplicable ?? this.notApplicable,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (inspectionId.present) {
      map['inspection_id'] = Variable<String>(inspectionId.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (notApplicable.present) {
      map['not_applicable'] = Variable<bool>(notApplicable.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AnswersCompanion(')
          ..write('inspectionId: $inspectionId, ')
          ..write('itemId: $itemId, ')
          ..write('value: $value, ')
          ..write('note: $note, ')
          ..write('notApplicable: $notApplicable, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EvidenceFilesTable extends EvidenceFiles
    with TableInfo<$EvidenceFilesTable, EvidenceFile> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EvidenceFilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _inspectionIdMeta = const VerificationMeta(
    'inspectionId',
  );
  @override
  late final GeneratedColumn<String> inspectionId = GeneratedColumn<String>(
    'inspection_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES inspections (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<FileKind, String> kind =
      GeneratedColumn<String>(
        'kind',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<FileKind>($EvidenceFilesTable.$converterkind);
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    inspectionId,
    itemId,
    kind,
    size,
    sha256,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'evidence_files';
  @override
  VerificationContext validateIntegrity(
    Insertable<EvidenceFile> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('inspection_id')) {
      context.handle(
        _inspectionIdMeta,
        inspectionId.isAcceptableOrUnknown(
          data['inspection_id']!,
          _inspectionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_inspectionIdMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    }
    if (data.containsKey('size')) {
      context.handle(
        _sizeMeta,
        size.isAcceptableOrUnknown(data['size']!, _sizeMeta),
      );
    } else if (isInserting) {
      context.missing(_sizeMeta);
    }
    if (data.containsKey('sha256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta),
      );
    } else if (isInserting) {
      context.missing(_sha256Meta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EvidenceFile map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EvidenceFile(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      inspectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}inspection_id'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      ),
      kind: $EvidenceFilesTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kind'],
        )!,
      ),
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size'],
      )!,
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $EvidenceFilesTable createAlias(String alias) {
    return $EvidenceFilesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<FileKind, String, String> $converterkind =
      const EnumNameConverter<FileKind>(FileKind.values);
}

class EvidenceFile extends DataClass implements Insertable<EvidenceFile> {
  final String id;
  final String inspectionId;
  final String? itemId;
  final FileKind kind;
  final int size;
  final String sha256;
  final DateTime createdAt;
  const EvidenceFile({
    required this.id,
    required this.inspectionId,
    this.itemId,
    required this.kind,
    required this.size,
    required this.sha256,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['inspection_id'] = Variable<String>(inspectionId);
    if (!nullToAbsent || itemId != null) {
      map['item_id'] = Variable<String>(itemId);
    }
    {
      map['kind'] = Variable<String>(
        $EvidenceFilesTable.$converterkind.toSql(kind),
      );
    }
    map['size'] = Variable<int>(size);
    map['sha256'] = Variable<String>(sha256);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  EvidenceFilesCompanion toCompanion(bool nullToAbsent) {
    return EvidenceFilesCompanion(
      id: Value(id),
      inspectionId: Value(inspectionId),
      itemId: itemId == null && nullToAbsent
          ? const Value.absent()
          : Value(itemId),
      kind: Value(kind),
      size: Value(size),
      sha256: Value(sha256),
      createdAt: Value(createdAt),
    );
  }

  factory EvidenceFile.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EvidenceFile(
      id: serializer.fromJson<String>(json['id']),
      inspectionId: serializer.fromJson<String>(json['inspectionId']),
      itemId: serializer.fromJson<String?>(json['itemId']),
      kind: $EvidenceFilesTable.$converterkind.fromJson(
        serializer.fromJson<String>(json['kind']),
      ),
      size: serializer.fromJson<int>(json['size']),
      sha256: serializer.fromJson<String>(json['sha256']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'inspectionId': serializer.toJson<String>(inspectionId),
      'itemId': serializer.toJson<String?>(itemId),
      'kind': serializer.toJson<String>(
        $EvidenceFilesTable.$converterkind.toJson(kind),
      ),
      'size': serializer.toJson<int>(size),
      'sha256': serializer.toJson<String>(sha256),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  EvidenceFile copyWith({
    String? id,
    String? inspectionId,
    Value<String?> itemId = const Value.absent(),
    FileKind? kind,
    int? size,
    String? sha256,
    DateTime? createdAt,
  }) => EvidenceFile(
    id: id ?? this.id,
    inspectionId: inspectionId ?? this.inspectionId,
    itemId: itemId.present ? itemId.value : this.itemId,
    kind: kind ?? this.kind,
    size: size ?? this.size,
    sha256: sha256 ?? this.sha256,
    createdAt: createdAt ?? this.createdAt,
  );
  EvidenceFile copyWithCompanion(EvidenceFilesCompanion data) {
    return EvidenceFile(
      id: data.id.present ? data.id.value : this.id,
      inspectionId: data.inspectionId.present
          ? data.inspectionId.value
          : this.inspectionId,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      kind: data.kind.present ? data.kind.value : this.kind,
      size: data.size.present ? data.size.value : this.size,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EvidenceFile(')
          ..write('id: $id, ')
          ..write('inspectionId: $inspectionId, ')
          ..write('itemId: $itemId, ')
          ..write('kind: $kind, ')
          ..write('size: $size, ')
          ..write('sha256: $sha256, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, inspectionId, itemId, kind, size, sha256, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EvidenceFile &&
          other.id == this.id &&
          other.inspectionId == this.inspectionId &&
          other.itemId == this.itemId &&
          other.kind == this.kind &&
          other.size == this.size &&
          other.sha256 == this.sha256 &&
          other.createdAt == this.createdAt);
}

class EvidenceFilesCompanion extends UpdateCompanion<EvidenceFile> {
  final Value<String> id;
  final Value<String> inspectionId;
  final Value<String?> itemId;
  final Value<FileKind> kind;
  final Value<int> size;
  final Value<String> sha256;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const EvidenceFilesCompanion({
    this.id = const Value.absent(),
    this.inspectionId = const Value.absent(),
    this.itemId = const Value.absent(),
    this.kind = const Value.absent(),
    this.size = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EvidenceFilesCompanion.insert({
    required String id,
    required String inspectionId,
    this.itemId = const Value.absent(),
    required FileKind kind,
    required int size,
    required String sha256,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       inspectionId = Value(inspectionId),
       kind = Value(kind),
       size = Value(size),
       sha256 = Value(sha256),
       createdAt = Value(createdAt);
  static Insertable<EvidenceFile> custom({
    Expression<String>? id,
    Expression<String>? inspectionId,
    Expression<String>? itemId,
    Expression<String>? kind,
    Expression<int>? size,
    Expression<String>? sha256,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (inspectionId != null) 'inspection_id': inspectionId,
      if (itemId != null) 'item_id': itemId,
      if (kind != null) 'kind': kind,
      if (size != null) 'size': size,
      if (sha256 != null) 'sha256': sha256,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EvidenceFilesCompanion copyWith({
    Value<String>? id,
    Value<String>? inspectionId,
    Value<String?>? itemId,
    Value<FileKind>? kind,
    Value<int>? size,
    Value<String>? sha256,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return EvidenceFilesCompanion(
      id: id ?? this.id,
      inspectionId: inspectionId ?? this.inspectionId,
      itemId: itemId ?? this.itemId,
      kind: kind ?? this.kind,
      size: size ?? this.size,
      sha256: sha256 ?? this.sha256,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (inspectionId.present) {
      map['inspection_id'] = Variable<String>(inspectionId.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(
        $EvidenceFilesTable.$converterkind.toSql(kind.value),
      );
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EvidenceFilesCompanion(')
          ..write('id: $id, ')
          ..write('inspectionId: $inspectionId, ')
          ..write('itemId: $itemId, ')
          ..write('kind: $kind, ')
          ..write('size: $size, ')
          ..write('sha256: $sha256, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EvidenceContentsTable extends EvidenceContents
    with TableInfo<$EvidenceContentsTable, EvidenceContent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EvidenceContentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _fileIdMeta = const VerificationMeta('fileId');
  @override
  late final GeneratedColumn<String> fileId = GeneratedColumn<String>(
    'file_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES evidence_files (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<Uint8List> content = GeneratedColumn<Uint8List>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [fileId, content];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'evidence_contents';
  @override
  VerificationContext validateIntegrity(
    Insertable<EvidenceContent> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('file_id')) {
      context.handle(
        _fileIdMeta,
        fileId.isAcceptableOrUnknown(data['file_id']!, _fileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_fileIdMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {fileId};
  @override
  EvidenceContent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EvidenceContent(
      fileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_id'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}content'],
      )!,
    );
  }

  @override
  $EvidenceContentsTable createAlias(String alias) {
    return $EvidenceContentsTable(attachedDatabase, alias);
  }
}

class EvidenceContent extends DataClass implements Insertable<EvidenceContent> {
  final String fileId;
  final Uint8List content;
  const EvidenceContent({required this.fileId, required this.content});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['file_id'] = Variable<String>(fileId);
    map['content'] = Variable<Uint8List>(content);
    return map;
  }

  EvidenceContentsCompanion toCompanion(bool nullToAbsent) {
    return EvidenceContentsCompanion(
      fileId: Value(fileId),
      content: Value(content),
    );
  }

  factory EvidenceContent.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EvidenceContent(
      fileId: serializer.fromJson<String>(json['fileId']),
      content: serializer.fromJson<Uint8List>(json['content']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'fileId': serializer.toJson<String>(fileId),
      'content': serializer.toJson<Uint8List>(content),
    };
  }

  EvidenceContent copyWith({String? fileId, Uint8List? content}) =>
      EvidenceContent(
        fileId: fileId ?? this.fileId,
        content: content ?? this.content,
      );
  EvidenceContent copyWithCompanion(EvidenceContentsCompanion data) {
    return EvidenceContent(
      fileId: data.fileId.present ? data.fileId.value : this.fileId,
      content: data.content.present ? data.content.value : this.content,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EvidenceContent(')
          ..write('fileId: $fileId, ')
          ..write('content: $content')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(fileId, $driftBlobEquality.hash(content));
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EvidenceContent &&
          other.fileId == this.fileId &&
          $driftBlobEquality.equals(other.content, this.content));
}

class EvidenceContentsCompanion extends UpdateCompanion<EvidenceContent> {
  final Value<String> fileId;
  final Value<Uint8List> content;
  final Value<int> rowid;
  const EvidenceContentsCompanion({
    this.fileId = const Value.absent(),
    this.content = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EvidenceContentsCompanion.insert({
    required String fileId,
    required Uint8List content,
    this.rowid = const Value.absent(),
  }) : fileId = Value(fileId),
       content = Value(content);
  static Insertable<EvidenceContent> custom({
    Expression<String>? fileId,
    Expression<Uint8List>? content,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (fileId != null) 'file_id': fileId,
      if (content != null) 'content': content,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EvidenceContentsCompanion copyWith({
    Value<String>? fileId,
    Value<Uint8List>? content,
    Value<int>? rowid,
  }) {
    return EvidenceContentsCompanion(
      fileId: fileId ?? this.fileId,
      content: content ?? this.content,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (fileId.present) {
      map['file_id'] = Variable<String>(fileId.value);
    }
    if (content.present) {
      map['content'] = Variable<Uint8List>(content.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EvidenceContentsCompanion(')
          ..write('fileId: $fileId, ')
          ..write('content: $content, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReceiptsTable extends Receipts with TableInfo<$ReceiptsTable, Receipt> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReceiptsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _inspectionIdMeta = const VerificationMeta(
    'inspectionId',
  );
  @override
  late final GeneratedColumn<String> inspectionId = GeneratedColumn<String>(
    'inspection_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sequenceMeta = const VerificationMeta(
    'sequence',
  );
  @override
  late final GeneratedColumn<int> sequence = GeneratedColumn<int>(
    'sequence',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<Uint8List> content = GeneratedColumn<Uint8List>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _signatureMeta = const VerificationMeta(
    'signature',
  );
  @override
  late final GeneratedColumn<Uint8List> signature = GeneratedColumn<Uint8List>(
    'signature',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _keyIdMeta = const VerificationMeta('keyId');
  @override
  late final GeneratedColumn<String> keyId = GeneratedColumn<String>(
    'key_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    inspectionId,
    sequence,
    content,
    signature,
    keyId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'receipts';
  @override
  VerificationContext validateIntegrity(
    Insertable<Receipt> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('inspection_id')) {
      context.handle(
        _inspectionIdMeta,
        inspectionId.isAcceptableOrUnknown(
          data['inspection_id']!,
          _inspectionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_inspectionIdMeta);
    }
    if (data.containsKey('sequence')) {
      context.handle(
        _sequenceMeta,
        sequence.isAcceptableOrUnknown(data['sequence']!, _sequenceMeta),
      );
    } else if (isInserting) {
      context.missing(_sequenceMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('signature')) {
      context.handle(
        _signatureMeta,
        signature.isAcceptableOrUnknown(data['signature']!, _signatureMeta),
      );
    } else if (isInserting) {
      context.missing(_signatureMeta);
    }
    if (data.containsKey('key_id')) {
      context.handle(
        _keyIdMeta,
        keyId.isAcceptableOrUnknown(data['key_id']!, _keyIdMeta),
      );
    } else if (isInserting) {
      context.missing(_keyIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {inspectionId};
  @override
  Receipt map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Receipt(
      inspectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}inspection_id'],
      )!,
      sequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}content'],
      )!,
      signature: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}signature'],
      )!,
      keyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key_id'],
      )!,
    );
  }

  @override
  $ReceiptsTable createAlias(String alias) {
    return $ReceiptsTable(attachedDatabase, alias);
  }
}

class Receipt extends DataClass implements Insertable<Receipt> {
  final String inspectionId;
  final int sequence;
  final Uint8List content;
  final Uint8List signature;
  final String keyId;
  const Receipt({
    required this.inspectionId,
    required this.sequence,
    required this.content,
    required this.signature,
    required this.keyId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['inspection_id'] = Variable<String>(inspectionId);
    map['sequence'] = Variable<int>(sequence);
    map['content'] = Variable<Uint8List>(content);
    map['signature'] = Variable<Uint8List>(signature);
    map['key_id'] = Variable<String>(keyId);
    return map;
  }

  ReceiptsCompanion toCompanion(bool nullToAbsent) {
    return ReceiptsCompanion(
      inspectionId: Value(inspectionId),
      sequence: Value(sequence),
      content: Value(content),
      signature: Value(signature),
      keyId: Value(keyId),
    );
  }

  factory Receipt.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Receipt(
      inspectionId: serializer.fromJson<String>(json['inspectionId']),
      sequence: serializer.fromJson<int>(json['sequence']),
      content: serializer.fromJson<Uint8List>(json['content']),
      signature: serializer.fromJson<Uint8List>(json['signature']),
      keyId: serializer.fromJson<String>(json['keyId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'inspectionId': serializer.toJson<String>(inspectionId),
      'sequence': serializer.toJson<int>(sequence),
      'content': serializer.toJson<Uint8List>(content),
      'signature': serializer.toJson<Uint8List>(signature),
      'keyId': serializer.toJson<String>(keyId),
    };
  }

  Receipt copyWith({
    String? inspectionId,
    int? sequence,
    Uint8List? content,
    Uint8List? signature,
    String? keyId,
  }) => Receipt(
    inspectionId: inspectionId ?? this.inspectionId,
    sequence: sequence ?? this.sequence,
    content: content ?? this.content,
    signature: signature ?? this.signature,
    keyId: keyId ?? this.keyId,
  );
  Receipt copyWithCompanion(ReceiptsCompanion data) {
    return Receipt(
      inspectionId: data.inspectionId.present
          ? data.inspectionId.value
          : this.inspectionId,
      sequence: data.sequence.present ? data.sequence.value : this.sequence,
      content: data.content.present ? data.content.value : this.content,
      signature: data.signature.present ? data.signature.value : this.signature,
      keyId: data.keyId.present ? data.keyId.value : this.keyId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Receipt(')
          ..write('inspectionId: $inspectionId, ')
          ..write('sequence: $sequence, ')
          ..write('content: $content, ')
          ..write('signature: $signature, ')
          ..write('keyId: $keyId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    inspectionId,
    sequence,
    $driftBlobEquality.hash(content),
    $driftBlobEquality.hash(signature),
    keyId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Receipt &&
          other.inspectionId == this.inspectionId &&
          other.sequence == this.sequence &&
          $driftBlobEquality.equals(other.content, this.content) &&
          $driftBlobEquality.equals(other.signature, this.signature) &&
          other.keyId == this.keyId);
}

class ReceiptsCompanion extends UpdateCompanion<Receipt> {
  final Value<String> inspectionId;
  final Value<int> sequence;
  final Value<Uint8List> content;
  final Value<Uint8List> signature;
  final Value<String> keyId;
  final Value<int> rowid;
  const ReceiptsCompanion({
    this.inspectionId = const Value.absent(),
    this.sequence = const Value.absent(),
    this.content = const Value.absent(),
    this.signature = const Value.absent(),
    this.keyId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReceiptsCompanion.insert({
    required String inspectionId,
    required int sequence,
    required Uint8List content,
    required Uint8List signature,
    required String keyId,
    this.rowid = const Value.absent(),
  }) : inspectionId = Value(inspectionId),
       sequence = Value(sequence),
       content = Value(content),
       signature = Value(signature),
       keyId = Value(keyId);
  static Insertable<Receipt> custom({
    Expression<String>? inspectionId,
    Expression<int>? sequence,
    Expression<Uint8List>? content,
    Expression<Uint8List>? signature,
    Expression<String>? keyId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (inspectionId != null) 'inspection_id': inspectionId,
      if (sequence != null) 'sequence': sequence,
      if (content != null) 'content': content,
      if (signature != null) 'signature': signature,
      if (keyId != null) 'key_id': keyId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReceiptsCompanion copyWith({
    Value<String>? inspectionId,
    Value<int>? sequence,
    Value<Uint8List>? content,
    Value<Uint8List>? signature,
    Value<String>? keyId,
    Value<int>? rowid,
  }) {
    return ReceiptsCompanion(
      inspectionId: inspectionId ?? this.inspectionId,
      sequence: sequence ?? this.sequence,
      content: content ?? this.content,
      signature: signature ?? this.signature,
      keyId: keyId ?? this.keyId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (inspectionId.present) {
      map['inspection_id'] = Variable<String>(inspectionId.value);
    }
    if (sequence.present) {
      map['sequence'] = Variable<int>(sequence.value);
    }
    if (content.present) {
      map['content'] = Variable<Uint8List>(content.value);
    }
    if (signature.present) {
      map['signature'] = Variable<Uint8List>(signature.value);
    }
    if (keyId.present) {
      map['key_id'] = Variable<String>(keyId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReceiptsCompanion(')
          ..write('inspectionId: $inspectionId, ')
          ..write('sequence: $sequence, ')
          ..write('content: $content, ')
          ..write('signature: $signature, ')
          ..write('keyId: $keyId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReviewsTable extends Reviews with TableInfo<$ReviewsTable, Review> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReviewsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _inspectionIdMeta = const VerificationMeta(
    'inspectionId',
  );
  @override
  late final GeneratedColumn<String> inspectionId = GeneratedColumn<String>(
    'inspection_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ReviewDecision, String> decision =
      GeneratedColumn<String>(
        'decision',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ReviewDecision>($ReviewsTable.$converterdecision);
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _decidedAtMeta = const VerificationMeta(
    'decidedAt',
  );
  @override
  late final GeneratedColumn<DateTime> decidedAt = GeneratedColumn<DateTime>(
    'decided_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    inspectionId,
    decision,
    reason,
    decidedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reviews';
  @override
  VerificationContext validateIntegrity(
    Insertable<Review> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('inspection_id')) {
      context.handle(
        _inspectionIdMeta,
        inspectionId.isAcceptableOrUnknown(
          data['inspection_id']!,
          _inspectionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_inspectionIdMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    }
    if (data.containsKey('decided_at')) {
      context.handle(
        _decidedAtMeta,
        decidedAt.isAcceptableOrUnknown(data['decided_at']!, _decidedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_decidedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {inspectionId};
  @override
  Review map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Review(
      inspectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}inspection_id'],
      )!,
      decision: $ReviewsTable.$converterdecision.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}decision'],
        )!,
      ),
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      ),
      decidedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}decided_at'],
      )!,
    );
  }

  @override
  $ReviewsTable createAlias(String alias) {
    return $ReviewsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ReviewDecision, String, String> $converterdecision =
      const EnumNameConverter<ReviewDecision>(ReviewDecision.values);
}

class Review extends DataClass implements Insertable<Review> {
  final String inspectionId;
  final ReviewDecision decision;
  final String? reason;
  final DateTime decidedAt;
  const Review({
    required this.inspectionId,
    required this.decision,
    this.reason,
    required this.decidedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['inspection_id'] = Variable<String>(inspectionId);
    {
      map['decision'] = Variable<String>(
        $ReviewsTable.$converterdecision.toSql(decision),
      );
    }
    if (!nullToAbsent || reason != null) {
      map['reason'] = Variable<String>(reason);
    }
    map['decided_at'] = Variable<DateTime>(decidedAt);
    return map;
  }

  ReviewsCompanion toCompanion(bool nullToAbsent) {
    return ReviewsCompanion(
      inspectionId: Value(inspectionId),
      decision: Value(decision),
      reason: reason == null && nullToAbsent
          ? const Value.absent()
          : Value(reason),
      decidedAt: Value(decidedAt),
    );
  }

  factory Review.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Review(
      inspectionId: serializer.fromJson<String>(json['inspectionId']),
      decision: $ReviewsTable.$converterdecision.fromJson(
        serializer.fromJson<String>(json['decision']),
      ),
      reason: serializer.fromJson<String?>(json['reason']),
      decidedAt: serializer.fromJson<DateTime>(json['decidedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'inspectionId': serializer.toJson<String>(inspectionId),
      'decision': serializer.toJson<String>(
        $ReviewsTable.$converterdecision.toJson(decision),
      ),
      'reason': serializer.toJson<String?>(reason),
      'decidedAt': serializer.toJson<DateTime>(decidedAt),
    };
  }

  Review copyWith({
    String? inspectionId,
    ReviewDecision? decision,
    Value<String?> reason = const Value.absent(),
    DateTime? decidedAt,
  }) => Review(
    inspectionId: inspectionId ?? this.inspectionId,
    decision: decision ?? this.decision,
    reason: reason.present ? reason.value : this.reason,
    decidedAt: decidedAt ?? this.decidedAt,
  );
  Review copyWithCompanion(ReviewsCompanion data) {
    return Review(
      inspectionId: data.inspectionId.present
          ? data.inspectionId.value
          : this.inspectionId,
      decision: data.decision.present ? data.decision.value : this.decision,
      reason: data.reason.present ? data.reason.value : this.reason,
      decidedAt: data.decidedAt.present ? data.decidedAt.value : this.decidedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Review(')
          ..write('inspectionId: $inspectionId, ')
          ..write('decision: $decision, ')
          ..write('reason: $reason, ')
          ..write('decidedAt: $decidedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(inspectionId, decision, reason, decidedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Review &&
          other.inspectionId == this.inspectionId &&
          other.decision == this.decision &&
          other.reason == this.reason &&
          other.decidedAt == this.decidedAt);
}

class ReviewsCompanion extends UpdateCompanion<Review> {
  final Value<String> inspectionId;
  final Value<ReviewDecision> decision;
  final Value<String?> reason;
  final Value<DateTime> decidedAt;
  final Value<int> rowid;
  const ReviewsCompanion({
    this.inspectionId = const Value.absent(),
    this.decision = const Value.absent(),
    this.reason = const Value.absent(),
    this.decidedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReviewsCompanion.insert({
    required String inspectionId,
    required ReviewDecision decision,
    this.reason = const Value.absent(),
    required DateTime decidedAt,
    this.rowid = const Value.absent(),
  }) : inspectionId = Value(inspectionId),
       decision = Value(decision),
       decidedAt = Value(decidedAt);
  static Insertable<Review> custom({
    Expression<String>? inspectionId,
    Expression<String>? decision,
    Expression<String>? reason,
    Expression<DateTime>? decidedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (inspectionId != null) 'inspection_id': inspectionId,
      if (decision != null) 'decision': decision,
      if (reason != null) 'reason': reason,
      if (decidedAt != null) 'decided_at': decidedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReviewsCompanion copyWith({
    Value<String>? inspectionId,
    Value<ReviewDecision>? decision,
    Value<String?>? reason,
    Value<DateTime>? decidedAt,
    Value<int>? rowid,
  }) {
    return ReviewsCompanion(
      inspectionId: inspectionId ?? this.inspectionId,
      decision: decision ?? this.decision,
      reason: reason ?? this.reason,
      decidedAt: decidedAt ?? this.decidedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (inspectionId.present) {
      map['inspection_id'] = Variable<String>(inspectionId.value);
    }
    if (decision.present) {
      map['decision'] = Variable<String>(
        $ReviewsTable.$converterdecision.toSql(decision.value),
      );
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (decidedAt.present) {
      map['decided_at'] = Variable<DateTime>(decidedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReviewsCompanion(')
          ..write('inspectionId: $inspectionId, ')
          ..write('decision: $decision, ')
          ..write('reason: $reason, ')
          ..write('decidedAt: $decidedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DownloadsTable extends Downloads
    with TableInfo<$DownloadsTable, Download> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DownloadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _technicianIdMeta = const VerificationMeta(
    'technicianId',
  );
  @override
  late final GeneratedColumn<String> technicianId = GeneratedColumn<String>(
    'technician_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<String> version = GeneratedColumn<String>(
    'version',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [technicianId, completedAt, version];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'downloads';
  @override
  VerificationContext validateIntegrity(
    Insertable<Download> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('technician_id')) {
      context.handle(
        _technicianIdMeta,
        technicianId.isAcceptableOrUnknown(
          data['technician_id']!,
          _technicianIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_technicianIdMeta);
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_completedAtMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {technicianId};
  @override
  Download map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Download(
      technicianId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}technician_id'],
      )!,
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}version'],
      ),
    );
  }

  @override
  $DownloadsTable createAlias(String alias) {
    return $DownloadsTable(attachedDatabase, alias);
  }
}

class Download extends DataClass implements Insertable<Download> {
  final String technicianId;
  final DateTime completedAt;
  final String? version;
  const Download({
    required this.technicianId,
    required this.completedAt,
    this.version,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['technician_id'] = Variable<String>(technicianId);
    map['completed_at'] = Variable<DateTime>(completedAt);
    if (!nullToAbsent || version != null) {
      map['version'] = Variable<String>(version);
    }
    return map;
  }

  DownloadsCompanion toCompanion(bool nullToAbsent) {
    return DownloadsCompanion(
      technicianId: Value(technicianId),
      completedAt: Value(completedAt),
      version: version == null && nullToAbsent
          ? const Value.absent()
          : Value(version),
    );
  }

  factory Download.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Download(
      technicianId: serializer.fromJson<String>(json['technicianId']),
      completedAt: serializer.fromJson<DateTime>(json['completedAt']),
      version: serializer.fromJson<String?>(json['version']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'technicianId': serializer.toJson<String>(technicianId),
      'completedAt': serializer.toJson<DateTime>(completedAt),
      'version': serializer.toJson<String?>(version),
    };
  }

  Download copyWith({
    String? technicianId,
    DateTime? completedAt,
    Value<String?> version = const Value.absent(),
  }) => Download(
    technicianId: technicianId ?? this.technicianId,
    completedAt: completedAt ?? this.completedAt,
    version: version.present ? version.value : this.version,
  );
  Download copyWithCompanion(DownloadsCompanion data) {
    return Download(
      technicianId: data.technicianId.present
          ? data.technicianId.value
          : this.technicianId,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
      version: data.version.present ? data.version.value : this.version,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Download(')
          ..write('technicianId: $technicianId, ')
          ..write('completedAt: $completedAt, ')
          ..write('version: $version')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(technicianId, completedAt, version);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Download &&
          other.technicianId == this.technicianId &&
          other.completedAt == this.completedAt &&
          other.version == this.version);
}

class DownloadsCompanion extends UpdateCompanion<Download> {
  final Value<String> technicianId;
  final Value<DateTime> completedAt;
  final Value<String?> version;
  final Value<int> rowid;
  const DownloadsCompanion({
    this.technicianId = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DownloadsCompanion.insert({
    required String technicianId,
    required DateTime completedAt,
    this.version = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : technicianId = Value(technicianId),
       completedAt = Value(completedAt);
  static Insertable<Download> custom({
    Expression<String>? technicianId,
    Expression<DateTime>? completedAt,
    Expression<String>? version,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (technicianId != null) 'technician_id': technicianId,
      if (completedAt != null) 'completed_at': completedAt,
      if (version != null) 'version': version,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DownloadsCompanion copyWith({
    Value<String>? technicianId,
    Value<DateTime>? completedAt,
    Value<String?>? version,
    Value<int>? rowid,
  }) {
    return DownloadsCompanion(
      technicianId: technicianId ?? this.technicianId,
      completedAt: completedAt ?? this.completedAt,
      version: version ?? this.version,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (technicianId.present) {
      map['technician_id'] = Variable<String>(technicianId.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<String>(version.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DownloadsCompanion(')
          ..write('technicianId: $technicianId, ')
          ..write('completedAt: $completedAt, ')
          ..write('version: $version, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$PhoneDatabase extends GeneratedDatabase {
  _$PhoneDatabase(QueryExecutor e) : super(e);
  $PhoneDatabaseManager get managers => $PhoneDatabaseManager(this);
  late final $SavedProfilesTable savedProfiles = $SavedProfilesTable(this);
  late final $SitesTable sites = $SitesTable(this);
  late final $EquipmentTableTable equipmentTable = $EquipmentTableTable(this);
  late final $ChecklistVersionsTable checklistVersions =
      $ChecklistVersionsTable(this);
  late final $ChecklistItemsTable checklistItems = $ChecklistItemsTable(this);
  late final $AssignmentsTable assignments = $AssignmentsTable(this);
  late final $InspectionsTable inspections = $InspectionsTable(this);
  late final $AnswersTable answers = $AnswersTable(this);
  late final $EvidenceFilesTable evidenceFiles = $EvidenceFilesTable(this);
  late final $EvidenceContentsTable evidenceContents = $EvidenceContentsTable(
    this,
  );
  late final $ReceiptsTable receipts = $ReceiptsTable(this);
  late final $ReviewsTable reviews = $ReviewsTable(this);
  late final $DownloadsTable downloads = $DownloadsTable(this);
  late final Index filesOfInspection = Index(
    'files_of_inspection',
    'CREATE INDEX files_of_inspection ON evidence_files (inspection_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    savedProfiles,
    sites,
    equipmentTable,
    checklistVersions,
    checklistItems,
    assignments,
    inspections,
    answers,
    evidenceFiles,
    evidenceContents,
    receipts,
    reviews,
    downloads,
    filesOfInspection,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'checklist_versions',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('checklist_items', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'inspections',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('answers', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'inspections',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('evidence_files', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'evidence_files',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('evidence_contents', kind: UpdateKind.delete)],
    ),
  ]);
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$SavedProfilesTableCreateCompanionBuilder =
    SavedProfilesCompanion Function({
      required String id,
      required String displayName,
      required Role role,
      Value<int> rowid,
    });
typedef $$SavedProfilesTableUpdateCompanionBuilder =
    SavedProfilesCompanion Function({
      Value<String> id,
      Value<String> displayName,
      Value<Role> role,
      Value<int> rowid,
    });

class $$SavedProfilesTableFilterComposer
    extends Composer<_$PhoneDatabase, $SavedProfilesTable> {
  $$SavedProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<Role, Role, String> get role =>
      $composableBuilder(
        column: $table.role,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );
}

class $$SavedProfilesTableOrderingComposer
    extends Composer<_$PhoneDatabase, $SavedProfilesTable> {
  $$SavedProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SavedProfilesTableAnnotationComposer
    extends Composer<_$PhoneDatabase, $SavedProfilesTable> {
  $$SavedProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<Role, String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);
}

class $$SavedProfilesTableTableManager
    extends
        RootTableManager<
          _$PhoneDatabase,
          $SavedProfilesTable,
          SavedProfile,
          $$SavedProfilesTableFilterComposer,
          $$SavedProfilesTableOrderingComposer,
          $$SavedProfilesTableAnnotationComposer,
          $$SavedProfilesTableCreateCompanionBuilder,
          $$SavedProfilesTableUpdateCompanionBuilder,
          (
            SavedProfile,
            BaseReferences<_$PhoneDatabase, $SavedProfilesTable, SavedProfile>,
          ),
          SavedProfile,
          PrefetchHooks Function()
        > {
  $$SavedProfilesTableTableManager(
    _$PhoneDatabase db,
    $SavedProfilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SavedProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SavedProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SavedProfilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> displayName = const Value.absent(),
                Value<Role> role = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavedProfilesCompanion(
                id: id,
                displayName: displayName,
                role: role,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String displayName,
                required Role role,
                Value<int> rowid = const Value.absent(),
              }) => SavedProfilesCompanion.insert(
                id: id,
                displayName: displayName,
                role: role,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SavedProfilesTable, SavedProfile>(table),
                  BaseReferences<
                    _$PhoneDatabase,
                    $SavedProfilesTable,
                    SavedProfile
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SavedProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDatabase,
      $SavedProfilesTable,
      SavedProfile,
      $$SavedProfilesTableFilterComposer,
      $$SavedProfilesTableOrderingComposer,
      $$SavedProfilesTableAnnotationComposer,
      $$SavedProfilesTableCreateCompanionBuilder,
      $$SavedProfilesTableUpdateCompanionBuilder,
      (
        SavedProfile,
        BaseReferences<_$PhoneDatabase, $SavedProfilesTable, SavedProfile>,
      ),
      SavedProfile,
      PrefetchHooks Function()
    >;
typedef $$SitesTableCreateCompanionBuilder = SitesCompanion Function({
  required String id,
  required String name,
  required String address,
  Value<int> rowid,
});
typedef $$SitesTableUpdateCompanionBuilder = SitesCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> address,
  Value<int> rowid,
});

final class $$SitesTableReferences
    extends BaseReferences<_$PhoneDatabase, $SitesTable, Site> {
  $$SitesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$EquipmentTableTable, List<Equipment>>
  _equipmentTableRefsTable(_$PhoneDatabase db) => MultiTypedResultKey.fromTable(
    db.equipmentTable,
    aliasName: 'sites__id__equipment__site_id',
  );

  $$EquipmentTableTableProcessedTableManager get equipmentTableRefs {
    final manager = $$EquipmentTableTableTableManager(
      $_db,
      $_db.equipmentTable,
    ).filter((f) => f.siteId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_equipmentTableRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SitesTableFilterComposer
    extends Composer<_$PhoneDatabase, $SitesTable> {
  $$SitesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> equipmentTableRefs(
    Expression<bool> Function($$EquipmentTableTableFilterComposer f) f,
  ) {
    final $$EquipmentTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.equipmentTable,
      getReferencedColumn: (t) => t.siteId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EquipmentTableTableFilterComposer(
            $db: $db,
            $table: $db.equipmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SitesTableOrderingComposer
    extends Composer<_$PhoneDatabase, $SitesTable> {
  $$SitesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SitesTableAnnotationComposer
    extends Composer<_$PhoneDatabase, $SitesTable> {
  $$SitesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get address =>
      $composableBuilder(column: $table.address, builder: (column) => column);

  Expression<T> equipmentTableRefs<T extends Object>(
    Expression<T> Function($$EquipmentTableTableAnnotationComposer a) f,
  ) {
    final $$EquipmentTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.equipmentTable,
      getReferencedColumn: (t) => t.siteId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EquipmentTableTableAnnotationComposer(
            $db: $db,
            $table: $db.equipmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SitesTableTableManager
    extends
        RootTableManager<
          _$PhoneDatabase,
          $SitesTable,
          Site,
          $$SitesTableFilterComposer,
          $$SitesTableOrderingComposer,
          $$SitesTableAnnotationComposer,
          $$SitesTableCreateCompanionBuilder,
          $$SitesTableUpdateCompanionBuilder,
          (Site, $$SitesTableReferences),
          Site,
          PrefetchHooks Function({bool equipmentTableRefs})
        > {
  $$SitesTableTableManager(_$PhoneDatabase db, $SitesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SitesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SitesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SitesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> address = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SitesCompanion(
                id: id,
                name: name,
                address: address,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String address,
                Value<int> rowid = const Value.absent(),
              }) => SitesCompanion.insert(
                id: id,
                name: name,
                address: address,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SitesTable, Site>(table),
                  $$SitesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({equipmentTableRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (equipmentTableRefs) db.equipmentTable,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (equipmentTableRefs)
                    await $_getPrefetchedDataByColumns<
                      Site,
                      $SitesTable,
                      Equipment,
                      $EquipmentTableTable
                    >(
                      currentTable: table,
                      referencedTable: $$SitesTableReferences
                          ._equipmentTableRefsTable(db),
                      managerFromTypedResult: (p0) => $$SitesTableReferences(
                        db,
                        table,
                        p0,
                      ).equipmentTableRefs,
                      currentColumn: 'id',
                      referencedColumn: 'site_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$SitesTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDatabase,
      $SitesTable,
      Site,
      $$SitesTableFilterComposer,
      $$SitesTableOrderingComposer,
      $$SitesTableAnnotationComposer,
      $$SitesTableCreateCompanionBuilder,
      $$SitesTableUpdateCompanionBuilder,
      (Site, $$SitesTableReferences),
      Site,
      PrefetchHooks Function({bool equipmentTableRefs})
    >;
typedef $$EquipmentTableTableCreateCompanionBuilder =
    EquipmentTableCompanion Function({
      required String id,
      required String code,
      required String name,
      required String siteId,
      required String checklistId,
      required bool available,
      Value<int> rowid,
    });
typedef $$EquipmentTableTableUpdateCompanionBuilder =
    EquipmentTableCompanion Function({
      Value<String> id,
      Value<String> code,
      Value<String> name,
      Value<String> siteId,
      Value<String> checklistId,
      Value<bool> available,
      Value<int> rowid,
    });

final class $$EquipmentTableTableReferences
    extends BaseReferences<_$PhoneDatabase, $EquipmentTableTable, Equipment> {
  $$EquipmentTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $SitesTable _siteIdTable(_$PhoneDatabase db) =>
      db.sites.createAlias('equipment__site_id__sites__id');

  $$SitesTableProcessedTableManager get siteId {
    final $_column = $_itemColumn<String>('site_id')!;

    final manager = $$SitesTableTableManager(
      $_db,
      $_db.sites,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_siteIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$AssignmentsTable, List<Assignment>>
  _assignmentsRefsTable(_$PhoneDatabase db) => MultiTypedResultKey.fromTable(
    db.assignments,
    aliasName: 'equipment__id__assignments__equipment_id',
  );

  $$AssignmentsTableProcessedTableManager get assignmentsRefs {
    final manager = $$AssignmentsTableTableManager(
      $_db,
      $_db.assignments,
    ).filter((f) => f.equipmentId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_assignmentsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$InspectionsTable, List<Inspection>>
  _inspectionsRefsTable(_$PhoneDatabase db) => MultiTypedResultKey.fromTable(
    db.inspections,
    aliasName: 'equipment__id__inspections__equipment_id',
  );

  $$InspectionsTableProcessedTableManager get inspectionsRefs {
    final manager = $$InspectionsTableTableManager(
      $_db,
      $_db.inspections,
    ).filter((f) => f.equipmentId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_inspectionsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$EquipmentTableTableFilterComposer
    extends Composer<_$PhoneDatabase, $EquipmentTableTable> {
  $$EquipmentTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get checklistId => $composableBuilder(
    column: $table.checklistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get available => $composableBuilder(
    column: $table.available,
    builder: (column) => ColumnFilters(column),
  );

  $$SitesTableFilterComposer get siteId {
    final $$SitesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.siteId,
      referencedTable: $db.sites,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SitesTableFilterComposer(
            $db: $db,
            $table: $db.sites,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> assignmentsRefs(
    Expression<bool> Function($$AssignmentsTableFilterComposer f) f,
  ) {
    final $$AssignmentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.assignments,
      getReferencedColumn: (t) => t.equipmentId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AssignmentsTableFilterComposer(
            $db: $db,
            $table: $db.assignments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> inspectionsRefs(
    Expression<bool> Function($$InspectionsTableFilterComposer f) f,
  ) {
    final $$InspectionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.inspections,
      getReferencedColumn: (t) => t.equipmentId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$InspectionsTableFilterComposer(
            $db: $db,
            $table: $db.inspections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$EquipmentTableTableOrderingComposer
    extends Composer<_$PhoneDatabase, $EquipmentTableTable> {
  $$EquipmentTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get checklistId => $composableBuilder(
    column: $table.checklistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get available => $composableBuilder(
    column: $table.available,
    builder: (column) => ColumnOrderings(column),
  );

  $$SitesTableOrderingComposer get siteId {
    final $$SitesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.siteId,
      referencedTable: $db.sites,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SitesTableOrderingComposer(
            $db: $db,
            $table: $db.sites,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$EquipmentTableTableAnnotationComposer
    extends Composer<_$PhoneDatabase, $EquipmentTableTable> {
  $$EquipmentTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get checklistId => $composableBuilder(
    column: $table.checklistId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get available =>
      $composableBuilder(column: $table.available, builder: (column) => column);

  $$SitesTableAnnotationComposer get siteId {
    final $$SitesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.siteId,
      referencedTable: $db.sites,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SitesTableAnnotationComposer(
            $db: $db,
            $table: $db.sites,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> assignmentsRefs<T extends Object>(
    Expression<T> Function($$AssignmentsTableAnnotationComposer a) f,
  ) {
    final $$AssignmentsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.assignments,
      getReferencedColumn: (t) => t.equipmentId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AssignmentsTableAnnotationComposer(
            $db: $db,
            $table: $db.assignments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> inspectionsRefs<T extends Object>(
    Expression<T> Function($$InspectionsTableAnnotationComposer a) f,
  ) {
    final $$InspectionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.inspections,
      getReferencedColumn: (t) => t.equipmentId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$InspectionsTableAnnotationComposer(
            $db: $db,
            $table: $db.inspections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$EquipmentTableTableTableManager
    extends
        RootTableManager<
          _$PhoneDatabase,
          $EquipmentTableTable,
          Equipment,
          $$EquipmentTableTableFilterComposer,
          $$EquipmentTableTableOrderingComposer,
          $$EquipmentTableTableAnnotationComposer,
          $$EquipmentTableTableCreateCompanionBuilder,
          $$EquipmentTableTableUpdateCompanionBuilder,
          (Equipment, $$EquipmentTableTableReferences),
          Equipment,
          PrefetchHooks Function({
            bool siteId,
            bool assignmentsRefs,
            bool inspectionsRefs,
          })
        > {
  $$EquipmentTableTableTableManager(
    _$PhoneDatabase db,
    $EquipmentTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EquipmentTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EquipmentTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EquipmentTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> siteId = const Value.absent(),
                Value<String> checklistId = const Value.absent(),
                Value<bool> available = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EquipmentTableCompanion(
                id: id,
                code: code,
                name: name,
                siteId: siteId,
                checklistId: checklistId,
                available: available,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String code,
                required String name,
                required String siteId,
                required String checklistId,
                required bool available,
                Value<int> rowid = const Value.absent(),
              }) => EquipmentTableCompanion.insert(
                id: id,
                code: code,
                name: name,
                siteId: siteId,
                checklistId: checklistId,
                available: available,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EquipmentTableTable, Equipment>(table),
                  $$EquipmentTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                siteId = false,
                assignmentsRefs = false,
                inspectionsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (assignmentsRefs) db.assignments,
                    if (inspectionsRefs) db.inspections,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (siteId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.siteId,
                            referencedTable: $$EquipmentTableTableReferences
                                ._siteIdTable(db),
                            referencedColumn: $$EquipmentTableTableReferences
                                ._siteIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (assignmentsRefs)
                        await $_getPrefetchedDataByColumns<
                          Equipment,
                          $EquipmentTableTable,
                          Assignment,
                          $AssignmentsTable
                        >(
                          currentTable: table,
                          referencedTable: $$EquipmentTableTableReferences
                              ._assignmentsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$EquipmentTableTableReferences(
                                db,
                                table,
                                p0,
                              ).assignmentsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'equipment_id',
                          typedResults: items,
                        ),
                      if (inspectionsRefs)
                        await $_getPrefetchedDataByColumns<
                          Equipment,
                          $EquipmentTableTable,
                          Inspection,
                          $InspectionsTable
                        >(
                          currentTable: table,
                          referencedTable: $$EquipmentTableTableReferences
                              ._inspectionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$EquipmentTableTableReferences(
                                db,
                                table,
                                p0,
                              ).inspectionsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'equipment_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$EquipmentTableTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDatabase,
      $EquipmentTableTable,
      Equipment,
      $$EquipmentTableTableFilterComposer,
      $$EquipmentTableTableOrderingComposer,
      $$EquipmentTableTableAnnotationComposer,
      $$EquipmentTableTableCreateCompanionBuilder,
      $$EquipmentTableTableUpdateCompanionBuilder,
      (Equipment, $$EquipmentTableTableReferences),
      Equipment,
      PrefetchHooks Function({
        bool siteId,
        bool assignmentsRefs,
        bool inspectionsRefs,
      })
    >;
typedef $$ChecklistVersionsTableCreateCompanionBuilder =
    ChecklistVersionsCompanion Function({
      required String id,
      required String checklistId,
      required String name,
      required int number,
      required bool current,
      Value<int> rowid,
    });
typedef $$ChecklistVersionsTableUpdateCompanionBuilder =
    ChecklistVersionsCompanion Function({
      Value<String> id,
      Value<String> checklistId,
      Value<String> name,
      Value<int> number,
      Value<bool> current,
      Value<int> rowid,
    });

final class $$ChecklistVersionsTableReferences
    extends
        BaseReferences<
          _$PhoneDatabase,
          $ChecklistVersionsTable,
          ChecklistVersion
        > {
  $$ChecklistVersionsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$ChecklistItemsTable, List<ChecklistItem>>
  _checklistItemsRefsTable(_$PhoneDatabase db) => MultiTypedResultKey.fromTable(
    db.checklistItems,
    aliasName: 'checklist_versions__id__checklist_items__version_id',
  );

  $$ChecklistItemsTableProcessedTableManager get checklistItemsRefs {
    final manager = $$ChecklistItemsTableTableManager(
      $_db,
      $_db.checklistItems,
    ).filter((f) => f.versionId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_checklistItemsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$InspectionsTable, List<Inspection>>
  _inspectionsRefsTable(_$PhoneDatabase db) => MultiTypedResultKey.fromTable(
    db.inspections,
    aliasName: 'checklist_versions__id__inspections__version_id',
  );

  $$InspectionsTableProcessedTableManager get inspectionsRefs {
    final manager = $$InspectionsTableTableManager(
      $_db,
      $_db.inspections,
    ).filter((f) => f.versionId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_inspectionsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ChecklistVersionsTableFilterComposer
    extends Composer<_$PhoneDatabase, $ChecklistVersionsTable> {
  $$ChecklistVersionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get checklistId => $composableBuilder(
    column: $table.checklistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get number => $composableBuilder(
    column: $table.number,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get current => $composableBuilder(
    column: $table.current,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> checklistItemsRefs(
    Expression<bool> Function($$ChecklistItemsTableFilterComposer f) f,
  ) {
    final $$ChecklistItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.checklistItems,
      getReferencedColumn: (t) => t.versionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChecklistItemsTableFilterComposer(
            $db: $db,
            $table: $db.checklistItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> inspectionsRefs(
    Expression<bool> Function($$InspectionsTableFilterComposer f) f,
  ) {
    final $$InspectionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.inspections,
      getReferencedColumn: (t) => t.versionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$InspectionsTableFilterComposer(
            $db: $db,
            $table: $db.inspections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ChecklistVersionsTableOrderingComposer
    extends Composer<_$PhoneDatabase, $ChecklistVersionsTable> {
  $$ChecklistVersionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get checklistId => $composableBuilder(
    column: $table.checklistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get number => $composableBuilder(
    column: $table.number,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get current => $composableBuilder(
    column: $table.current,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ChecklistVersionsTableAnnotationComposer
    extends Composer<_$PhoneDatabase, $ChecklistVersionsTable> {
  $$ChecklistVersionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get checklistId => $composableBuilder(
    column: $table.checklistId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get number =>
      $composableBuilder(column: $table.number, builder: (column) => column);

  GeneratedColumn<bool> get current =>
      $composableBuilder(column: $table.current, builder: (column) => column);

  Expression<T> checklistItemsRefs<T extends Object>(
    Expression<T> Function($$ChecklistItemsTableAnnotationComposer a) f,
  ) {
    final $$ChecklistItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.checklistItems,
      getReferencedColumn: (t) => t.versionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChecklistItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.checklistItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> inspectionsRefs<T extends Object>(
    Expression<T> Function($$InspectionsTableAnnotationComposer a) f,
  ) {
    final $$InspectionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.inspections,
      getReferencedColumn: (t) => t.versionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$InspectionsTableAnnotationComposer(
            $db: $db,
            $table: $db.inspections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ChecklistVersionsTableTableManager
    extends
        RootTableManager<
          _$PhoneDatabase,
          $ChecklistVersionsTable,
          ChecklistVersion,
          $$ChecklistVersionsTableFilterComposer,
          $$ChecklistVersionsTableOrderingComposer,
          $$ChecklistVersionsTableAnnotationComposer,
          $$ChecklistVersionsTableCreateCompanionBuilder,
          $$ChecklistVersionsTableUpdateCompanionBuilder,
          (ChecklistVersion, $$ChecklistVersionsTableReferences),
          ChecklistVersion,
          PrefetchHooks Function({
            bool checklistItemsRefs,
            bool inspectionsRefs,
          })
        > {
  $$ChecklistVersionsTableTableManager(
    _$PhoneDatabase db,
    $ChecklistVersionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChecklistVersionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChecklistVersionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChecklistVersionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> checklistId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> number = const Value.absent(),
                Value<bool> current = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChecklistVersionsCompanion(
                id: id,
                checklistId: checklistId,
                name: name,
                number: number,
                current: current,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String checklistId,
                required String name,
                required int number,
                required bool current,
                Value<int> rowid = const Value.absent(),
              }) => ChecklistVersionsCompanion.insert(
                id: id,
                checklistId: checklistId,
                name: name,
                number: number,
                current: current,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChecklistVersionsTable, ChecklistVersion>(table),
                  $$ChecklistVersionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({checklistItemsRefs = false, inspectionsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (checklistItemsRefs) db.checklistItems,
                    if (inspectionsRefs) db.inspections,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (checklistItemsRefs)
                        await $_getPrefetchedDataByColumns<
                          ChecklistVersion,
                          $ChecklistVersionsTable,
                          ChecklistItem,
                          $ChecklistItemsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ChecklistVersionsTableReferences
                              ._checklistItemsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ChecklistVersionsTableReferences(
                                db,
                                table,
                                p0,
                              ).checklistItemsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'version_id',
                          typedResults: items,
                        ),
                      if (inspectionsRefs)
                        await $_getPrefetchedDataByColumns<
                          ChecklistVersion,
                          $ChecklistVersionsTable,
                          Inspection,
                          $InspectionsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ChecklistVersionsTableReferences
                              ._inspectionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ChecklistVersionsTableReferences(
                                db,
                                table,
                                p0,
                              ).inspectionsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'version_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ChecklistVersionsTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDatabase,
      $ChecklistVersionsTable,
      ChecklistVersion,
      $$ChecklistVersionsTableFilterComposer,
      $$ChecklistVersionsTableOrderingComposer,
      $$ChecklistVersionsTableAnnotationComposer,
      $$ChecklistVersionsTableCreateCompanionBuilder,
      $$ChecklistVersionsTableUpdateCompanionBuilder,
      (ChecklistVersion, $$ChecklistVersionsTableReferences),
      ChecklistVersion,
      PrefetchHooks Function({bool checklistItemsRefs, bool inspectionsRefs})
    >;
typedef $$ChecklistItemsTableCreateCompanionBuilder =
    ChecklistItemsCompanion Function({
      required String id,
      required String versionId,
      required int position,
      required String prompt,
      required ItemKind kind,
      required bool required,
      Value<double?> minimum,
      Value<double?> maximum,
      Value<String?> unit,
      required bool photoOnFailure,
      required bool critical,
      Value<int> rowid,
    });
typedef $$ChecklistItemsTableUpdateCompanionBuilder =
    ChecklistItemsCompanion Function({
      Value<String> id,
      Value<String> versionId,
      Value<int> position,
      Value<String> prompt,
      Value<ItemKind> kind,
      Value<bool> required,
      Value<double?> minimum,
      Value<double?> maximum,
      Value<String?> unit,
      Value<bool> photoOnFailure,
      Value<bool> critical,
      Value<int> rowid,
    });

final class $$ChecklistItemsTableReferences
    extends
        BaseReferences<_$PhoneDatabase, $ChecklistItemsTable, ChecklistItem> {
  $$ChecklistItemsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ChecklistVersionsTable _versionIdTable(_$PhoneDatabase db) => db
      .checklistVersions
      .createAlias('checklist_items__version_id__checklist_versions__id');

  $$ChecklistVersionsTableProcessedTableManager get versionId {
    final $_column = $_itemColumn<String>('version_id')!;

    final manager = $$ChecklistVersionsTableTableManager(
      $_db,
      $_db.checklistVersions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_versionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$AnswersTable, List<Answer>> _answersRefsTable(
    _$PhoneDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.answers,
    aliasName: 'checklist_items__id__answers__item_id',
  );

  $$AnswersTableProcessedTableManager get answersRefs {
    final manager = $$AnswersTableTableManager(
      $_db,
      $_db.answers,
    ).filter((f) => f.itemId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_answersRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ChecklistItemsTableFilterComposer
    extends Composer<_$PhoneDatabase, $ChecklistItemsTable> {
  $$ChecklistItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get prompt => $composableBuilder(
    column: $table.prompt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ItemKind, ItemKind, String> get kind =>
      $composableBuilder(
        column: $table.kind,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get required => $composableBuilder(
    column: $table.required,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get minimum => $composableBuilder(
    column: $table.minimum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get maximum => $composableBuilder(
    column: $table.maximum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get photoOnFailure => $composableBuilder(
    column: $table.photoOnFailure,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get critical => $composableBuilder(
    column: $table.critical,
    builder: (column) => ColumnFilters(column),
  );

  $$ChecklistVersionsTableFilterComposer get versionId {
    final $$ChecklistVersionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.versionId,
      referencedTable: $db.checklistVersions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChecklistVersionsTableFilterComposer(
            $db: $db,
            $table: $db.checklistVersions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> answersRefs(
    Expression<bool> Function($$AnswersTableFilterComposer f) f,
  ) {
    final $$AnswersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.answers,
      getReferencedColumn: (t) => t.itemId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AnswersTableFilterComposer(
            $db: $db,
            $table: $db.answers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ChecklistItemsTableOrderingComposer
    extends Composer<_$PhoneDatabase, $ChecklistItemsTable> {
  $$ChecklistItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get prompt => $composableBuilder(
    column: $table.prompt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get required => $composableBuilder(
    column: $table.required,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get minimum => $composableBuilder(
    column: $table.minimum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get maximum => $composableBuilder(
    column: $table.maximum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get photoOnFailure => $composableBuilder(
    column: $table.photoOnFailure,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get critical => $composableBuilder(
    column: $table.critical,
    builder: (column) => ColumnOrderings(column),
  );

  $$ChecklistVersionsTableOrderingComposer get versionId {
    final $$ChecklistVersionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.versionId,
      referencedTable: $db.checklistVersions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChecklistVersionsTableOrderingComposer(
            $db: $db,
            $table: $db.checklistVersions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChecklistItemsTableAnnotationComposer
    extends Composer<_$PhoneDatabase, $ChecklistItemsTable> {
  $$ChecklistItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get prompt =>
      $composableBuilder(column: $table.prompt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ItemKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<bool> get required =>
      $composableBuilder(column: $table.required, builder: (column) => column);

  GeneratedColumn<double> get minimum =>
      $composableBuilder(column: $table.minimum, builder: (column) => column);

  GeneratedColumn<double> get maximum =>
      $composableBuilder(column: $table.maximum, builder: (column) => column);

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<bool> get photoOnFailure => $composableBuilder(
    column: $table.photoOnFailure,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get critical =>
      $composableBuilder(column: $table.critical, builder: (column) => column);

  $$ChecklistVersionsTableAnnotationComposer get versionId {
    final $$ChecklistVersionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.versionId,
          referencedTable: $db.checklistVersions,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ChecklistVersionsTableAnnotationComposer(
                $db: $db,
                $table: $db.checklistVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  Expression<T> answersRefs<T extends Object>(
    Expression<T> Function($$AnswersTableAnnotationComposer a) f,
  ) {
    final $$AnswersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.answers,
      getReferencedColumn: (t) => t.itemId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AnswersTableAnnotationComposer(
            $db: $db,
            $table: $db.answers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ChecklistItemsTableTableManager
    extends
        RootTableManager<
          _$PhoneDatabase,
          $ChecklistItemsTable,
          ChecklistItem,
          $$ChecklistItemsTableFilterComposer,
          $$ChecklistItemsTableOrderingComposer,
          $$ChecklistItemsTableAnnotationComposer,
          $$ChecklistItemsTableCreateCompanionBuilder,
          $$ChecklistItemsTableUpdateCompanionBuilder,
          (ChecklistItem, $$ChecklistItemsTableReferences),
          ChecklistItem,
          PrefetchHooks Function({bool versionId, bool answersRefs})
        > {
  $$ChecklistItemsTableTableManager(
    _$PhoneDatabase db,
    $ChecklistItemsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChecklistItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChecklistItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChecklistItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> versionId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> prompt = const Value.absent(),
                Value<ItemKind> kind = const Value.absent(),
                Value<bool> required = const Value.absent(),
                Value<double?> minimum = const Value.absent(),
                Value<double?> maximum = const Value.absent(),
                Value<String?> unit = const Value.absent(),
                Value<bool> photoOnFailure = const Value.absent(),
                Value<bool> critical = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChecklistItemsCompanion(
                id: id,
                versionId: versionId,
                position: position,
                prompt: prompt,
                kind: kind,
                required: required,
                minimum: minimum,
                maximum: maximum,
                unit: unit,
                photoOnFailure: photoOnFailure,
                critical: critical,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String versionId,
                required int position,
                required String prompt,
                required ItemKind kind,
                required bool required,
                Value<double?> minimum = const Value.absent(),
                Value<double?> maximum = const Value.absent(),
                Value<String?> unit = const Value.absent(),
                required bool photoOnFailure,
                required bool critical,
                Value<int> rowid = const Value.absent(),
              }) => ChecklistItemsCompanion.insert(
                id: id,
                versionId: versionId,
                position: position,
                prompt: prompt,
                kind: kind,
                required: required,
                minimum: minimum,
                maximum: maximum,
                unit: unit,
                photoOnFailure: photoOnFailure,
                critical: critical,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChecklistItemsTable, ChecklistItem>(table),
                  $$ChecklistItemsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({versionId = false, answersRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (answersRefs) db.answers],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (versionId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.versionId,
                        referencedTable: $$ChecklistItemsTableReferences
                            ._versionIdTable(db),
                        referencedColumn: $$ChecklistItemsTableReferences
                            ._versionIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (answersRefs)
                    await $_getPrefetchedDataByColumns<
                      ChecklistItem,
                      $ChecklistItemsTable,
                      Answer,
                      $AnswersTable
                    >(
                      currentTable: table,
                      referencedTable: $$ChecklistItemsTableReferences
                          ._answersRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$ChecklistItemsTableReferences(
                            db,
                            table,
                            p0,
                          ).answersRefs,
                      currentColumn: 'id',
                      referencedColumn: 'item_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ChecklistItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDatabase,
      $ChecklistItemsTable,
      ChecklistItem,
      $$ChecklistItemsTableFilterComposer,
      $$ChecklistItemsTableOrderingComposer,
      $$ChecklistItemsTableAnnotationComposer,
      $$ChecklistItemsTableCreateCompanionBuilder,
      $$ChecklistItemsTableUpdateCompanionBuilder,
      (ChecklistItem, $$ChecklistItemsTableReferences),
      ChecklistItem,
      PrefetchHooks Function({bool versionId, bool answersRefs})
    >;
typedef $$AssignmentsTableCreateCompanionBuilder =
    AssignmentsCompanion Function({
      required String id,
      required String equipmentId,
      required String technicianId,
      required String dueOn,
      Value<String?> correctionOf,
      Value<String?> reason,
      Value<int> rowid,
    });
typedef $$AssignmentsTableUpdateCompanionBuilder =
    AssignmentsCompanion Function({
      Value<String> id,
      Value<String> equipmentId,
      Value<String> technicianId,
      Value<String> dueOn,
      Value<String?> correctionOf,
      Value<String?> reason,
      Value<int> rowid,
    });

final class $$AssignmentsTableReferences
    extends BaseReferences<_$PhoneDatabase, $AssignmentsTable, Assignment> {
  $$AssignmentsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $EquipmentTableTable _equipmentIdTable(_$PhoneDatabase db) =>
      db.equipmentTable.createAlias('assignments__equipment_id__equipment__id');

  $$EquipmentTableTableProcessedTableManager get equipmentId {
    final $_column = $_itemColumn<String>('equipment_id')!;

    final manager = $$EquipmentTableTableTableManager(
      $_db,
      $_db.equipmentTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_equipmentIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$AssignmentsTableFilterComposer
    extends Composer<_$PhoneDatabase, $AssignmentsTable> {
  $$AssignmentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dueOn => $composableBuilder(
    column: $table.dueOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get correctionOf => $composableBuilder(
    column: $table.correctionOf,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  $$EquipmentTableTableFilterComposer get equipmentId {
    final $$EquipmentTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.equipmentId,
      referencedTable: $db.equipmentTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EquipmentTableTableFilterComposer(
            $db: $db,
            $table: $db.equipmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AssignmentsTableOrderingComposer
    extends Composer<_$PhoneDatabase, $AssignmentsTable> {
  $$AssignmentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dueOn => $composableBuilder(
    column: $table.dueOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get correctionOf => $composableBuilder(
    column: $table.correctionOf,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  $$EquipmentTableTableOrderingComposer get equipmentId {
    final $$EquipmentTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.equipmentId,
      referencedTable: $db.equipmentTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EquipmentTableTableOrderingComposer(
            $db: $db,
            $table: $db.equipmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AssignmentsTableAnnotationComposer
    extends Composer<_$PhoneDatabase, $AssignmentsTable> {
  $$AssignmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dueOn =>
      $composableBuilder(column: $table.dueOn, builder: (column) => column);

  GeneratedColumn<String> get correctionOf => $composableBuilder(
    column: $table.correctionOf,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  $$EquipmentTableTableAnnotationComposer get equipmentId {
    final $$EquipmentTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.equipmentId,
      referencedTable: $db.equipmentTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EquipmentTableTableAnnotationComposer(
            $db: $db,
            $table: $db.equipmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AssignmentsTableTableManager
    extends
        RootTableManager<
          _$PhoneDatabase,
          $AssignmentsTable,
          Assignment,
          $$AssignmentsTableFilterComposer,
          $$AssignmentsTableOrderingComposer,
          $$AssignmentsTableAnnotationComposer,
          $$AssignmentsTableCreateCompanionBuilder,
          $$AssignmentsTableUpdateCompanionBuilder,
          (Assignment, $$AssignmentsTableReferences),
          Assignment,
          PrefetchHooks Function({bool equipmentId})
        > {
  $$AssignmentsTableTableManager(_$PhoneDatabase db, $AssignmentsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AssignmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AssignmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AssignmentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> equipmentId = const Value.absent(),
                Value<String> technicianId = const Value.absent(),
                Value<String> dueOn = const Value.absent(),
                Value<String?> correctionOf = const Value.absent(),
                Value<String?> reason = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AssignmentsCompanion(
                id: id,
                equipmentId: equipmentId,
                technicianId: technicianId,
                dueOn: dueOn,
                correctionOf: correctionOf,
                reason: reason,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String equipmentId,
                required String technicianId,
                required String dueOn,
                Value<String?> correctionOf = const Value.absent(),
                Value<String?> reason = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AssignmentsCompanion.insert(
                id: id,
                equipmentId: equipmentId,
                technicianId: technicianId,
                dueOn: dueOn,
                correctionOf: correctionOf,
                reason: reason,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AssignmentsTable, Assignment>(table),
                  $$AssignmentsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({equipmentId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (equipmentId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.equipmentId,
                        referencedTable: $$AssignmentsTableReferences
                            ._equipmentIdTable(db),
                        referencedColumn: $$AssignmentsTableReferences
                            ._equipmentIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$AssignmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDatabase,
      $AssignmentsTable,
      Assignment,
      $$AssignmentsTableFilterComposer,
      $$AssignmentsTableOrderingComposer,
      $$AssignmentsTableAnnotationComposer,
      $$AssignmentsTableCreateCompanionBuilder,
      $$AssignmentsTableUpdateCompanionBuilder,
      (Assignment, $$AssignmentsTableReferences),
      Assignment,
      PrefetchHooks Function({bool equipmentId})
    >;
typedef $$InspectionsTableCreateCompanionBuilder =
    InspectionsCompanion Function({
      required String id,
      required String technicianId,
      required String equipmentId,
      required String versionId,
      Value<String?> assignmentId,
      required DateTime startedAt,
      Value<DateTime?> finishedAt,
      Value<InspectionResult?> result,
      Value<Delivery> delivery,
      Value<Uint8List?> document,
      Value<String?> refusal,
      Value<DateTime?> sentAt,
      Value<String?> signerName,
      Value<String?> signatureAbsence,
      Value<Uint8List?> seal,
      Value<Uint8List?> deviceKey,
      Value<String?> correctionOf,
      Value<String?> returnReason,
      Value<int> rowid,
    });
typedef $$InspectionsTableUpdateCompanionBuilder =
    InspectionsCompanion Function({
      Value<String> id,
      Value<String> technicianId,
      Value<String> equipmentId,
      Value<String> versionId,
      Value<String?> assignmentId,
      Value<DateTime> startedAt,
      Value<DateTime?> finishedAt,
      Value<InspectionResult?> result,
      Value<Delivery> delivery,
      Value<Uint8List?> document,
      Value<String?> refusal,
      Value<DateTime?> sentAt,
      Value<String?> signerName,
      Value<String?> signatureAbsence,
      Value<Uint8List?> seal,
      Value<Uint8List?> deviceKey,
      Value<String?> correctionOf,
      Value<String?> returnReason,
      Value<int> rowid,
    });

final class $$InspectionsTableReferences
    extends BaseReferences<_$PhoneDatabase, $InspectionsTable, Inspection> {
  $$InspectionsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $EquipmentTableTable _equipmentIdTable(_$PhoneDatabase db) =>
      db.equipmentTable.createAlias('inspections__equipment_id__equipment__id');

  $$EquipmentTableTableProcessedTableManager get equipmentId {
    final $_column = $_itemColumn<String>('equipment_id')!;

    final manager = $$EquipmentTableTableTableManager(
      $_db,
      $_db.equipmentTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_equipmentIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ChecklistVersionsTable _versionIdTable(_$PhoneDatabase db) => db
      .checklistVersions
      .createAlias('inspections__version_id__checklist_versions__id');

  $$ChecklistVersionsTableProcessedTableManager get versionId {
    final $_column = $_itemColumn<String>('version_id')!;

    final manager = $$ChecklistVersionsTableTableManager(
      $_db,
      $_db.checklistVersions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_versionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$AnswersTable, List<Answer>> _answersRefsTable(
    _$PhoneDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.answers,
    aliasName: 'inspections__id__answers__inspection_id',
  );

  $$AnswersTableProcessedTableManager get answersRefs {
    final manager = $$AnswersTableTableManager(
      $_db,
      $_db.answers,
    ).filter((f) => f.inspectionId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_answersRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$EvidenceFilesTable, List<EvidenceFile>>
  _evidenceFilesRefsTable(_$PhoneDatabase db) => MultiTypedResultKey.fromTable(
    db.evidenceFiles,
    aliasName: 'inspections__id__evidence_files__inspection_id',
  );

  $$EvidenceFilesTableProcessedTableManager get evidenceFilesRefs {
    final manager = $$EvidenceFilesTableTableManager(
      $_db,
      $_db.evidenceFiles,
    ).filter((f) => f.inspectionId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_evidenceFilesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$InspectionsTableFilterComposer
    extends Composer<_$PhoneDatabase, $InspectionsTable> {
  $$InspectionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<InspectionResult?, InspectionResult, String>
  get result => $composableBuilder(
    column: $table.result,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<Delivery, Delivery, String> get delivery =>
      $composableBuilder(
        column: $table.delivery,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<Uint8List> get document => $composableBuilder(
    column: $table.document,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get refusal => $composableBuilder(
    column: $table.refusal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get sentAt => $composableBuilder(
    column: $table.sentAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get signerName => $composableBuilder(
    column: $table.signerName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get signatureAbsence => $composableBuilder(
    column: $table.signatureAbsence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get seal => $composableBuilder(
    column: $table.seal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get deviceKey => $composableBuilder(
    column: $table.deviceKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get correctionOf => $composableBuilder(
    column: $table.correctionOf,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get returnReason => $composableBuilder(
    column: $table.returnReason,
    builder: (column) => ColumnFilters(column),
  );

  $$EquipmentTableTableFilterComposer get equipmentId {
    final $$EquipmentTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.equipmentId,
      referencedTable: $db.equipmentTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EquipmentTableTableFilterComposer(
            $db: $db,
            $table: $db.equipmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ChecklistVersionsTableFilterComposer get versionId {
    final $$ChecklistVersionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.versionId,
      referencedTable: $db.checklistVersions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChecklistVersionsTableFilterComposer(
            $db: $db,
            $table: $db.checklistVersions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> answersRefs(
    Expression<bool> Function($$AnswersTableFilterComposer f) f,
  ) {
    final $$AnswersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.answers,
      getReferencedColumn: (t) => t.inspectionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AnswersTableFilterComposer(
            $db: $db,
            $table: $db.answers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> evidenceFilesRefs(
    Expression<bool> Function($$EvidenceFilesTableFilterComposer f) f,
  ) {
    final $$EvidenceFilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.evidenceFiles,
      getReferencedColumn: (t) => t.inspectionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EvidenceFilesTableFilterComposer(
            $db: $db,
            $table: $db.evidenceFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$InspectionsTableOrderingComposer
    extends Composer<_$PhoneDatabase, $InspectionsTable> {
  $$InspectionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get result => $composableBuilder(
    column: $table.result,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get delivery => $composableBuilder(
    column: $table.delivery,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get document => $composableBuilder(
    column: $table.document,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get refusal => $composableBuilder(
    column: $table.refusal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get sentAt => $composableBuilder(
    column: $table.sentAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get signerName => $composableBuilder(
    column: $table.signerName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get signatureAbsence => $composableBuilder(
    column: $table.signatureAbsence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get seal => $composableBuilder(
    column: $table.seal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get deviceKey => $composableBuilder(
    column: $table.deviceKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get correctionOf => $composableBuilder(
    column: $table.correctionOf,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get returnReason => $composableBuilder(
    column: $table.returnReason,
    builder: (column) => ColumnOrderings(column),
  );

  $$EquipmentTableTableOrderingComposer get equipmentId {
    final $$EquipmentTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.equipmentId,
      referencedTable: $db.equipmentTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EquipmentTableTableOrderingComposer(
            $db: $db,
            $table: $db.equipmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ChecklistVersionsTableOrderingComposer get versionId {
    final $$ChecklistVersionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.versionId,
      referencedTable: $db.checklistVersions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChecklistVersionsTableOrderingComposer(
            $db: $db,
            $table: $db.checklistVersions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$InspectionsTableAnnotationComposer
    extends Composer<_$PhoneDatabase, $InspectionsTable> {
  $$InspectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<InspectionResult?, String> get result =>
      $composableBuilder(column: $table.result, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Delivery, String> get delivery =>
      $composableBuilder(column: $table.delivery, builder: (column) => column);

  GeneratedColumn<Uint8List> get document =>
      $composableBuilder(column: $table.document, builder: (column) => column);

  GeneratedColumn<String> get refusal =>
      $composableBuilder(column: $table.refusal, builder: (column) => column);

  GeneratedColumn<DateTime> get sentAt =>
      $composableBuilder(column: $table.sentAt, builder: (column) => column);

  GeneratedColumn<String> get signerName => $composableBuilder(
    column: $table.signerName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get signatureAbsence => $composableBuilder(
    column: $table.signatureAbsence,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get seal =>
      $composableBuilder(column: $table.seal, builder: (column) => column);

  GeneratedColumn<Uint8List> get deviceKey =>
      $composableBuilder(column: $table.deviceKey, builder: (column) => column);

  GeneratedColumn<String> get correctionOf => $composableBuilder(
    column: $table.correctionOf,
    builder: (column) => column,
  );

  GeneratedColumn<String> get returnReason => $composableBuilder(
    column: $table.returnReason,
    builder: (column) => column,
  );

  $$EquipmentTableTableAnnotationComposer get equipmentId {
    final $$EquipmentTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.equipmentId,
      referencedTable: $db.equipmentTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EquipmentTableTableAnnotationComposer(
            $db: $db,
            $table: $db.equipmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ChecklistVersionsTableAnnotationComposer get versionId {
    final $$ChecklistVersionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.versionId,
          referencedTable: $db.checklistVersions,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ChecklistVersionsTableAnnotationComposer(
                $db: $db,
                $table: $db.checklistVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  Expression<T> answersRefs<T extends Object>(
    Expression<T> Function($$AnswersTableAnnotationComposer a) f,
  ) {
    final $$AnswersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.answers,
      getReferencedColumn: (t) => t.inspectionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AnswersTableAnnotationComposer(
            $db: $db,
            $table: $db.answers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> evidenceFilesRefs<T extends Object>(
    Expression<T> Function($$EvidenceFilesTableAnnotationComposer a) f,
  ) {
    final $$EvidenceFilesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.evidenceFiles,
      getReferencedColumn: (t) => t.inspectionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EvidenceFilesTableAnnotationComposer(
            $db: $db,
            $table: $db.evidenceFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$InspectionsTableTableManager
    extends
        RootTableManager<
          _$PhoneDatabase,
          $InspectionsTable,
          Inspection,
          $$InspectionsTableFilterComposer,
          $$InspectionsTableOrderingComposer,
          $$InspectionsTableAnnotationComposer,
          $$InspectionsTableCreateCompanionBuilder,
          $$InspectionsTableUpdateCompanionBuilder,
          (Inspection, $$InspectionsTableReferences),
          Inspection,
          PrefetchHooks Function({
            bool equipmentId,
            bool versionId,
            bool answersRefs,
            bool evidenceFilesRefs,
          })
        > {
  $$InspectionsTableTableManager(_$PhoneDatabase db, $InspectionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InspectionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InspectionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$InspectionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> technicianId = const Value.absent(),
                Value<String> equipmentId = const Value.absent(),
                Value<String> versionId = const Value.absent(),
                Value<String?> assignmentId = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime?> finishedAt = const Value.absent(),
                Value<InspectionResult?> result = const Value.absent(),
                Value<Delivery> delivery = const Value.absent(),
                Value<Uint8List?> document = const Value.absent(),
                Value<String?> refusal = const Value.absent(),
                Value<DateTime?> sentAt = const Value.absent(),
                Value<String?> signerName = const Value.absent(),
                Value<String?> signatureAbsence = const Value.absent(),
                Value<Uint8List?> seal = const Value.absent(),
                Value<Uint8List?> deviceKey = const Value.absent(),
                Value<String?> correctionOf = const Value.absent(),
                Value<String?> returnReason = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => InspectionsCompanion(
                id: id,
                technicianId: technicianId,
                equipmentId: equipmentId,
                versionId: versionId,
                assignmentId: assignmentId,
                startedAt: startedAt,
                finishedAt: finishedAt,
                result: result,
                delivery: delivery,
                document: document,
                refusal: refusal,
                sentAt: sentAt,
                signerName: signerName,
                signatureAbsence: signatureAbsence,
                seal: seal,
                deviceKey: deviceKey,
                correctionOf: correctionOf,
                returnReason: returnReason,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String technicianId,
                required String equipmentId,
                required String versionId,
                Value<String?> assignmentId = const Value.absent(),
                required DateTime startedAt,
                Value<DateTime?> finishedAt = const Value.absent(),
                Value<InspectionResult?> result = const Value.absent(),
                Value<Delivery> delivery = const Value.absent(),
                Value<Uint8List?> document = const Value.absent(),
                Value<String?> refusal = const Value.absent(),
                Value<DateTime?> sentAt = const Value.absent(),
                Value<String?> signerName = const Value.absent(),
                Value<String?> signatureAbsence = const Value.absent(),
                Value<Uint8List?> seal = const Value.absent(),
                Value<Uint8List?> deviceKey = const Value.absent(),
                Value<String?> correctionOf = const Value.absent(),
                Value<String?> returnReason = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => InspectionsCompanion.insert(
                id: id,
                technicianId: technicianId,
                equipmentId: equipmentId,
                versionId: versionId,
                assignmentId: assignmentId,
                startedAt: startedAt,
                finishedAt: finishedAt,
                result: result,
                delivery: delivery,
                document: document,
                refusal: refusal,
                sentAt: sentAt,
                signerName: signerName,
                signatureAbsence: signatureAbsence,
                seal: seal,
                deviceKey: deviceKey,
                correctionOf: correctionOf,
                returnReason: returnReason,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$InspectionsTable, Inspection>(table),
                  $$InspectionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                equipmentId = false,
                versionId = false,
                answersRefs = false,
                evidenceFilesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (answersRefs) db.answers,
                    if (evidenceFilesRefs) db.evidenceFiles,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (equipmentId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.equipmentId,
                            referencedTable: $$InspectionsTableReferences
                                ._equipmentIdTable(db),
                            referencedColumn: $$InspectionsTableReferences
                                ._equipmentIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (versionId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.versionId,
                            referencedTable: $$InspectionsTableReferences
                                ._versionIdTable(db),
                            referencedColumn: $$InspectionsTableReferences
                                ._versionIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (answersRefs)
                        await $_getPrefetchedDataByColumns<
                          Inspection,
                          $InspectionsTable,
                          Answer,
                          $AnswersTable
                        >(
                          currentTable: table,
                          referencedTable: $$InspectionsTableReferences
                              ._answersRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$InspectionsTableReferences(
                                db,
                                table,
                                p0,
                              ).answersRefs,
                          currentColumn: 'id',
                          referencedColumn: 'inspection_id',
                          typedResults: items,
                        ),
                      if (evidenceFilesRefs)
                        await $_getPrefetchedDataByColumns<
                          Inspection,
                          $InspectionsTable,
                          EvidenceFile,
                          $EvidenceFilesTable
                        >(
                          currentTable: table,
                          referencedTable: $$InspectionsTableReferences
                              ._evidenceFilesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$InspectionsTableReferences(
                                db,
                                table,
                                p0,
                              ).evidenceFilesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'inspection_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$InspectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDatabase,
      $InspectionsTable,
      Inspection,
      $$InspectionsTableFilterComposer,
      $$InspectionsTableOrderingComposer,
      $$InspectionsTableAnnotationComposer,
      $$InspectionsTableCreateCompanionBuilder,
      $$InspectionsTableUpdateCompanionBuilder,
      (Inspection, $$InspectionsTableReferences),
      Inspection,
      PrefetchHooks Function({
        bool equipmentId,
        bool versionId,
        bool answersRefs,
        bool evidenceFilesRefs,
      })
    >;
typedef $$AnswersTableCreateCompanionBuilder = AnswersCompanion Function({
  required String inspectionId,
  required String itemId,
  Value<String> value,
  Value<String> note,
  Value<bool> notApplicable,
  Value<int> rowid,
});
typedef $$AnswersTableUpdateCompanionBuilder = AnswersCompanion Function({
  Value<String> inspectionId,
  Value<String> itemId,
  Value<String> value,
  Value<String> note,
  Value<bool> notApplicable,
  Value<int> rowid,
});

final class $$AnswersTableReferences
    extends BaseReferences<_$PhoneDatabase, $AnswersTable, Answer> {
  $$AnswersTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $InspectionsTable _inspectionIdTable(_$PhoneDatabase db) =>
      db.inspections.createAlias('answers__inspection_id__inspections__id');

  $$InspectionsTableProcessedTableManager get inspectionId {
    final $_column = $_itemColumn<String>('inspection_id')!;

    final manager = $$InspectionsTableTableManager(
      $_db,
      $_db.inspections,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_inspectionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ChecklistItemsTable _itemIdTable(_$PhoneDatabase db) =>
      db.checklistItems.createAlias('answers__item_id__checklist_items__id');

  $$ChecklistItemsTableProcessedTableManager get itemId {
    final $_column = $_itemColumn<String>('item_id')!;

    final manager = $$ChecklistItemsTableTableManager(
      $_db,
      $_db.checklistItems,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_itemIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$AnswersTableFilterComposer
    extends Composer<_$PhoneDatabase, $AnswersTable> {
  $$AnswersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get notApplicable => $composableBuilder(
    column: $table.notApplicable,
    builder: (column) => ColumnFilters(column),
  );

  $$InspectionsTableFilterComposer get inspectionId {
    final $$InspectionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.inspectionId,
      referencedTable: $db.inspections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$InspectionsTableFilterComposer(
            $db: $db,
            $table: $db.inspections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ChecklistItemsTableFilterComposer get itemId {
    final $$ChecklistItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.checklistItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChecklistItemsTableFilterComposer(
            $db: $db,
            $table: $db.checklistItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AnswersTableOrderingComposer
    extends Composer<_$PhoneDatabase, $AnswersTable> {
  $$AnswersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get notApplicable => $composableBuilder(
    column: $table.notApplicable,
    builder: (column) => ColumnOrderings(column),
  );

  $$InspectionsTableOrderingComposer get inspectionId {
    final $$InspectionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.inspectionId,
      referencedTable: $db.inspections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$InspectionsTableOrderingComposer(
            $db: $db,
            $table: $db.inspections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ChecklistItemsTableOrderingComposer get itemId {
    final $$ChecklistItemsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.checklistItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChecklistItemsTableOrderingComposer(
            $db: $db,
            $table: $db.checklistItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AnswersTableAnnotationComposer
    extends Composer<_$PhoneDatabase, $AnswersTable> {
  $$AnswersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<bool> get notApplicable => $composableBuilder(
    column: $table.notApplicable,
    builder: (column) => column,
  );

  $$InspectionsTableAnnotationComposer get inspectionId {
    final $$InspectionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.inspectionId,
      referencedTable: $db.inspections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$InspectionsTableAnnotationComposer(
            $db: $db,
            $table: $db.inspections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ChecklistItemsTableAnnotationComposer get itemId {
    final $$ChecklistItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.checklistItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChecklistItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.checklistItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AnswersTableTableManager
    extends
        RootTableManager<
          _$PhoneDatabase,
          $AnswersTable,
          Answer,
          $$AnswersTableFilterComposer,
          $$AnswersTableOrderingComposer,
          $$AnswersTableAnnotationComposer,
          $$AnswersTableCreateCompanionBuilder,
          $$AnswersTableUpdateCompanionBuilder,
          (Answer, $$AnswersTableReferences),
          Answer,
          PrefetchHooks Function({bool inspectionId, bool itemId})
        > {
  $$AnswersTableTableManager(_$PhoneDatabase db, $AnswersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AnswersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AnswersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AnswersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> inspectionId = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<bool> notApplicable = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AnswersCompanion(
                inspectionId: inspectionId,
                itemId: itemId,
                value: value,
                note: note,
                notApplicable: notApplicable,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String inspectionId,
                required String itemId,
                Value<String> value = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<bool> notApplicable = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AnswersCompanion.insert(
                inspectionId: inspectionId,
                itemId: itemId,
                value: value,
                note: note,
                notApplicable: notApplicable,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AnswersTable, Answer>(table),
                  $$AnswersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({inspectionId = false, itemId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (inspectionId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.inspectionId,
                        referencedTable: $$AnswersTableReferences
                            ._inspectionIdTable(db),
                        referencedColumn: $$AnswersTableReferences
                            ._inspectionIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (itemId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.itemId,
                        referencedTable: $$AnswersTableReferences._itemIdTable(
                          db,
                        ),
                        referencedColumn: $$AnswersTableReferences
                            ._itemIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$AnswersTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDatabase,
      $AnswersTable,
      Answer,
      $$AnswersTableFilterComposer,
      $$AnswersTableOrderingComposer,
      $$AnswersTableAnnotationComposer,
      $$AnswersTableCreateCompanionBuilder,
      $$AnswersTableUpdateCompanionBuilder,
      (Answer, $$AnswersTableReferences),
      Answer,
      PrefetchHooks Function({bool inspectionId, bool itemId})
    >;
typedef $$EvidenceFilesTableCreateCompanionBuilder =
    EvidenceFilesCompanion Function({
      required String id,
      required String inspectionId,
      Value<String?> itemId,
      required FileKind kind,
      required int size,
      required String sha256,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$EvidenceFilesTableUpdateCompanionBuilder =
    EvidenceFilesCompanion Function({
      Value<String> id,
      Value<String> inspectionId,
      Value<String?> itemId,
      Value<FileKind> kind,
      Value<int> size,
      Value<String> sha256,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

final class $$EvidenceFilesTableReferences
    extends BaseReferences<_$PhoneDatabase, $EvidenceFilesTable, EvidenceFile> {
  $$EvidenceFilesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $InspectionsTable _inspectionIdTable(_$PhoneDatabase db) => db
      .inspections
      .createAlias('evidence_files__inspection_id__inspections__id');

  $$InspectionsTableProcessedTableManager get inspectionId {
    final $_column = $_itemColumn<String>('inspection_id')!;

    final manager = $$InspectionsTableTableManager(
      $_db,
      $_db.inspections,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_inspectionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$EvidenceContentsTable, List<EvidenceContent>>
  _evidenceContentsRefsTable(_$PhoneDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.evidenceContents,
        aliasName: 'evidence_files__id__evidence_contents__file_id',
      );

  $$EvidenceContentsTableProcessedTableManager get evidenceContentsRefs {
    final manager = $$EvidenceContentsTableTableManager(
      $_db,
      $_db.evidenceContents,
    ).filter((f) => f.fileId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _evidenceContentsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$EvidenceFilesTableFilterComposer
    extends Composer<_$PhoneDatabase, $EvidenceFilesTable> {
  $$EvidenceFilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<FileKind, FileKind, String> get kind =>
      $composableBuilder(
        column: $table.kind,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$InspectionsTableFilterComposer get inspectionId {
    final $$InspectionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.inspectionId,
      referencedTable: $db.inspections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$InspectionsTableFilterComposer(
            $db: $db,
            $table: $db.inspections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> evidenceContentsRefs(
    Expression<bool> Function($$EvidenceContentsTableFilterComposer f) f,
  ) {
    final $$EvidenceContentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.evidenceContents,
      getReferencedColumn: (t) => t.fileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EvidenceContentsTableFilterComposer(
            $db: $db,
            $table: $db.evidenceContents,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$EvidenceFilesTableOrderingComposer
    extends Composer<_$PhoneDatabase, $EvidenceFilesTable> {
  $$EvidenceFilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$InspectionsTableOrderingComposer get inspectionId {
    final $$InspectionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.inspectionId,
      referencedTable: $db.inspections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$InspectionsTableOrderingComposer(
            $db: $db,
            $table: $db.inspections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$EvidenceFilesTableAnnotationComposer
    extends Composer<_$PhoneDatabase, $EvidenceFilesTable> {
  $$EvidenceFilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<FileKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$InspectionsTableAnnotationComposer get inspectionId {
    final $$InspectionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.inspectionId,
      referencedTable: $db.inspections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$InspectionsTableAnnotationComposer(
            $db: $db,
            $table: $db.inspections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> evidenceContentsRefs<T extends Object>(
    Expression<T> Function($$EvidenceContentsTableAnnotationComposer a) f,
  ) {
    final $$EvidenceContentsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.evidenceContents,
      getReferencedColumn: (t) => t.fileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EvidenceContentsTableAnnotationComposer(
            $db: $db,
            $table: $db.evidenceContents,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$EvidenceFilesTableTableManager
    extends
        RootTableManager<
          _$PhoneDatabase,
          $EvidenceFilesTable,
          EvidenceFile,
          $$EvidenceFilesTableFilterComposer,
          $$EvidenceFilesTableOrderingComposer,
          $$EvidenceFilesTableAnnotationComposer,
          $$EvidenceFilesTableCreateCompanionBuilder,
          $$EvidenceFilesTableUpdateCompanionBuilder,
          (EvidenceFile, $$EvidenceFilesTableReferences),
          EvidenceFile,
          PrefetchHooks Function({bool inspectionId, bool evidenceContentsRefs})
        > {
  $$EvidenceFilesTableTableManager(
    _$PhoneDatabase db,
    $EvidenceFilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EvidenceFilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EvidenceFilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EvidenceFilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> inspectionId = const Value.absent(),
                Value<String?> itemId = const Value.absent(),
                Value<FileKind> kind = const Value.absent(),
                Value<int> size = const Value.absent(),
                Value<String> sha256 = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EvidenceFilesCompanion(
                id: id,
                inspectionId: inspectionId,
                itemId: itemId,
                kind: kind,
                size: size,
                sha256: sha256,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String inspectionId,
                Value<String?> itemId = const Value.absent(),
                required FileKind kind,
                required int size,
                required String sha256,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => EvidenceFilesCompanion.insert(
                id: id,
                inspectionId: inspectionId,
                itemId: itemId,
                kind: kind,
                size: size,
                sha256: sha256,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EvidenceFilesTable, EvidenceFile>(table),
                  $$EvidenceFilesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({inspectionId = false, evidenceContentsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (evidenceContentsRefs) db.evidenceContents,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (inspectionId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.inspectionId,
                            referencedTable: $$EvidenceFilesTableReferences
                                ._inspectionIdTable(db),
                            referencedColumn: $$EvidenceFilesTableReferences
                                ._inspectionIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (evidenceContentsRefs)
                        await $_getPrefetchedDataByColumns<
                          EvidenceFile,
                          $EvidenceFilesTable,
                          EvidenceContent,
                          $EvidenceContentsTable
                        >(
                          currentTable: table,
                          referencedTable: $$EvidenceFilesTableReferences
                              ._evidenceContentsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$EvidenceFilesTableReferences(
                                db,
                                table,
                                p0,
                              ).evidenceContentsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'file_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$EvidenceFilesTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDatabase,
      $EvidenceFilesTable,
      EvidenceFile,
      $$EvidenceFilesTableFilterComposer,
      $$EvidenceFilesTableOrderingComposer,
      $$EvidenceFilesTableAnnotationComposer,
      $$EvidenceFilesTableCreateCompanionBuilder,
      $$EvidenceFilesTableUpdateCompanionBuilder,
      (EvidenceFile, $$EvidenceFilesTableReferences),
      EvidenceFile,
      PrefetchHooks Function({bool inspectionId, bool evidenceContentsRefs})
    >;
typedef $$EvidenceContentsTableCreateCompanionBuilder =
    EvidenceContentsCompanion Function({
      required String fileId,
      required Uint8List content,
      Value<int> rowid,
    });
typedef $$EvidenceContentsTableUpdateCompanionBuilder =
    EvidenceContentsCompanion Function({
      Value<String> fileId,
      Value<Uint8List> content,
      Value<int> rowid,
    });

final class $$EvidenceContentsTableReferences
    extends
        BaseReferences<
          _$PhoneDatabase,
          $EvidenceContentsTable,
          EvidenceContent
        > {
  $$EvidenceContentsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $EvidenceFilesTable _fileIdTable(_$PhoneDatabase db) => db
      .evidenceFiles
      .createAlias('evidence_contents__file_id__evidence_files__id');

  $$EvidenceFilesTableProcessedTableManager get fileId {
    final $_column = $_itemColumn<String>('file_id')!;

    final manager = $$EvidenceFilesTableTableManager(
      $_db,
      $_db.evidenceFiles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_fileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$EvidenceContentsTableFilterComposer
    extends Composer<_$PhoneDatabase, $EvidenceContentsTable> {
  $$EvidenceContentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<Uint8List> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  $$EvidenceFilesTableFilterComposer get fileId {
    final $$EvidenceFilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.fileId,
      referencedTable: $db.evidenceFiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EvidenceFilesTableFilterComposer(
            $db: $db,
            $table: $db.evidenceFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$EvidenceContentsTableOrderingComposer
    extends Composer<_$PhoneDatabase, $EvidenceContentsTable> {
  $$EvidenceContentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<Uint8List> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  $$EvidenceFilesTableOrderingComposer get fileId {
    final $$EvidenceFilesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.fileId,
      referencedTable: $db.evidenceFiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EvidenceFilesTableOrderingComposer(
            $db: $db,
            $table: $db.evidenceFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$EvidenceContentsTableAnnotationComposer
    extends Composer<_$PhoneDatabase, $EvidenceContentsTable> {
  $$EvidenceContentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<Uint8List> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  $$EvidenceFilesTableAnnotationComposer get fileId {
    final $$EvidenceFilesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.fileId,
      referencedTable: $db.evidenceFiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EvidenceFilesTableAnnotationComposer(
            $db: $db,
            $table: $db.evidenceFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$EvidenceContentsTableTableManager
    extends
        RootTableManager<
          _$PhoneDatabase,
          $EvidenceContentsTable,
          EvidenceContent,
          $$EvidenceContentsTableFilterComposer,
          $$EvidenceContentsTableOrderingComposer,
          $$EvidenceContentsTableAnnotationComposer,
          $$EvidenceContentsTableCreateCompanionBuilder,
          $$EvidenceContentsTableUpdateCompanionBuilder,
          (EvidenceContent, $$EvidenceContentsTableReferences),
          EvidenceContent,
          PrefetchHooks Function({bool fileId})
        > {
  $$EvidenceContentsTableTableManager(
    _$PhoneDatabase db,
    $EvidenceContentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EvidenceContentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EvidenceContentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EvidenceContentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> fileId = const Value.absent(),
                Value<Uint8List> content = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EvidenceContentsCompanion(
                fileId: fileId,
                content: content,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String fileId,
                required Uint8List content,
                Value<int> rowid = const Value.absent(),
              }) => EvidenceContentsCompanion.insert(
                fileId: fileId,
                content: content,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EvidenceContentsTable, EvidenceContent>(table),
                  $$EvidenceContentsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({fileId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (fileId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.fileId,
                        referencedTable: $$EvidenceContentsTableReferences
                            ._fileIdTable(db),
                        referencedColumn: $$EvidenceContentsTableReferences
                            ._fileIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$EvidenceContentsTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDatabase,
      $EvidenceContentsTable,
      EvidenceContent,
      $$EvidenceContentsTableFilterComposer,
      $$EvidenceContentsTableOrderingComposer,
      $$EvidenceContentsTableAnnotationComposer,
      $$EvidenceContentsTableCreateCompanionBuilder,
      $$EvidenceContentsTableUpdateCompanionBuilder,
      (EvidenceContent, $$EvidenceContentsTableReferences),
      EvidenceContent,
      PrefetchHooks Function({bool fileId})
    >;
typedef $$ReceiptsTableCreateCompanionBuilder = ReceiptsCompanion Function({
  required String inspectionId,
  required int sequence,
  required Uint8List content,
  required Uint8List signature,
  required String keyId,
  Value<int> rowid,
});
typedef $$ReceiptsTableUpdateCompanionBuilder = ReceiptsCompanion Function({
  Value<String> inspectionId,
  Value<int> sequence,
  Value<Uint8List> content,
  Value<Uint8List> signature,
  Value<String> keyId,
  Value<int> rowid,
});

class $$ReceiptsTableFilterComposer
    extends Composer<_$PhoneDatabase, $ReceiptsTable> {
  $$ReceiptsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get inspectionId => $composableBuilder(
    column: $table.inspectionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get signature => $composableBuilder(
    column: $table.signature,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get keyId => $composableBuilder(
    column: $table.keyId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReceiptsTableOrderingComposer
    extends Composer<_$PhoneDatabase, $ReceiptsTable> {
  $$ReceiptsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get inspectionId => $composableBuilder(
    column: $table.inspectionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get signature => $composableBuilder(
    column: $table.signature,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get keyId => $composableBuilder(
    column: $table.keyId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReceiptsTableAnnotationComposer
    extends Composer<_$PhoneDatabase, $ReceiptsTable> {
  $$ReceiptsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get inspectionId => $composableBuilder(
    column: $table.inspectionId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sequence =>
      $composableBuilder(column: $table.sequence, builder: (column) => column);

  GeneratedColumn<Uint8List> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<Uint8List> get signature =>
      $composableBuilder(column: $table.signature, builder: (column) => column);

  GeneratedColumn<String> get keyId =>
      $composableBuilder(column: $table.keyId, builder: (column) => column);
}

class $$ReceiptsTableTableManager
    extends
        RootTableManager<
          _$PhoneDatabase,
          $ReceiptsTable,
          Receipt,
          $$ReceiptsTableFilterComposer,
          $$ReceiptsTableOrderingComposer,
          $$ReceiptsTableAnnotationComposer,
          $$ReceiptsTableCreateCompanionBuilder,
          $$ReceiptsTableUpdateCompanionBuilder,
          (Receipt, BaseReferences<_$PhoneDatabase, $ReceiptsTable, Receipt>),
          Receipt,
          PrefetchHooks Function()
        > {
  $$ReceiptsTableTableManager(_$PhoneDatabase db, $ReceiptsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReceiptsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReceiptsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReceiptsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> inspectionId = const Value.absent(),
                Value<int> sequence = const Value.absent(),
                Value<Uint8List> content = const Value.absent(),
                Value<Uint8List> signature = const Value.absent(),
                Value<String> keyId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReceiptsCompanion(
                inspectionId: inspectionId,
                sequence: sequence,
                content: content,
                signature: signature,
                keyId: keyId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String inspectionId,
                required int sequence,
                required Uint8List content,
                required Uint8List signature,
                required String keyId,
                Value<int> rowid = const Value.absent(),
              }) => ReceiptsCompanion.insert(
                inspectionId: inspectionId,
                sequence: sequence,
                content: content,
                signature: signature,
                keyId: keyId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReceiptsTable, Receipt>(table),
                  BaseReferences<_$PhoneDatabase, $ReceiptsTable, Receipt>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReceiptsTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDatabase,
      $ReceiptsTable,
      Receipt,
      $$ReceiptsTableFilterComposer,
      $$ReceiptsTableOrderingComposer,
      $$ReceiptsTableAnnotationComposer,
      $$ReceiptsTableCreateCompanionBuilder,
      $$ReceiptsTableUpdateCompanionBuilder,
      (Receipt, BaseReferences<_$PhoneDatabase, $ReceiptsTable, Receipt>),
      Receipt,
      PrefetchHooks Function()
    >;
typedef $$ReviewsTableCreateCompanionBuilder = ReviewsCompanion Function({
  required String inspectionId,
  required ReviewDecision decision,
  Value<String?> reason,
  required DateTime decidedAt,
  Value<int> rowid,
});
typedef $$ReviewsTableUpdateCompanionBuilder = ReviewsCompanion Function({
  Value<String> inspectionId,
  Value<ReviewDecision> decision,
  Value<String?> reason,
  Value<DateTime> decidedAt,
  Value<int> rowid,
});

class $$ReviewsTableFilterComposer
    extends Composer<_$PhoneDatabase, $ReviewsTable> {
  $$ReviewsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get inspectionId => $composableBuilder(
    column: $table.inspectionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ReviewDecision, ReviewDecision, String>
  get decision => $composableBuilder(
    column: $table.decision,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get decidedAt => $composableBuilder(
    column: $table.decidedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReviewsTableOrderingComposer
    extends Composer<_$PhoneDatabase, $ReviewsTable> {
  $$ReviewsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get inspectionId => $composableBuilder(
    column: $table.inspectionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get decision => $composableBuilder(
    column: $table.decision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get decidedAt => $composableBuilder(
    column: $table.decidedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReviewsTableAnnotationComposer
    extends Composer<_$PhoneDatabase, $ReviewsTable> {
  $$ReviewsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get inspectionId => $composableBuilder(
    column: $table.inspectionId,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<ReviewDecision, String> get decision =>
      $composableBuilder(column: $table.decision, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<DateTime> get decidedAt =>
      $composableBuilder(column: $table.decidedAt, builder: (column) => column);
}

class $$ReviewsTableTableManager
    extends
        RootTableManager<
          _$PhoneDatabase,
          $ReviewsTable,
          Review,
          $$ReviewsTableFilterComposer,
          $$ReviewsTableOrderingComposer,
          $$ReviewsTableAnnotationComposer,
          $$ReviewsTableCreateCompanionBuilder,
          $$ReviewsTableUpdateCompanionBuilder,
          (Review, BaseReferences<_$PhoneDatabase, $ReviewsTable, Review>),
          Review,
          PrefetchHooks Function()
        > {
  $$ReviewsTableTableManager(_$PhoneDatabase db, $ReviewsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReviewsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReviewsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReviewsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> inspectionId = const Value.absent(),
                Value<ReviewDecision> decision = const Value.absent(),
                Value<String?> reason = const Value.absent(),
                Value<DateTime> decidedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReviewsCompanion(
                inspectionId: inspectionId,
                decision: decision,
                reason: reason,
                decidedAt: decidedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String inspectionId,
                required ReviewDecision decision,
                Value<String?> reason = const Value.absent(),
                required DateTime decidedAt,
                Value<int> rowid = const Value.absent(),
              }) => ReviewsCompanion.insert(
                inspectionId: inspectionId,
                decision: decision,
                reason: reason,
                decidedAt: decidedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReviewsTable, Review>(table),
                  BaseReferences<_$PhoneDatabase, $ReviewsTable, Review>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReviewsTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDatabase,
      $ReviewsTable,
      Review,
      $$ReviewsTableFilterComposer,
      $$ReviewsTableOrderingComposer,
      $$ReviewsTableAnnotationComposer,
      $$ReviewsTableCreateCompanionBuilder,
      $$ReviewsTableUpdateCompanionBuilder,
      (Review, BaseReferences<_$PhoneDatabase, $ReviewsTable, Review>),
      Review,
      PrefetchHooks Function()
    >;
typedef $$DownloadsTableCreateCompanionBuilder = DownloadsCompanion Function({
  required String technicianId,
  required DateTime completedAt,
  Value<String?> version,
  Value<int> rowid,
});
typedef $$DownloadsTableUpdateCompanionBuilder = DownloadsCompanion Function({
  Value<String> technicianId,
  Value<DateTime> completedAt,
  Value<String?> version,
  Value<int> rowid,
});

class $$DownloadsTableFilterComposer
    extends Composer<_$PhoneDatabase, $DownloadsTable> {
  $$DownloadsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DownloadsTableOrderingComposer
    extends Composer<_$PhoneDatabase, $DownloadsTable> {
  $$DownloadsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DownloadsTableAnnotationComposer
    extends Composer<_$PhoneDatabase, $DownloadsTable> {
  $$DownloadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);
}

class $$DownloadsTableTableManager
    extends
        RootTableManager<
          _$PhoneDatabase,
          $DownloadsTable,
          Download,
          $$DownloadsTableFilterComposer,
          $$DownloadsTableOrderingComposer,
          $$DownloadsTableAnnotationComposer,
          $$DownloadsTableCreateCompanionBuilder,
          $$DownloadsTableUpdateCompanionBuilder,
          (
            Download,
            BaseReferences<_$PhoneDatabase, $DownloadsTable, Download>,
          ),
          Download,
          PrefetchHooks Function()
        > {
  $$DownloadsTableTableManager(_$PhoneDatabase db, $DownloadsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DownloadsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DownloadsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DownloadsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> technicianId = const Value.absent(),
                Value<DateTime> completedAt = const Value.absent(),
                Value<String?> version = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadsCompanion(
                technicianId: technicianId,
                completedAt: completedAt,
                version: version,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String technicianId,
                required DateTime completedAt,
                Value<String?> version = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadsCompanion.insert(
                technicianId: technicianId,
                completedAt: completedAt,
                version: version,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DownloadsTable, Download>(table),
                  BaseReferences<_$PhoneDatabase, $DownloadsTable, Download>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DownloadsTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDatabase,
      $DownloadsTable,
      Download,
      $$DownloadsTableFilterComposer,
      $$DownloadsTableOrderingComposer,
      $$DownloadsTableAnnotationComposer,
      $$DownloadsTableCreateCompanionBuilder,
      $$DownloadsTableUpdateCompanionBuilder,
      (Download, BaseReferences<_$PhoneDatabase, $DownloadsTable, Download>),
      Download,
      PrefetchHooks Function()
    >;

class $PhoneDatabaseManager {
  final _$PhoneDatabase _db;
  $PhoneDatabaseManager(this._db);
  $$SavedProfilesTableTableManager get savedProfiles =>
      $$SavedProfilesTableTableManager(_db, _db.savedProfiles);
  $$SitesTableTableManager get sites =>
      $$SitesTableTableManager(_db, _db.sites);
  $$EquipmentTableTableTableManager get equipmentTable =>
      $$EquipmentTableTableTableManager(_db, _db.equipmentTable);
  $$ChecklistVersionsTableTableManager get checklistVersions =>
      $$ChecklistVersionsTableTableManager(_db, _db.checklistVersions);
  $$ChecklistItemsTableTableManager get checklistItems =>
      $$ChecklistItemsTableTableManager(_db, _db.checklistItems);
  $$AssignmentsTableTableManager get assignments =>
      $$AssignmentsTableTableManager(_db, _db.assignments);
  $$InspectionsTableTableManager get inspections =>
      $$InspectionsTableTableManager(_db, _db.inspections);
  $$AnswersTableTableManager get answers =>
      $$AnswersTableTableManager(_db, _db.answers);
  $$EvidenceFilesTableTableManager get evidenceFiles =>
      $$EvidenceFilesTableTableManager(_db, _db.evidenceFiles);
  $$EvidenceContentsTableTableManager get evidenceContents =>
      $$EvidenceContentsTableTableManager(_db, _db.evidenceContents);
  $$ReceiptsTableTableManager get receipts =>
      $$ReceiptsTableTableManager(_db, _db.receipts);
  $$ReviewsTableTableManager get reviews =>
      $$ReviewsTableTableManager(_db, _db.reviews);
  $$DownloadsTableTableManager get downloads =>
      $$DownloadsTableTableManager(_db, _db.downloads);
}
