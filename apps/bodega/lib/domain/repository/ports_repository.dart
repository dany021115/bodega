import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle_ports.dart';
import 'package:fpdart/fpdart.dart';

abstract class PortsRepository {
  /// Every TCP and UDP socket of [bottle]'s processes, each once, and this
  /// computer's LAN addresses (AP1, AP4, AP6).
  Future<Either<AppError, BottlePorts>> ports(String bottle);
}
