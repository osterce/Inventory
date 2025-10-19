import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../entities/branch.dart';

abstract class BranchRepository {
  Future<Either<Failure, List<Branch>>> getBranches();
  Future<Either<Failure, Branch>> createBranch(Branch branch);
  Future<Either<Failure, Branch>> updateBranch(Branch branch);
  Future<Either<Failure, bool>> deleteBranch(String id);
}
