import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../repositories/branch_repository.dart';
import '../entities/branch.dart';

class GetBranches {
  final BranchRepository repository;
  GetBranches(this.repository);

  Future<Either<Failure, List<Branch>>> call() async {
    return await repository.getBranches();
  }
}
