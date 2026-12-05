part of 'app_info_cubit.dart';

sealed class AppInfoState {
  const AppInfoState();
}

final class AppInfoIdle extends AppInfoState {
  const AppInfoIdle();
}

final class AppInfoLoading extends AppInfoState {
  const AppInfoLoading();
}

final class AppInfoReady extends AppInfoState {
  const AppInfoReady(this.info);
  final AppInfoSnapshot info;
}

final class AppInfoLoadFailed extends AppInfoState {
  const AppInfoLoadFailed(this.cause);
  final Object cause;
}
