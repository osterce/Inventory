import '../../domain/entities/branch.dart';

abstract class BranchEvent {}

class LoadBranches extends BranchEvent {}

class CreateBranchEvent extends BranchEvent {
  final Branch branch;
  CreateBranchEvent(this.branch);
}

class UpdateBranchEvent extends BranchEvent {
  final Branch branch;
  UpdateBranchEvent(this.branch);
}

class DeleteBranchEvent extends BranchEvent {
  final String id;
  DeleteBranchEvent(this.id);
}
