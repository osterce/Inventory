import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../repositories/branch_repository.dart';

class DeleteBranch {
  final BranchRepository repository;
  DeleteBranch(this.repository);

  Future<Either<Failure, bool>> call(String id) async {
    return await repository.deleteBranch(id);
  }
}
