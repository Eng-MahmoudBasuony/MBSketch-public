import '../../features/app_info/data/app_info_repository_impl.dart';
import '../../features/app_info/domain/app_info_snapshot.dart';
import '../../features/app_info/domain/use_cases/load_app_info.dart';

Future<AppInfoSnapshot> loadAppInfo() => LoadAppInfo(AppInfoRepositoryImpl())();
