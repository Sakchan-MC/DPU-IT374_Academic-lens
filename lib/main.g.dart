// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'main.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ConceptModelAdapter extends TypeAdapter<ConceptModel> {
  @override
  final int typeId = 0;

  @override
  ConceptModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ConceptModel(
      term: fields[0] as String,
      explanation: fields[1] as String,
      category: fields[2] as String,
    );
  }

  @override
  void write(BinaryWriter writer, ConceptModel obj) {
    writer
      ..writeByte(3)
      ..writeByte(0)
      ..write(obj.term)
      ..writeByte(1)
      ..write(obj.explanation)
      ..writeByte(2)
      ..write(obj.category);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConceptModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class ConceptListModelAdapter extends TypeAdapter<ConceptListModel> {
  @override
  final int typeId = 1;

  @override
  ConceptListModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ConceptListModel(
      keyConcepts: (fields[0] as List).cast<ConceptModel>(),
    );
  }

  @override
  void write(BinaryWriter writer, ConceptListModel obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.keyConcepts);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConceptListModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
