import 'package:flutter_bloc/flutter_bloc.dart';
// lightweight bloc for branch management
import '../../../../core/error/failure.dart';
import '../../domain/entities/branch.dart' as domain;
import '../../domain/use_cases/create_branch.dart';
import '../../domain/use_cases/get_branches.dart';
import '../../domain/use_cases/update_branch.dart';
import '../../domain/use_cases/delete_branch.dart';
import 'branch_event.dart';
import 'branch_state.dart';

class BranchBloc extends Bloc<BranchEvent, BranchState> {
  final CreateBranch createBranch;
  final GetBranches getBranches;
  final UpdateBranch updateBranch;
  final DeleteBranch deleteBranch;

  BranchBloc({required this.createBranch, required this.getBranches, required this.updateBranch, required this.deleteBranch}) : super(BranchInitial()) {
    on<LoadBranches>(_onLoad);
    on<CreateBranchEvent>(_onCreate);
    on<UpdateBranchEvent>(_onUpdate);
    on<DeleteBranchEvent>(_onDelete);
  }

  Future<void> _onLoad(LoadBranches event, Emitter<BranchState> emit) async {
    emit(BranchLoading());
    final res = await getBranches.call();
    if (emit.isDone) return;
    res.fold((f) => emit(BranchOperationFailure(f.message)), (list) => emit(BranchLoaded(list)));
  }

  Future<void> _onCreate(CreateBranchEvent event, Emitter<BranchState> emit) async {
    emit(BranchLoading());
    final res = await createBranch.call(event.branch);
    if (emit.isDone) return;
    if (res.isLeft()) {
      final f = res.swap().getOrElse(() => Failure('Unknown'));
      emit(BranchOperationFailure(f.message));
      return;
    }
  emit(BranchOperationSuccess());
    // reload
    final r = await getBranches.call();
  if (emit.isDone) return;
    if (r.isLeft()) {
      final f = r.swap().getOrElse(() => Failure('Unknown'));
      emit(BranchOperationFailure(f.message));
      return;
    }
  final list = r.getOrElse(() => <domain.Branch>[]);
  emit(BranchLoaded(list));
  }

  Future<void> _onUpdate(UpdateBranchEvent event, Emitter<BranchState> emit) async {
    emit(BranchLoading());
    final res = await updateBranch.call(event.branch);
    if (emit.isDone) return;
    if (res.isLeft()) {
      final f = res.swap().getOrElse(() => Failure('Unknown'));
      emit(BranchOperationFailure(f.message));
      return;
    }
    emit(BranchOperationSuccess());
    final r = await getBranches.call();
  if (emit.isDone) return;
    if (r.isLeft()) {
      final f = r.swap().getOrElse(() => Failure('Unknown'));
      emit(BranchOperationFailure(f.message));
      return;
    }
  final list = r.getOrElse(() => <domain.Branch>[]);
  emit(BranchLoaded(list));
  }

  Future<void> _onDelete(DeleteBranchEvent event, Emitter<BranchState> emit) async {
    emit(BranchLoading());
    final res = await deleteBranch.call(event.id);
    if (emit.isDone) return;
    if (res.isLeft()) {
      final f = res.swap().getOrElse(() => Failure('Unknown'));
      emit(BranchOperationFailure(f.message));
      return;
    }
    emit(BranchOperationSuccess());
    final r = await getBranches.call();
  if (emit.isDone) return;
    if (r.isLeft()) {
      final f = r.swap().getOrElse(() => Failure('Unknown'));
      emit(BranchOperationFailure(f.message));
      return;
    }
  final list = r.getOrElse(() => <domain.Branch>[]);
  emit(BranchLoaded(list));
  }
}
