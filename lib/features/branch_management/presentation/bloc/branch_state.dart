import '../../domain/entities/branch.dart';

abstract class BranchState {}

class BranchInitial extends BranchState {}

class BranchLoading extends BranchState {}

class BranchLoaded extends BranchState {
  final List<Branch> branches;
  BranchLoaded(this.branches);
}

class BranchOperationSuccess extends BranchState {}

class BranchOperationFailure extends BranchState {
  final String message;
  BranchOperationFailure(this.message);
}
