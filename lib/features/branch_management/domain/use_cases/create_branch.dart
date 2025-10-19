import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../repositories/branch_repository.dart';
import '../entities/branch.dart';

class CreateBranch {
  final BranchRepository repository;
  CreateBranch(this.repository);

  Future<Either<Failure, Branch>> call(Branch branch) async {
    return await repository.createBranch(branch);
  }
}
