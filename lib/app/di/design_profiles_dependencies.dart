import 'dart:async';

import '../../features/design_profiles/data/default_design_profile.dart';
import '../../features/design_profiles/data/design_profiles_store.dart'
    show createDesignProfilesStore;
import '../../features/design_profiles/data/design_reference_importer.dart';
import '../../features/design_profiles/domain/contracts/design_profiles_store.dart';
import '../../features/design_profiles/domain/contracts/design_reference_decoder.dart';
import '../../features/design_profiles/domain/design_profile.dart';
import '../../features/design_profiles/presentation/profiles/design_profiles_cubit.dart';

const DesignReferenceDecoder defaultReferenceDecoder =
    DesignReferenceImporter();

Future<DesignProfilesCubit> createProfileCatalog(
  DesignProfilesStore? store,
) async => DesignProfilesCubit(store ?? await createDesignProfilesStore());

Future<DesignProfile> readBundledProfile() => loadDefaultDesignProfile();
