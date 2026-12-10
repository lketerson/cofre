import 'package:equatable/equatable.dart';

class StatusRelay extends Equatable {
  const StatusRelay({required this.ambiente, required this.versaoProtocolo});

  final String ambiente;
  final int versaoProtocolo;

  @override
  List<Object?> get props => [ambiente, versaoProtocolo];
}
